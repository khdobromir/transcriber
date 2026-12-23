"""Reject checksum-only assets and require GitHub's digest for every upload."""
import copy
import hashlib
import json
import io
import tarfile
import zipfile
from pathlib import Path
import sys
import shutil
import subprocess
from types import SimpleNamespace
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from package_inputs import archive_inputs, source_records
from package_source import digest
from release_assets import (APPLICATION, MATERIALS, DISTRIBUTION, archive_application, asset_names, inventory,
                            names, source_url, stage, verified_distribution, verify_github, verify_release,
                            RETAINED_SOURCE_FILES, WINDOWS_SOURCE_FILES)


class ReleaseAssetTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        for name in asset_names("0.4.1"):
            (self.directory / name).write_bytes(b"fixture: " + name.encode())
        self.local = inventory(self.directory, "0.4.1")
        self.remote = {"assets": [dict(name=item["name"], size=item["size"], digest="sha256:" + item["sha256"])
                                  for item in self.local], "zipball_url": "not-an-uploaded-asset"}

    def test_complete_set_and_digests(self):
        self.assertEqual(len(self.local), 12)
        verify_github(self.local, self.remote)

    def test_prerelease_inventory_retains_version_and_rejects_unsafe_names(self):
        version = "0.5.0-beta.1"
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            for name in asset_names(version):
                (directory / name).write_bytes(name.encode())
            records = inventory(directory, version)
            self.assertEqual(len(records), 12)
            self.assertIn("Transcribe-0.5.0-beta.1-linux-x86_64.AppImage", [r["name"] for r in records])
        for version in ("0.5.0-beta/1", "../0.5.0", "0.5.0-beta.0", "0.5.0-beta.1\n"):
            with self.subTest(version=version), self.assertRaises(ValueError):
                asset_names(version)

    def test_checksum_assets_are_rejected(self):
        for name in ["SHA256SUMS", "SHA256SUMS.txt", "app.sha256", "sources.sha256", "checksums.txt"]:
            with self.subTest(name=name):
                path = self.directory / name; path.write_text("duplicate checksum")
                with self.assertRaisesRegex(ValueError, "unexpected"):
                    inventory(self.directory, "0.4.1")
                path.unlink()

    def test_missing_and_invalid_digest_fail(self):
        for value in [None, "", "sha256:" + "0" * 64, "sha512:abc"]:
            remote = copy.deepcopy(self.remote); remote["assets"][0]["digest"] = value
            with self.assertRaisesRegex(ValueError, "digest"):
                verify_github(self.local, remote)
        remote = copy.deepcopy(self.remote); del remote["assets"][0]["digest"]
        with self.assertRaisesRegex(ValueError, "digest"):
            verify_github(self.local, remote)

    def test_size_and_asset_set_fail(self):
        remote = copy.deepcopy(self.remote); remote["assets"][0]["size"] += 1
        with self.assertRaises(ValueError):
            verify_github(self.local, remote)
        for assets in [self.remote["assets"][:-1], self.remote["assets"] + self.remote["assets"][:1]]:
            with self.assertRaisesRegex(ValueError, "set differs"):
                verify_github(self.local, {"assets": assets})

    def test_recomputed_local_hash_detects_corruption(self):
        (self.directory / self.local[0]["name"]).write_bytes(b"corrupted")
        with self.assertRaisesRegex(ValueError, "digest"):
            verify_github(inventory(self.directory, "0.4.1"), self.remote)

    def test_missing_asset_fails(self):
        (self.directory / self.local[0]["name"]).unlink()
        with self.assertRaisesRegex(ValueError, "missing"):
            inventory(self.directory, "0.4.1")


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def run_record(workflow, source):
    return dict(workflowName=workflow, event="workflow_dispatch", headSha=source, status="completed",
                conclusion="success", url=f"https://github.com/{APPLICATION}/actions/runs/123")


