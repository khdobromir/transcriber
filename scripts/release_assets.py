"""Stage and verify release assets. Never tags, uploads or publishes anything."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile
import zipfile
from urllib.request import Request, urlopen

from package_inputs import source_records, valid_checksum, valid_filename, verify_archive
from package_linux_sources import download_inventory
from package_runtime_sources import runtime_source_records
from package_sdk_sources import sdk_source_records
from package_source import digest, validate_identity, version_from_cmake


PROJECT = Path(__file__).resolve().parents[1]
APPLICATION = "khdobromir/transcriber"
MATERIALS = APPLICATION + "-build-inputs"
EVIDENCE = ("linux-ci-artifact.json", "windows-ci-artifact.json", "release-validation.json",
            "source-offer-verification.json")
DISTRIBUTION = "distribution.json"
LINUX_SMOKE_CONTAINERS = {"ubuntu-24.04": "ubuntu:24.04", "debian-13": "debian:13-slim"}
MAX_ASSET_SIZE = 2 ** 31  # GitHub requires each release asset to be less than 2 GiB.


def names(version):
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+(?:-(?:alpha|beta|rc)\.[1-9][0-9]*)?", version):
        raise ValueError("Expected X.Y.Z or X.Y.Z-(alpha|beta|rc).N version")
    prefix = "Transcribe-" + version
    return (prefix + "-linux-x86_64.AppImage", prefix + "-windows-x64.zip",
            prefix + "-windows-x64-setup.exe", prefix + "-source.tar.gz")


def asset_names(version, kind="legacy"):
    linux, windows, setup, source = names(version)
    if kind == "application":
        return sorted([linux, windows, setup])
    inputs = [source, linux + ".build-inputs.tar.gz", windows + ".build-inputs.tar.gz",
              linux + ".json", windows + ".manifest.json", windows + ".validation.json", *EVIDENCE]
    if kind == "build-inputs":
        return sorted([*inputs, setup + ".validation.json", DISTRIBUTION])
    if kind == "legacy":
        return sorted([*inputs, linux, windows])
    raise ValueError("Unknown release asset set")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(value):
    return isinstance(value, str) and re.fullmatch(r"[a-f0-9]{64}", value) is not None


def asset(path, name):
    require(not path.is_symlink() and path.is_file(), "Expected regular asset: " + name)
    size = path.stat().st_size
    require(0 < size < MAX_ASSET_SIZE, "Empty asset or exceeds GitHub's per-asset limit: " + name)
    return dict(name=name, size=size, sha256=digest(path))


def inventory(directory, version, kind="legacy"):
    expected = asset_names(version, kind)
    actual = sorted(path.name for path in directory.iterdir())
    require(actual == expected, "Release asset set differs: missing=" + str(sorted(set(expected) - set(actual)))
            + ", unexpected=" + str(sorted(set(actual) - set(expected))))
    return [asset(directory / name, name) for name in expected]


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def source_url(version):
    return f"https://github.com/{MATERIALS}/releases/tag/v{version}"


def identity(record, version, source, label):
    require(record.get("application_version") == version and record.get("source") == source,
            "Version or application source mismatch: " + label)


def check_run(record, workflow, source):
    require(record.get("workflowName") == workflow and record.get("event") == "workflow_dispatch"
            and record.get("headSha") == source and record.get("status") == "completed"
            and record.get("conclusion") == "success"
            and re.fullmatch(rf"https://github\.com/{APPLICATION}/actions/runs/[0-9]+", record.get("url", "")),
            "Expected successful exact-source manual run: " + workflow)


RETAINED_SOURCE_FILES = (
    "packaging/source-inputs.json", "scripts/package_git_sources.py", "scripts/package_canonical_sources.py",
    "scripts/package_source.py", "scripts/package_svn_sources.py", "scripts/package_cargo_sources.py",
    "scripts/package_sdk_settings.py", "docs/build/dependency-source-materials.md",
)
WINDOWS_SOURCE_FILES = ("packaging/windows/inno-setup.json", "packaging/windows/transcribe.iss",
                        "packaging/windows/whisper-unicode.hpp", "scripts/patch-whisper-windows.py")
LINUX_PROVENANCE = ("linux-library-provenance.json", "linux-source-provenance.json")


def committed_file(project, commit, name):
    return subprocess.check_output(["git", "-C", str(project), "show", f"{commit}:{name}"])


def apt_downloads(libraries, sources, payload):
    """Check the retained APT inventory against the packaged provenance and payload."""
    deployed = {entry["path"]: entry.get("sha256") for entry in payload["files"]}
    groups = {}
    for record in libraries["libraries"] + libraries.get("data_files", []):
        path = record["payload"]
        require(sha(record["payload_sha256"]) and deployed.get(path) == record["payload_sha256"],
                "Retained library provenance does not match the payload: " + path)
        if record["provider"] == "deb" or "source_package" in record:
            groups.setdefault((record["source_package"], record["source_version"]), []).append(record)
    require(bool(groups), "Retained distro source provenance is empty")
    for package in sources["packages"]:
        name, version = package["source_package"], package["source_version"]
        require(groups.pop((name, version), None) == package["payloads"], "Retained source provenance payload mismatch")
        archives = package["files"]
        names = {record["filename"] for record in archives}
        require(len(names) == len(archives) >= 2 and sum(name.endswith(".dsc") for name in names) == 1,
                "Incomplete retained source package: " + name)
        for record in archives:
            filename = record["filename"]
            require(set(record) == {"filename", "sha256", "size"} and valid_filename(filename)
                    and valid_checksum(record["sha256"]) and type(record["size"]) is int and record["size"] > 0,
                    "Invalid retained distro source record")
    require(not groups and download_inventory(sources["packages"]) == sources["downloads"],
            "Retained distro source records are incomplete or inconsistent")
    return sources["downloads"]


def check_input_archive(path, platform, payload, manifest_hash, project, commit):
    prov_paths = ["materials/" + name for name in LINUX_PROVENANCE] if platform == "linux" else []
    index, metadata = verify_archive(path, prov_paths)
    files = index["files"]
    require(files.get("materials/package-manifest.json") == manifest_hash,
            "Retained manifest does not describe the selected payload: " + platform)
    lock_name = f"packaging/{platform}/dependencies.json"
    source_files = (lock_name, *RETAINED_SOURCE_FILES, *(WINDOWS_SOURCE_FILES if platform == "windows" else ()))
    committed = {name: committed_file(project, commit, name) for name in source_files}
    required = {"materials/" + Path(name).name for name in source_files} | set(prov_paths) | {
        "materials/package-manifest.json", "materials/qt-sdk-build-settings.tar"}
    require({name for name in files if name.startswith("materials/")} == required,
            "Missing or unexpected retained materials: " + platform)
    for name, body in committed.items():
        # Git may materialize CRLF for tracked text on the Windows builder.
        variants = (body, body.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))
        require(files["materials/" + Path(name).name] in {hashlib.sha256(data).hexdigest() for data in variants},
                "Retained build material differs from the application commit: " + name)
    require(files["materials/qt-sdk-build-settings.tar"] == payload.get("qt_sdk_settings_sha256"),
            "Retained Qt SDK settings do not match the payload")
    lock = json.loads(committed[lock_name])
    source_lock = json.loads(committed["packaging/source-inputs.json"])
    require(payload.get("qt") == lock["qt"] and payload.get("source_inputs") == source_lock,
            "Retained pins do not describe the selected payload: " + platform)
    if platform == "linux":
        require(payload.get("platform") == "Linux x86_64" and payload.get("dependencies") == lock,
                "Retained Linux dependency lock does not match the payload")
        binary = list(lock["downloads"].values())
        extra = sdk_source_records(source_lock, lock["qt"]) + runtime_source_records(source_lock, lock["downloads"]["runtime"])
        deployed = {entry["path"]: entry.get("sha256") for entry in payload["files"]}
        for name, member in zip(LINUX_PROVENANCE, prov_paths):
            require(deployed.get("usr/share/transcribe/" + name) == files[member], "Retained provenance does not match the payload")
        extra += apt_downloads(*(metadata[member] for member in prov_paths), payload)
    else:
        inno = json.loads(committed["packaging/windows/inno-setup.json"])
        whisper = json.loads(committed_file(project, commit, "packaging/linux/dependencies.json"))["downloads"]["whisper"]
        require(payload.get("platform") == "Windows 11 x64" and payload.get("downloads") == lock["downloads"]
                and payload.get("installer_compiler") == inno and payload.get("whisper") == lock["whisper"]["revision"]
                == whisper["revision"], "Retained Windows dependency lock does not match the payload")
        binary = lock["downloads"]
        sdk = source_lock["windows_sdk_dependencies"]
        require(sdk["qt"] == lock["qt"], "Retained Windows SDK sources do not match Qt")
        extra = [*sdk["downloads"], sdk["upstream_qt_binary"], *inno.values(), whisper]
    expected = binary + source_records(source_lock, binary, lock["qt"]) + extra
    require({record["filename"]: record for record in index["downloads"]} == {record["filename"]: record for record in expected},
            "Missing, unexpected or mismatched retained dependency records: " + platform)


def check_materials(directory, version, source, app, inputs, project):
    linux, windows, setup, sources = names(version)
    linux_manifest = read_json(directory / (linux + ".json"))
    windows_manifest = read_json(directory / (windows + ".manifest.json"))
    zip_validation = read_json(directory / (windows + ".validation.json"))
    setup_validation = read_json(directory / (setup + ".validation.json"))
    validation = read_json(directory / "release-validation.json")
    source_offer = read_json(directory / "source-offer-verification.json")
    for record, label in [(linux_manifest, linux), (windows_manifest, windows),
                          (zip_validation, "ZIP validation"), (setup_validation, "setup validation"),
                          (validation, "release validation"), (source_offer, "source offer")]:
        identity(record, version, source, label)
    for manifest, label in [(linux_manifest, linux), (windows_manifest, windows)]:
        require(manifest.get("dirty") is False and manifest.get("release") is True
                and manifest.get("tested") is True and sha(manifest.get("source_fingerprint"))
                and manifest.get("source_offer") == source_url(version), "Not a clean, tested release build: " + label)
    require(linux_manifest.get("real_smoke") is True and zip_validation.get("real_gui_cli_speech") is True
            and setup_validation.get("installer_lifecycle") is True
            and zip_validation.get("dirty") is False and setup_validation.get("dirty") is False,
            "Missing real package smoke or installed lifecycle validation")
    artifacts = linux_manifest["artifacts"]
    for name, actual in [(linux, artifacts.get("image_sha256")), (windows, zip_validation.get("zip_sha256")),
                         (setup, setup_validation.get("setup_sha256")), (setup, zip_validation.get("setup_sha256")),
                         (linux + ".build-inputs.tar.gz", artifacts.get("build_inputs_sha256")),
                         (windows + ".build-inputs.tar.gz", zip_validation.get("build_inputs_sha256"))]:
        require((app | inputs)[name]["sha256"] == actual, "Artifact does not match package evidence: " + name)
    # The AppImage sidecar adds only the artifact digests after archival.
    linux_payload = {key: value for key, value in linux_manifest.items() if key != "artifacts"}
    linux_manifest_hash = hashlib.sha256((json.dumps(linux_payload, indent=2) + "\n").encode()).hexdigest()
    for platform, label, payload, checksum in [
        ("linux", linux, linux_payload, linux_manifest_hash),
        ("windows", windows, windows_manifest, inputs[windows + ".manifest.json"]["sha256"]),
    ]:
        check_input_archive(directory / (label + ".build-inputs.tar.gz"), platform, payload, checksum, project, source)
    with tarfile.open(directory / sources, "r:gz") as archive:
        cmake = archive.extractfile(f"Transcribe-{version}/CMakeLists.txt")
        require(archive.pax_headers.get("comment") == source and cmake is not None
                and version_from_cmake(cmake.read().decode("utf-8")) == version,
                "Application source archive does not match release version/commit")
    check_run(read_json(directory / "linux-ci-artifact.json"), "Linux portable GUI", source)
    check_run(read_json(directory / "windows-ci-artifact.json"), "CI", source)
    check_run(validation["real_whisper_run"], "Real Whisper smoke", source)
    native = validation["manual"]["windows_11_setup"]
    require(native.get("sha256") == app[setup]["sha256"] and native.get("outcome") == "passed"
            and bool(native.get("os_build")), "Missing exact-setup manual Windows 11 acceptance")
    image_ids = set()
    common_smoke_inputs = None
    for platform, container in LINUX_SMOKE_CONTAINERS.items():
        clean = validation["linux_clean"][platform]
        image_id = clean.get("container_image")
        require(clean.get("container") == container and isinstance(image_id, str)
                and image_id.startswith("sha256:") and sha(image_id[7:]) and image_id not in image_ids,
                "Missing or incorrect Linux smoke container identity: " + platform)
        image_ids.add(image_id)
        smoke_inputs = clean.get("input_sha256")
        require(clean.get("source") == source and clean.get("sha256") == app[linux]["sha256"]
                and clean.get("manifest_sha256") == linux_manifest_hash
                and isinstance(smoke_inputs, dict) and set(smoke_inputs) == {"APPIMAGE_SHA256", "AUDIO_SHA256", "MODEL_SHA256"}
                and all(sha(value) for value in smoke_inputs.values())
                and smoke_inputs["APPIMAGE_SHA256"] == app[linux]["sha256"]
                and (common_smoke_inputs is None or common_smoke_inputs == smoke_inputs)
                and clean.get("offline") is True and clean.get("real_smoke") is True,
                "Missing exact AppImage offline real smoke: " + platform)
        common_smoke_inputs = smoke_inputs
    require(source_offer.get("source_archive_sha256") == inputs[sources]["sha256"]
            and source_offer.get("build_inputs_sha256") == {
                platform: inputs[label + ".build-inputs.tar.gz"]["sha256"]
                for platform, label in [("linux", linux), ("windows", windows)]}
            and source_offer.get("materials_reviewed") is True and source_offer.get("blocking_issues") == []
            and bool(source_offer.get("review")), "Source offer not reviewed, has blockers, or describes other bytes")


def index(records, expected):
    require(isinstance(records, list) and all(isinstance(item, dict) and set(item) == {"name", "size", "sha256"}
            and isinstance(item["name"], str) and type(item["size"]) is int and 0 < item["size"] < MAX_ASSET_SIZE
            and sha(item["sha256"]) for item in records), "Invalid distribution entry")
    result = {item["name"]: item for item in records}
    require(len(result) == len(records) and sorted(result) == sorted(expected), "Unexpected distribution inventory")
    return result


def verified_distribution(materials, version, source, application=None, project=PROJECT):
    require(isinstance(source, str) and re.fullmatch(r"[a-f0-9]{40}", source), "Expected full application commit SHA")
    actual_inputs = inventory(materials, version, "build-inputs")
    distribution = read_json(materials / DISTRIBUTION)
    require(distribution.get("schema") == 1 and distribution.get("source_offer") == source_url(version),
            "Invalid distribution schema or source URL")
    identity(distribution, version, source, DISTRIBUTION)
    app = index(distribution["application_assets"], asset_names(version, "application"))
    inputs = index(distribution["build_input_assets"], [name for name in asset_names(version, "build-inputs")
                                                        if name != DISTRIBUTION])
    require(inputs == {item["name"]: item for item in actual_inputs if item["name"] != DISTRIBUTION},
            "Build-input asset digest or size mismatch")
    if application is not None:
        require(app == {item["name"]: item for item in inventory(application, version, "application")},
                "Application asset digest or size mismatch")
        _, windows, _, _ = names(version)
        with zipfile.ZipFile(application / windows) as package:
            require(package.read("Transcribe/package-manifest.json") == (materials / (windows + ".manifest.json")).read_bytes(),
                    "ZIP embedded manifest does not match the retained manifest")
    check_materials(materials, version, source, app, inputs, project)
    return list(app.values()), actual_inputs


def archive_application(project, version, source, output):
    identity(validate_identity(project, release=True), version, source, "checked source tree")
    with output.open("xb") as stream:
        subprocess.run(["git", "-C", str(project), "archive", "--format=tar.gz",
                        f"--prefix=Transcribe-{version}/", source], stdout=stream, check=True)


def stage(args, project):
    version, source = args.version, args.source
    linux, windows, setup, sources = names(version)
    require(not args.directory.exists() and not args.directory.is_symlink(), "Delivery directory already exists")
    candidate = read_json(args.linux_candidate)
    candidate_name = candidate.get("filename", "")
    require(re.fullmatch(rf"Transcribe-{re.escape(version)}-linux-x86_64-release-{source[:12]}-run-[\w-]+\.AppImage",
                         candidate_name) and candidate.get("source") == source,
            "Unexpected Linux candidate filename or source")
    linux_path = args.linux_candidate.parent / candidate_name
    win_zip = args.windows_zip
    require(re.fullmatch(rf"Transcribe-{re.escape(version)}-windows-x64-release-{source[:12]}-run-[a-f0-9]+\.zip",
                         win_zip.name), "Unexpected Windows candidate filename")
    win_setup = win_zip.with_name(win_zip.stem + "-setup.exe")
    require(candidate.get("build_inputs_filename") == candidate_name + ".build-inputs.tar.gz",
            "Unexpected Linux build-input filename")
    with tempfile.TemporaryDirectory(prefix="transcribe-delivery-", dir=args.directory.parent) as temp:
        delivery = Path(temp) / "delivery"
        application = delivery / "application"
        materials = delivery / "build-inputs"
        application.mkdir(parents=True)
        materials.mkdir()
        copies = {linux: linux_path, windows: win_zip, setup: win_setup}
        local_app = []
        for name, path in copies.items():
            require(not path.is_symlink() and path.is_file(), "Missing/unsafe candidate: " + str(path))
            shutil.copyfile(path, application / name)
            local_app.append(asset(application / name, name))
        for name, suffix, path in [
            (linux, ".json", linux_path), (windows, ".manifest.json", win_zip),
            (windows, ".validation.json", win_zip), (setup, ".validation.json", win_setup),
            (linux, ".build-inputs.tar.gz", linux_path), (windows, ".build-inputs.tar.gz", win_zip),
        ]:
            origin = path.with_name(path.name + suffix)
            require(not origin.is_symlink() and origin.is_file(), "Missing/unsafe candidate evidence: " + str(origin))
            shutil.copyfile(origin, materials / (name + suffix))
        archive_application(project, version, source, materials / sources)
        for name in EVIDENCE:
            shutil.copyfile(args.evidence / name, materials / name)
        validation_path = materials / "release-validation.json"
        validation = read_json(validation_path)
        validation["linux_clean"] = {distro: read_json(args.linux_candidate.parent / "clean-evidence" / distro / "validation.json")
                                     for distro in LINUX_SMOKE_CONTAINERS}
        validation_path.write_text(json.dumps(validation, indent=2) + "\n", encoding="utf-8")
        local_inputs = [asset(materials / name, name) for name in asset_names(version, "build-inputs") if name != DISTRIBUTION]
        require(candidate["sha256"] == next(item["sha256"] for item in local_app if item["name"] == linux)
                and candidate["build_inputs_sha256"] == next(item["sha256"] for item in local_inputs
                                                              if item["name"] == linux + ".build-inputs.tar.gz"),
                "Linux candidate digest mismatch")
        manifest = dict(schema=1, application_version=version, source=source, source_offer=source_url(version),
                        application_assets=local_app, build_input_assets=local_inputs)
        (materials / DISTRIBUTION).write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        verified_distribution(materials, version, source, application, project)
        delivery.rename(args.directory)


def verify_github(local, release):
    remote = release["assets"]
    names = [item["name"] for item in remote]
    require(len(set(names)) == len(names) and sorted(names) == sorted(item["name"] for item in local),
            "Uploaded GitHub asset set differs from local inventory")
    indexed = {item["name"]: item for item in remote}
    for item in local:
        uploaded = indexed[item["name"]]
        require(uploaded.get("digest") == "sha256:" + item["sha256"] and uploaded.get("size") == item["size"],
                "Missing/mismatched GitHub digest or size: " + item["name"])


def verify_release(local, remote, repository, version, source, public=False):
    require(remote.get("tag_name") == "v" + version
            and remote.get("url", "").startswith(f"https://api.github.com/repos/{repository}/releases/")
            and remote.get("prerelease") is ("-" in version) and (not public or remote.get("draft") is False),
            "Wrong GitHub repository, tag, publication state or version type")
    body = (remote.get("body") or "").splitlines()
    require(f"Application commit: `{source}`" in body, "Missing matching application source commit in release notes")
    if repository == APPLICATION:
        require(source_url(version) in (remote.get("body") or ""), "Missing version-specific source link in application release")
    require(all(item.get("state") == "uploaded" for item in remote["assets"]), "Incomplete GitHub upload")
    verify_github(local, remote)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["stage", "inventory", "names", "verify-github", "verify-public-sources"])
    parser.add_argument("directory", type=Path)
    parser.add_argument("--version", required=True)
    parser.add_argument("--set", choices=["legacy", "application", "build-inputs"], default="legacy", dest="kind")
    parser.add_argument("--source", help="Exact 40-character application commit SHA")
    parser.add_argument("--materials", type=Path, help="Matching build-inputs directory when checking application assets")
    parser.add_argument("--github-json", type=Path)
    parser.add_argument("--linux-candidate", type=Path)
    parser.add_argument("--windows-zip", type=Path)
    parser.add_argument("--evidence", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "stage":
            if not all([args.linux_candidate, args.windows_zip, args.evidence, args.source]):
                parser.error("stage requires --linux-candidate, --windows-zip, --evidence and --source")
            require(re.fullmatch(r"[a-f0-9]{40}", args.source), "Expected full application commit SHA")
            stage(args, Path(__file__).resolve().parents[1])
            print("Staged both verified release sets; nothing uploaded.")
            return
        if args.command == "verify-public-sources":
            application, materials = args.directory / "application", args.directory / "build-inputs"
            _, local = verified_distribution(materials, args.version, args.source, application)
            url = f"https://api.github.com/repos/{MATERIALS}/releases/tags/v{args.version}"
            request = Request(url, headers={"Accept": "application/vnd.github+json", "User-Agent": "Transcribe-release"})
            with urlopen(request, timeout=30) as response:
                verify_release(local, json.load(response), MATERIALS, args.version, args.source, public=True)
            print("Matching source materials are publicly listed with verified digests; nothing uploaded.")
            return
        if args.kind == "legacy":
            local = inventory(args.directory, args.version)
        elif args.kind == "application":
            if not args.materials:
                parser.error("--set application requires --materials")
            local, _ = verified_distribution(args.materials, args.version, args.source, args.directory)
        else:
            _, local = verified_distribution(args.directory, args.version, args.source)
        if args.command == "verify-github":
            if not args.github_json:
                parser.error("verify-github requires --github-json")
            remote = read_json(args.github_json)
            if args.kind == "legacy":
                verify_github(local, remote)
            else:
                verify_release(local, remote, APPLICATION if args.kind == "application" else MATERIALS, args.version, args.source)
            print("Every uploaded asset matches its local SHA-256 and size.")
        elif args.command == "names":
            print("\n".join(sorted(item["name"] for item in local)))
        else:
            record = dict(schema=1, version=args.version, assets=local)
            if args.kind != "legacy":
                record.update(source=args.source, set=args.kind)
            print(json.dumps(record, indent=2))
    except (ValueError, KeyError, TypeError, OSError, tarfile.TarError, zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
