"""Exercise the candidate setup on a disposable native Windows user profile only."""
import argparse
import ctypes
import csv
from ctypes import wintypes
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import winreg
import zipfile

from package_archive import digest, verify_payload
from windows_smoke_data import probe_cli, probe_gui, seed_data, verify_data

APP_ID = "31cf078e-25eb-490a-b21b-6e06896b905b"
UNINSTALL = rf"Software\Microsoft\Windows\CurrentVersion\Uninstall\{APP_ID}_is1"
INTEGRATION = rf"Software\Transcribe\{APP_ID}"
ENVIRONMENT = "Environment"
SILENT = ["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART"]


def require(condition, reason):
    if not condition:
        raise RuntimeError(reason)


def registry_value(key, name):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key) as handle:
            return winreg.QueryValueEx(handle, name)
    except FileNotFoundError:
        return None


def key_exists(key):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key):
            return True
    except FileNotFoundError:
        return False


def registry_values(key):
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key) as handle:
        return {name: (value, kind) for name, value, kind in
                (winreg.EnumValue(handle, i) for i in range(winreg.QueryInfoKey(handle)[1]))}


def folder(csidl):
    value = ctypes.create_unicode_buffer(260)
    if ctypes.windll.shell32.SHGetFolderPathW(None, csidl, None, 0, value):
        raise RuntimeError(f"Cannot find shell folder {csidl}")
    return Path(value.value)


def installed_root(destination, version):
    require(registry_value(UNINSTALL, "DisplayVersion")[0] == version, "Wrong Installed Apps version")
    require(Path(registry_value(UNINSTALL, "InstallLocation")[0]) == destination, "Wrong registered path")
    gui = Path(registry_value(UNINSTALL, "DisplayIcon")[0])
    require(gui.is_file() and gui.parents[2] == destination, "Missing installed GUI in a private slot")
    return gui.parents[1]