def fixture_inputs(project, cache):
    """Use small bytes with real pin-selection, APT and platform record shapes."""
    def record(filename, **fields):
        path = cache / filename
        path.write_bytes((filename + " fixture\n").encode())
        return dict(filename=filename, sha256=digest(path), **fields)

    linux = {name: record(filename) for name, filename in [("ffmpeg", "ffmpeg-linux"), ("yt-dlp", "yt-linux"),
                                                          ("whisper", "whisper-source.tar.gz"), ("runtime", "runtime")]}
    linux["whisper"]["revision"] = "1" * 40
    windows = [record("ffmpeg-win", name="ffmpeg"), record("yt-win", name="yt-dlp")]
    ffmpeg_hashes = [linux["ffmpeg"]["sha256"], windows[0]["sha256"]]
    lock = dict(downloads=[record("ffmpeg-source.tar", name="ffmpeg-source", for_binary_sha256=ffmpeg_hashes),
                           record("ffmpeg-recipes.tar", name="ffmpeg-build-recipes", for_binary_sha256=ffmpeg_hashes),
                           record("yt-source.tar", name="yt-dlp-source",
                                  for_binary_sha256=[linux["yt-dlp"]["sha256"], windows[1]["sha256"]])],
                qt=dict(version="6.8.3", downloads=[record("qtbase.tar", revision="6.8.3")]),
                ffmpeg_dependencies=dict(for_binary_sha256=ffmpeg_hashes,
                    downloads=[record("codec.tar", kind="ffmpeg-dependency-source", required_notices=["LICENSE"],
                                      configure_flags=["--enable-libcodec"], revision="2" * 40,
                                      for_binary_sha256=ffmpeg_hashes)]),
                linux_sdk_dependencies=dict(qt="6.8.3", downloads=[record("icu-linux.tar")]),
                linux_appimage_runtime=dict(for_binary_sha256=linux["runtime"]["sha256"], downloads=[
                    record("runtime-source.tar", kind="runtime-source", required_notices=["LICENSE"],
                           for_binary_sha256=[linux["runtime"]["sha256"]])]),
                windows_sdk_dependencies=dict(qt="6.8.3", downloads=[record("mesa.tar"), record("llvm.tar")],
                                               upstream_qt_binary=record("qt-llvmpipe.zip")))
    inno = dict(compiler=record("iscc.exe"), source=record("inno-source.tar"))
    platform_locks = {"linux": dict(downloads=linux, qt="6.8.3"),
                      "windows": dict(downloads=windows, qt="6.8.3", whisper=dict(revision=linux["whisper"]["revision"]))}
    locked = {"packaging/source-inputs.json": lock, "packaging/windows/inno-setup.json": inno}
    locked.update({f"packaging/{platform}/dependencies.json": value for platform, value in platform_locks.items()})
    for name in (*RETAINED_SOURCE_FILES, *WINDOWS_SOURCE_FILES, *locked):
        path = project / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if name in locked:
            write_json(path, locked[name])
        else:
            path.write_bytes(b"mock committed build recipe\n")
    sdk = cache / "qt-sdk-build-settings.tar"
    sdk.write_bytes(b"mock settings archive\n")
    package, version = "fixture-lib", "1.0-1"
    lib = dict(provider="deb", source_package=package, source_version=version, payload="usr/lib/libfixture.so",
               payload_sha256="f" * 64)
    files = [record(name) for name in ("fixture-lib_1.0-1.dsc", "fixture-lib_1.0.orig.tar.gz")]
    for entry in files:
        entry["size"] = (cache / entry["filename"]).stat().st_size
    apt = [dict(entry, name="ubuntu-source-" + entry["filename"], retrieval="apt-get source --download-only --only-source",
                source_packages=[dict(name=package, version=version)]) for entry in files]
    provenance = {"linux-library-provenance.json": dict(libraries=[lib]),
                  "linux-source-provenance.json": dict(downloads=apt, packages=[dict(
                      source_package=package, source_version=version, payloads=[lib], files=files)])}
    for name, data in provenance.items():
        write_json(cache / name, data)
    common = dict(qt="6.8.3", source_inputs=lock, qt_sdk_settings_sha256=digest(sdk))
    return {
        "linux": (
            list(linux.values()) + source_records(lock, linux.values(), "6.8.3") + lock["linux_sdk_dependencies"]["downloads"]
            + lock["linux_appimage_runtime"]["downloads"] + apt,
            [project / "packaging/linux/dependencies.json", sdk, *(cache / name for name in provenance),
             *(project / name for name in RETAINED_SOURCE_FILES)],
            dict(common, platform="Linux x86_64", dependencies=platform_locks["linux"],
                 files=[dict(path=lib["payload"], sha256=lib["payload_sha256"]), *(dict(path="usr/share/transcribe/" + name,
                        sha256=digest(cache / name)) for name in provenance)])),
        "windows": (
            windows + source_records(lock, windows, "6.8.3") + lock["windows_sdk_dependencies"]["downloads"]
            + [lock["windows_sdk_dependencies"]["upstream_qt_binary"], *inno.values(), linux["whisper"]],
            [project / "packaging/windows/dependencies.json", sdk, *(project / name for name in (*RETAINED_SOURCE_FILES, *WINDOWS_SOURCE_FILES))],
            dict(common, platform="Windows 11 x64", downloads=windows, whisper=linux["whisper"]["revision"], installer_compiler=inno))}