def uninstall(destination, log):
    entry = registry_value(UNINSTALL, "UninstallString")
    if not entry:
        return
    executable = Path(entry[0].strip('"'))
    require(executable.parent == destination and executable.is_file(), "Unexpected uninstaller; refusing to run it")
    subprocess.run([executable, *SILENT, f"/LOG={log}"], check=True, timeout=180)
    # Inno's second process must first terminate this launcher before it can
    # delete the original executable and finish removing the install root.
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        if log.is_file() and "Uninstallation process succeeded." in log.read_text(encoding="utf-8-sig", errors="replace"):
            break
        time.sleep(0.1)
    else:
        raise RuntimeError("Uninstaller second phase did not report success")
    require(not executable.exists() and not key_exists(UNINSTALL), "Uninstaller or registration survived")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("setup", "archive", "iscc", "workspace", "backend-probe", "backend-dependency"):
        parser.add_argument(arg.replace("-", "_"), type=Path)
    parser.add_argument("source")
    parser.add_argument("--disposable-profile", action="store_true", required=True,
                        help="Confirm that native Known Folders and HKCU belong to a disposable profile")
    args = parser.parse_args()
    root = args.workspace.resolve()
    root.mkdir(exist_ok=False)
    custom = root / "Проверка 😀 custom"
    profile, local, programs, desktop_dir = (folder(csidl) for csidl in (40, 28, 2, 16))
    require(Path(os.environ["USERPROFILE"]).resolve() == profile.resolve()
            and Path(os.environ["LOCALAPPDATA"]).resolve() == local.resolve()
            and not any(os.environ.get(key) for key in ("TRANSCRIBE_HOME", "TRANSCRIBE_GUI_SETTINGS_FILE")),
            "Installer test needs the disposable profile with no Transcribe data overrides")
    for directory in (local, programs, desktop_dir):
        require(directory.is_relative_to(profile) and directory.resolve().is_relative_to(profile.resolve()),
                f"Refusing a Known Folder redirected outside the disposable profile: {directory}")
    default = local / "Programs" / "Transcribe"
    start = programs / "Transcribe.lnk"
    desktop = desktop_dir / "Transcribe.lnk"
    data, results = local / "Transcribe", profile / "Transcriptions"
    # Qt 6.8.3 uses FOLDERID_LocalAppData followed by organization/application.
    settings = data / "Transcribe/settings.ini"
    require(not any(os.path.lexists(p)
                    for p in (default, start, desktop, data, results)) and
            not any(key_exists(k) for k in (UNINSTALL, INTEGRATION)),
            "Installer test requires a disposable profile without an existing Transcribe installation or shortcuts")
    # These default data roots must be new; seed before any setup or uninstall.
    history = root / "external-history"
    sentinels = seed_data(data, settings, results, history)
    original_path = registry_value(ENVIRONMENT, "Path")
    before_setup = digest(args.setup)
    with zipfile.ZipFile(args.archive) as z:
        manifest_bytes = z.read("Transcribe/package-manifest.json")
    version = json.loads(manifest_bytes.decode("utf-8-sig"))["application_version"]

    def run_setup(exe, label, directory=None, options=(), expected=0, visible=False):
        extra = [] if directory is None else [f"/DIR={directory}"]
        mode = ["/SILENT", *SILENT[1:]] if visible else SILENT
        run = subprocess.run([exe, *mode, f"/LOG={root / (label + '.log')}", *extra, *options], timeout=240)
        require(run.returncode == expected, f"{label}: expected exit {expected}, got {run.returncode}")
        verify_data(sentinels)

    fixture = root / "fixture"
    (fixture / "bin/tools").mkdir(parents=True)
    marker = fixture / "bin/tools/.transcribe-bundle"
    marker.write_bytes(b"1\n")
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.SetFileAttributesW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD]
    if not kernel.SetFileAttributesW(str(marker), 2):  # FILE_ATTRIBUTE_HIDDEN
        raise ctypes.WinError(ctypes.get_last_error())
    (fixture / "bin/transcribe-gui.exe").write_bytes(b"controlled previous version fixture\n")
    (fixture / "package-manifest.json").write_bytes(b"{}\n")
    payload_list = root / "payload-files.txt"
    payload_list.write_text("bin\\transcribe-gui.exe\nbin\\tools\\.transcribe-bundle\npackage-manifest.json\n",
                            encoding="utf-8-sig")
    script = Path(__file__).resolve().parents[1] / "packaging/windows/transcribe.iss"
    for name, value in [("previous", "0.0.0"), ("negative", version)]:
        subprocess.run([args.iscc, "/Qp", f"/O{root}", f"/DOutputName={name}", f"/DPayload={fixture}", f"/DPayloadList={payload_list}",
                        f"/DAppVersion={value}", f"/DNumericVersion={value.split('-')[0]}",
                        "/DLifecycleFixture", script], check=True, timeout=120)

    modes = [("silent", True, ()), ("verysilent", False, ()), ("nocancel", False, ("/NOCANCEL",))]

    def reject_incomplete(label, directory, visible, options):
        run_setup(root / "negative.exe", label, directory, ("/fixture=incomplete", *options),
                  expected=4, visible=visible)
        log = (root / f"{label}.log").read_text(encoding="utf-8-sig")
        require("Missing application file: bin\\tools\\.transcribe-bundle" in log and "Rolling back changes" in log,
                "Expected post-extraction completeness check and rollback")

    # Seed a representatively expandable Path under the disposable account, not the machine.
    baseline = (original_path or ("", winreg.REG_EXPAND_SZ))[0] + r";%SystemRoot%\example;"
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, ENVIRONMENT) as handle:
        winreg.SetValueEx(handle, "Path", 0, winreg.REG_EXPAND_SZ, baseline)
    try:
        for label, visible, options in modes:
            rejected = root / f"incomplete-{label}"
            reject_incomplete(f"first-{label}", rejected, visible, options)
            require(not rejected.exists() and not key_exists(UNINSTALL) and not key_exists(INTEGRATION)
                    and not start.exists() and not desktop.exists()
                    and registry_value(ENVIRONMENT, "Path") == (baseline, winreg.REG_EXPAND_SZ),
                    "Incomplete first installation left files or integrations")
        run_setup(args.setup, "default", options=("/LANG=en",))
        fresh = installed_root(default, version)
        require((fresh / "package-manifest.json").read_bytes() == manifest_bytes, "Default payload differs from ZIP")
        verify_payload(fresh, args.source)
        require(start.is_file() and not desktop.exists(), "Default shortcut tasks are wrong")
        uninstall(default, root / "uninstall-default.log")
        require(not start.exists() and not fresh.exists(), "Default uninstall left owned files")
        verify_data(sentinels)

        empty = root / "Пустая папка 😀"
        empty.mkdir()
        for fault, log_message in [("attributes-denied", "Cannot inspect folder attributes (5)"),
                                   ("enumeration-interrupted", "Cannot finish folder enumeration (5)")]:
            run_setup(root / "negative.exe", fault, empty, (f"/fixture={fault}",), expected=7)
            require(log_message in (root / f"{fault}.log").read_text(encoding="utf-8-sig"),
                    f"{fault}: did not exercise the intended inspection failure")
        require(not key_exists(UNINSTALL) and not list(empty.iterdir()), "Inspection error wrote installation files")
        junction = root / "Junction"
        subprocess.run(f'cmd.exe /d /c mklink /J "{junction}" "{empty}"', check=True, timeout=30)
        try:
            run_setup(args.setup, "refuse-junction", junction, expected=7)
            require(not list(empty.iterdir()), "Setup followed junction")
        finally:
            junction.rmdir()

        sid = next(csv.reader(subprocess.check_output(["whoami.exe", "/user", "/fo", "csv", "/nh"],
                                                     text=True, timeout=30).splitlines()))[1]
        # Deny only FILE_LIST_DIRECTORY; the folder's attributes remain readable.
        acl = ["icacls.exe", empty]
        subprocess.run([*acl, "/deny", f"*{sid}:(RD)"], check=True, timeout=30)
        try:
            run_setup(args.setup, "refuse-denied-list", empty, expected=7)
            require("Cannot start folder enumeration (5)" in
                    (root / "refuse-denied-list.log").read_text(encoding="utf-8-sig"),
                    "ACL test did not reach actual access-denied enumeration")
        finally:
            subprocess.run([*acl, "/remove:d", f"*{sid}"], check=True, timeout=30)
        require(not key_exists(UNINSTALL) and not list(empty.iterdir()), "ACL failure wrote installation files")
        run_setup(root / "previous.exe", "existing-empty", empty)
        require(installed_root(empty, "0.0.0").is_dir(), "Setup refused a confirmed empty Unicode folder")
        uninstall(empty, root / "uninstall-empty.log")

        portable = root / "Portable"
        (portable / "bin").mkdir(parents=True)
        marker = portable / "bin/transcribe-gui.exe"
        marker.write_bytes(b"do not overwrite")
        run_setup(args.setup, "refuse-portable", portable, expected=7)
        require(not key_exists(UNINSTALL) and marker.read_bytes() == b"do not overwrite", "Portable copy changed")
        run_setup(root / "previous.exe", "previous", custom, ("/LANG=ru", "/TASKS=userpath,desktopicon"))
        old = installed_root(custom, "0.0.0")
        require((old / "bin/tools/.transcribe-bundle").read_bytes() == b"1\n",
                "Setup omitted the explicitly staged hidden bundle marker")
        start_hash, desktop_hash = digest(start), digest(desktop)
        old_slots = sorted(custom.glob("application-*"))
        old_path = (f"{baseline};{old / 'bin'}", winreg.REG_EXPAND_SZ)
        require(registry_value(ENVIRONMENT, "Path") == old_path, "Previous PATH integration is wrong")
        old_registration = registry_values(UNINSTALL)
        previous_uninstaller = Path(old_registration["UninstallString"][0].strip('"'))
        previous_files = {file: digest(file) for file in
                          (previous_uninstaller, previous_uninstaller.with_suffix(".dat"), old / "bin/transcribe-gui.exe")}

        def require_previous(label):
            require(registry_values(UNINSTALL) == old_registration and installed_root(custom, "0.0.0") == old,
                    f"{label}: previous Installed Apps registration changed")
            require(all(digest(file) == checksum for file, checksum in previous_files.items()),
                    f"{label}: previous uninstaller, log or application changed")
            require(sorted(custom.glob("application-*")) == old_slots and digest(start) == start_hash
                    and digest(desktop) == desktop_hash and registry_value(ENVIRONMENT, "Path") == old_path,
                    f"{label}: previous integrations changed or a staged payload survived")

        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, UNINSTALL, 0, winreg.KEY_SET_VALUE) as key:
            winreg.SetValueEx(key, "DisplayIcon", 0, winreg.REG_SZ, str(portable / "bin/transcribe-gui.exe"))
            try:
                run_setup(args.setup, "refuse-unowned-registration", custom, expected=7)
                require(marker.read_bytes() == b"do not overwrite", "Setup used an unowned registration")
            finally:
                value, kind = old_registration["DisplayIcon"]
                winreg.SetValueEx(key, "DisplayIcon", 0, kind, value)
        require_previous("refuse-unowned-registration")

        def fail_uninstall_log(label):
            run_setup(root / "negative.exe", label, custom, ("/fixture=uninstall-log",), expected=4)
            log = (root / f"{label}.log").read_text(encoding="utf-8-sig")
            events = ["Will append to existing uninstall log", "Writing uninstall key values",
                      "Fault fixture: locked previous uninstall log before Save.", "Fatal exception during installation process",
                      "Rolling back changes", "Previous uninstall information preserved"]
            positions = [log.find(event) for event in events]
            require(-1 not in positions and positions == sorted(positions), "Expected late uninstall-log failure and recovery")
            require_previous(label)

        fail_uninstall_log("uninstall-log-before-uninstall")
        uninstall(custom, root / "uninstall-recovered.log")
        require(not previous_uninstaller.exists() and not old.exists() and not start.exists() and not desktop.exists()
                and registry_value(ENVIRONMENT, "Path") == (baseline, winreg.REG_EXPAND_SZ),
                "Recovered previous installation could not uninstall normally")
        verify_data(sentinels)
        run_setup(root / "previous.exe", "previous-reinstalled", custom, ("/LANG=ru", "/TASKS=userpath,desktopicon"))
        old = installed_root(custom, "0.0.0")
        old_registration = registry_values(UNINSTALL)
        previous_files = {file: digest(file) for file in
                          (previous_uninstaller, previous_uninstaller.with_suffix(".dat"), old / "bin/transcribe-gui.exe")}
        start_hash, desktop_hash = digest(start), digest(desktop)
        old_slots = sorted(custom.glob("application-*"))
        old_path = (f"{baseline};{old / 'bin'}", winreg.REG_EXPAND_SZ)
        fail_uninstall_log("uninstall-log-before-retry")
        for path in (custom / "unrelated.txt", old / "user-file.txt"):
            with path.open("xb") as stream:
                stream.write(b"Unrelated file owned by the user.\n")
            sentinels[path] = b"Unrelated file owned by the user.\n"
        for outcome in ("cancel", "fail"):
            run_setup(root / "negative.exe", outcome, custom, (f"/fixture={outcome}",), expected=5,
                      visible=outcome == "cancel")
            log = (root / f"{outcome}.log").read_text(encoding="utf-8-sig")
            require("Rolling back changes" in log, f"{outcome}: no Inno rollback")
            if outcome == "fail":
                require("transcribe-intentionally-missing-fixture.bin" in log, "Expected write failure path not exercised")
            require_previous(outcome)
        for label, visible, options in modes:
            reject_incomplete(f"upgrade-{label}", custom, visible, options)
            require_previous(label)
        # Simulate a still-open previous file without asking Restart Manager to
        # shut down the test harness that holds its handle.
        kernel.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p,
                                       wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
        kernel.CreateFileW.restype = wintypes.HANDLE
        kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        locked_path = old / "bin/transcribe-gui.exe"
        old_digest = digest(locked_path)
        handle = kernel.CreateFileW(str(locked_path), 0x80000000, 0, None, 3, 0, None)
        if handle == ctypes.c_void_p(-1).value:
            raise ctypes.WinError(ctypes.get_last_error())
        try:
            run_setup(args.setup, "upgrade", custom, ("/LANG=ru", "/TASKS=userpath", "/NOCLOSEAPPLICATIONS"))
        finally:
            kernel.CloseHandle(handle)
        require(digest(locked_path) == old_digest, "Upgrade altered the previous locked file")
        current = installed_root(custom, version)
        require(old != current and (current / "package-manifest.json").read_bytes() == manifest_bytes,
                "Upgrade did not install exactly the ZIP payload in a new slot")
        require(digest(start) != start_hash and not desktop.exists(), "Upgrade did not update shortcuts")
        require(registry_value(ENVIRONMENT, "Path") == (f"{baseline};{current / 'bin'}", winreg.REG_EXPAND_SZ),
                "Upgrade broke PATH or left an outdated entry")
        run_setup(root / "previous.exe", "downgrade", custom, expected=7)
        require(installed_root(custom, version) == current, "Downgrade changed active installation")
        subprocess.run([sys.executable, Path(__file__).with_name("smoke_windows_package.py"), args.archive, args.source,
                        "--installed", current, "--backend-probe", args.backend_probe,
                        "--backend-dependency", args.backend_dependency], check=True, timeout=180)
        environment = dict(os.environ, PATH=os.environ["SystemRoot"] + "\\System32")
        probe_cli(current / "bin", root, environment, data, results)
        verify_data(sentinels)
        probe_gui(current / "bin", root, environment, settings, history)
        sentinels[settings] = settings.read_bytes()  # Keep the new history written by the app.
        uninstall(custom, root / "uninstall-custom.log")
        require(not start.exists() and not desktop.exists() and not key_exists(INTEGRATION), "Uninstall left integration")
        require(registry_value(ENVIRONMENT, "Path") == (baseline, winreg.REG_EXPAND_SZ), "Uninstall did not restore PATH")
        require(not current.exists() and not (old / "bin/transcribe-gui.exe").exists(), "Uninstall left owned payload")
        verify_data(sentinels)
        require(digest(args.setup) == before_setup, "Setup changed during testing")
    finally:
        try:
            registered = registry_value(UNINSTALL, "InstallLocation")
            if registered:
                destination = Path(registered[0])
                require(destination in (custom, default, root / "Пустая папка 😀"), "Refusing to clean an unexpected installation")
                uninstall(destination, root / "cleanup.log")
        finally:
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, ENVIRONMENT) as handle:
                if original_path is not None:
                    winreg.SetValueEx(handle, "Path", 0, original_path[1], original_path[0])
                else:
                    winreg.DeleteValue(handle, "Path")
    print("Installer lifecycle passed: default/custom Unicode paths, tasks, upgrade, failure/cancel, downgrade and uninstall")


if __name__ == "__main__":
    main()