class SplitDistributionTests(unittest.TestCase):
    version = "0.6.0"

    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = Path(d.name)
        self.project = self.root / "checkout"
        self.project.mkdir()
        git = ["git", "-C", str(self.project)]
        subprocess.run(git + ["init", "-q"], check=True)
        (self.project / "CMakeLists.txt").write_text(f"project(transcribe VERSION {self.version})\n", encoding="utf-8")
        cache = self.root / "inputs-cache"
        cache.mkdir()
        materials = fixture_inputs(self.project, cache)
        subprocess.run(git + ["add", "."], check=True)
        subprocess.run(git + ["-c", "user.name=Fixture", "-c", "user.email=test@example.invalid",
                              "-c", "commit.gpgsign=false", "commit", "-qm", "fixture"], check=True)
        self.source = subprocess.check_output(git + ["rev-parse", "HEAD"], text=True).strip()
        self.identity = dict(application_version=self.version, source=self.source)
        self.linux, self.windows, self.setup, self.sources = names(self.version)
        candidates = self.root / "candidates"
        evidence = self.root / "evidence"
        candidates.mkdir()
        evidence.mkdir()
        label = f"-release-{self.source[:12]}-run-1234"
        lp = candidates / self.linux.replace(".AppImage", label + ".AppImage")
        wp = candidates / self.windows.replace(".zip", label + ".zip")
        setup = wp.with_suffix("").with_name(wp.stem + "-setup.exe")
        lp.write_bytes(b"mock Linux AppImage")
        setup.write_bytes(b"mock setup")
        identity = dict(self.identity, dirty=False, tested=True, release=True, source_fingerprint="a" * 64,
                        source_offer=source_url(self.version))
        manifests = []
        input_paths = self.input_paths = []
        for platform, path, extra in [("linux", lp, dict(real_smoke=True)), ("windows", wp, {})]:
            records, files, fields = materials[platform]
            data = dict(identity, **fields, **extra)
            manifest = candidates / "package-manifest.json"
            write_json(manifest, data)
            inputs = path.with_name(path.name + ".build-inputs.tar.gz")
            archive_inputs(records, cache, inputs, [manifest, *files])
            if platform == "linux":
                linux_manifest_hash = digest(manifest)
            input_paths.append(inputs)
            manifests.append(data)
        with zipfile.ZipFile(wp, "w") as archive:
            archive.write(manifest, "Transcribe/package-manifest.json")
        shutil.copyfile(manifest, wp.with_name(wp.name + ".manifest.json"))
        manifests[0]["artifacts"] = dict(image_sha256=digest(lp), build_inputs_sha256=digest(input_paths[0]))
        write_json(lp.with_name(lp.name + ".json"), manifests[0])
        write_json(wp.with_name(wp.name + ".validation.json"), dict(self.identity, dirty=False, real_gui_cli_speech=True,
                   zip_sha256=digest(wp), setup_sha256=digest(setup), build_inputs_sha256=digest(input_paths[1])))
        write_json(setup.with_name(setup.name + ".validation.json"), dict(self.identity, dirty=False, installer_lifecycle=True,
                   setup_sha256=digest(setup)))
        candidate = candidates / "candidate.json"
        write_json(candidate, dict(filename=lp.name, source=self.source, sha256=digest(lp),
                                   build_inputs_filename=input_paths[0].name, build_inputs_sha256=digest(input_paths[0])))
        for i, (distro, container) in enumerate((("ubuntu-24.04", "ubuntu:24.04"), ("debian-13", "debian:13-slim"))):
            target = candidates / "clean-evidence" / distro / "validation.json"
            target.parent.mkdir(parents=True)
            write_json(target, dict(source=self.source, sha256=digest(lp), manifest_sha256=linux_manifest_hash,
                                    input_sha256={"APPIMAGE_SHA256": digest(lp), "AUDIO_SHA256": "a" * 64, "MODEL_SHA256": "b" * 64},
                                    offline=True, real_smoke=True, container=container, container_image=f"sha256:{i:064x}"))
        source_archive = self.root / self.sources
        archive_application(self.project, self.version, self.source, source_archive)
        write_json(evidence / "linux-ci-artifact.json", run_record("Linux portable GUI", self.source))
        write_json(evidence / "windows-ci-artifact.json", run_record("CI", self.source))
        write_json(evidence / "release-validation.json", dict(self.identity, manual={"windows_11_setup": {"sha256": digest(setup), "outcome": "passed", "os_build": "fixture"}},
                   real_whisper_run=run_record("Real Whisper smoke", self.source)))
        write_json(evidence / "source-offer-verification.json", dict(self.identity, materials_reviewed=True,
                   blocking_issues=[], review="Fixture only", source_archive_sha256=digest(source_archive),
                   build_inputs_sha256={platform: digest(path) for platform, path in zip(["linux", "windows"], input_paths)}))
        self.delivery = self.root / "delivery"
        self.app = self.delivery / "application"
        self.materials = self.delivery / "build-inputs"
        self.args = SimpleNamespace(directory=self.delivery, version=self.version, source=self.source,
                                    linux_candidate=candidate, windows_zip=wp, evidence=evidence)

    def verify(self):
        return verified_distribution(self.materials, self.version, self.source, self.app, self.project)

    def test_stage_and_verify_both_releases(self):
        stage(self.args, self.project)
        app, materials = self.verify()
        self.assertEqual(len(app), 3)
        self.assertEqual(len(materials), 12)
        for records, repo in [(app, APPLICATION), (materials, MATERIALS)]:
            remote = {"url": f"https://api.github.com/repos/{repo}/releases/1", "draft": False, "prerelease": False,
                      "tag_name": "v" + self.version, "body": f"Application commit: `{self.source}`\n{source_url(self.version)}",
                      "assets": [{"name": item["name"], "size": item["size"], "digest": "sha256:" + item["sha256"],
                                  "state": "uploaded"} for item in records]}
            verify_release(records, remote, repo, self.version, self.source, public=True)
            for field, value in [("draft", True), ("prerelease", True), ("body", "other commit"),
                                 ("tag_name", "v0.5.0"), ("url", "https://api.github.com/repos/wrong/repo/releases/1")]:
                with self.subTest(field=field), self.assertRaises(ValueError):
                    verify_release(records, dict(remote, **{field: value}), repo, self.version, self.source, public=True)
            remote["assets"][0]["state"] = "starter"
            with self.assertRaisesRegex(ValueError, "Incomplete"):
                verify_release(records, remote, repo, self.version, self.source)

    def test_missing_extra_corrupted_or_mismatched_assets(self):
        stage(self.args, self.project)
        for directory, name in [(self.app, self.setup), (self.materials, self.sources)]:
            path = directory / name
            content = path.read_bytes()
            path.unlink()
            with self.assertRaisesRegex(ValueError, "missing"):
                self.verify()
            path.write_bytes(content + b"corrupt")
            with self.assertRaisesRegex(ValueError, "digest or size"):
                self.verify()
            path.write_bytes(content)
            extra = directory / "unexpected.json"
            extra.write_bytes(b"{}")
            with self.assertRaisesRegex(ValueError, "unexpected"):
                self.verify()
            extra.unlink()
        for key, value in [("source", "f" * 40), ("application_version", "9.9.9")]:
            path = self.materials / DISTRIBUTION
            initial = json.loads(path.read_text(encoding="utf-8"))
            write_json(path, dict(initial, **{key: value}))
            with self.assertRaisesRegex(ValueError, "Version or application source mismatch"):
                self.verify()
            write_json(path, initial)

    def mutate_archive(self, original, path, case):
        members = original.copy()
        index = json.loads(members.pop("build-inputs.json"))
        manifest = "materials/package-manifest.json"
        payload = "inputs/ffmpeg-source.tar"
        if case == "manifest only":
            members = {manifest: members[manifest]}
            index.update(downloads=[], files={manifest: index["files"][manifest]})
        elif case == "missing dependency":
            members.pop(payload, None)
            index["files"].pop(payload, None)
            index["downloads"] = [record for record in index["downloads"] if record["filename"] != "ffmpeg-source.tar"]
        elif case == "missing physical member":
            members.pop(payload, None)
        elif case == "incorrect internal digest":
            index["files"][payload] = "e" * 64
        elif case == "modified bytes":
            members[payload] = b"other bytes"
        elif case == "modified pin":
            members[payload] = b"other bytes"
            checksum = hashlib.sha256(members[payload]).hexdigest()
            index["files"][payload] = checksum
            next(record for record in index["downloads"] if record["filename"] == "ffmpeg-source.tar")["sha256"] = checksum
        elif case == "unexpected member":
            members["materials/unexpected"] = b"unexpected"
        elif case == "unsafe path":
            members["materials/../unsafe"] = b"unsafe"
        elif case == "wrong manifest":
            members[manifest] = b"{}"
            index["files"][manifest] = hashlib.sha256(members[manifest]).hexdigest()
        with tarfile.open(path, "w:gz") as archive:
            entries = [("build-inputs.json", json.dumps(index).encode()), *members.items()]
            if case == "duplicate member":
                entries.append((manifest, members[manifest]))
            for name, body in entries:
                item = tarfile.TarInfo(name)
                item.size = len(body)
                archive.addfile(item, io.BytesIO(body))
            if case in ("symlink", "hardlink", "directory"):
                item = tarfile.TarInfo("materials/link")
                item.type = {"symlink": tarfile.SYMTYPE, "hardlink": tarfile.LNKTYPE, "directory": tarfile.DIRTYPE}[case]
                item.linkname = manifest
                archive.addfile(item)

    def test_reject_incomplete_or_modified_retained_archives(self):
        stage(self.args, self.project)
        path = self.input_paths[0]
        windows = self.input_paths[1]
        with tarfile.open(path) as archive:
            original = {entry.name: archive.extractfile(entry).read() for entry in archive}
        sidecar = path.with_name(path.name.removesuffix(".build-inputs.tar.gz") + ".json")
        candidate = self.args.linux_candidate
        offer = self.args.evidence / "source-offer-verification.json"
        records = {p: json.loads(p.read_text(encoding="utf-8")) for p in (sidecar, candidate, offer)}
        for case in ("manifest only", "missing dependency", "missing physical member", "incorrect internal digest",
                     "modified bytes", "modified pin", "duplicate member", "unexpected member", "unsafe path",
                     "wrong manifest", "wrong platform", "symlink", "hardlink", "directory"):
            with self.subTest(case=case):
                if case == "wrong platform":
                    shutil.copyfile(windows, path)
                else:
                    self.mutate_archive(original, path, case)
                checksum = digest(path)
                records[sidecar]["artifacts"]["build_inputs_sha256"] = checksum
                records[candidate]["build_inputs_sha256"] = checksum
                records[offer]["build_inputs_sha256"]["linux"] = checksum
                for target, record in records.items():
                    write_json(target, record)
                self.args.directory = self.root / ("bad-stage-" + case)
                with self.assertRaisesRegex(ValueError, "[Rr]etained|[Bb]uild.input"):
                    stage(self.args, self.project)
                self.assertFalse(self.args.directory.exists())

                # Replace both the content and the outer inventory/evidence in an already staged release.
                replacements = {self.materials / (self.linux + ".build-inputs.tar.gz"): path,
                                self.materials / (self.linux + ".json"): sidecar,
                                self.materials / offer.name: offer}
                distribution = self.materials / DISTRIBUTION
                inventory_record = json.loads(distribution.read_text(encoding="utf-8"))
                for target, origin in replacements.items():
                    shutil.copyfile(origin, target)
                    next(item for item in inventory_record["build_input_assets"] if item["name"] == target.name).update(
                        size=target.stat().st_size, sha256=digest(target))
                write_json(distribution, inventory_record)
                with self.assertRaisesRegex(ValueError, "[Rr]etained|[Bb]uild.input"):
                    self.verify()

    def test_linux_reports_must_identify_independent_containers(self):
        stage(self.args, self.project)
        validation = self.materials / "release-validation.json"
        original = json.loads(validation.read_text(encoding="utf-8"))
        ubuntu, debian = "ubuntu-24.04", "debian-13"
        reports = original["linux_clean"]
        cases = [{ubuntu: reports[ubuntu], debian: reports[ubuntu]},
                 {ubuntu: reports[debian], debian: reports[debian]},
                 {ubuntu: reports[debian], debian: reports[ubuntu]}]
        for field, value in [("container", None), ("container_image", None), ("container_image", "sha256:0123"),
                             ("container_image", reports[debian]["container_image"]),
                             ("sha256", "a" * 64), ("source", "f" * 40), ("input_sha256", {}), ("manifest_sha256", "f" * 64),
                             ("input_sha256", dict(reports[ubuntu]["input_sha256"], AUDIO_SHA256="f" * 64)),
                             ("input_sha256", dict(reports[ubuntu]["input_sha256"], MODEL_SHA256="not-a-hash"))]:
            report = dict(reports[ubuntu])
            if value is None:
                del report[field]
            else:
                report[field] = value
            cases.append(dict(reports, **{ubuntu: report}))
        distribution = self.materials / DISTRIBUTION
        inventory_record = json.loads(distribution.read_text(encoding="utf-8"))
        for i, clean in enumerate(cases):
            with self.subTest(case=i):
                write_json(validation, dict(original, linux_clean=clean))
                item = next(item for item in inventory_record["build_input_assets"] if item["name"] == validation.name)
                item.update(size=validation.stat().st_size, sha256=digest(validation))
                write_json(distribution, inventory_record)
                with self.assertRaisesRegex(ValueError, "container|offline real smoke"):
                    self.verify()
                for name, report in clean.items():
                    write_json(self.args.linux_candidate.parent / "clean-evidence" / name / "validation.json", report)
                self.args.directory = self.root / f"invalid-{i}"
                with self.assertRaisesRegex(ValueError, "container|offline real smoke"):
                    stage(self.args, self.project)
                self.assertFalse(self.args.directory.exists())

    def test_staging_rejects_mixed_version_and_unreviewed_offer(self):
        validation = self.args.windows_zip.with_name(self.args.windows_zip.name + ".validation.json")
        initial = json.loads(validation.read_text(encoding="utf-8"))
        write_json(validation, dict(initial, application_version="0.5.0"))
        with self.assertRaisesRegex(ValueError, "Version or application source mismatch"):
            stage(self.args, self.project)
        write_json(validation, initial)
        offer = self.args.evidence / "source-offer-verification.json"
        initial = json.loads(offer.read_text(encoding="utf-8"))
        write_json(offer, dict(initial, blocking_issues=["under review"]))
        with self.assertRaisesRegex(ValueError, "Source offer not reviewed"):
            stage(self.args, self.project)
        self.assertFalse(self.delivery.exists())


if __name__ == "__main__":
    unittest.main()
