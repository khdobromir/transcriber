# Windows build, installer and ZIP packaging

[Source build](from-source.md) · [User installation](../user/quick-start.md)
· [Manual acceptance](../testing/manual.md)

The distribution target is Windows 11 x64. CI executes MSVC/Qt on Windows Server
2022 runners; that does not replace a clean Windows 11 desktop check. Local
cross-compilation proves compilation only, not native process/DLL behavior.

Install Visual Studio 2022 C++ workload/Windows SDK, CMake 3.24+, Git, PowerShell 7, Python
3.11+ and official shared Qt 6.8.3 MSVC x64. In PowerShell from the repository:

```powershell
./scripts/package-windows.ps1 -QtRoot C:/Qt/6.8.3/msvc2022_64
# A clean release candidate with additional public-fixture real ASR:
./scripts/package-windows.ps1 -QtRoot C:/Qt/6.8.3/msvc2022_64 -Release -RealSmoke -TestInstaller
```

The packager builds/tests Transcribe once, deploys Qt/QML, builds pinned
whisper.cpp and verifies the FFmpeg/yt-dlp hashes. One staged tree produces both
the final ZIP and `-setup.exe`. The script downloads the exact Inno Setup 6
compiler from [its lock](../../packaging/windows/inno-setup.json), verifies its
SHA-256 and extracts it in upstream portable mode into that run's work directory.
It neither installs the application nor publishes a Release by default.
`-WorkDirectory` and `-Destination` select workspace/output. Diagnostic-only
`-SkipTests` is recorded; release mode rejects it and a dirty tree.

`-TestInstaller` **requires a disposable Windows user or VM** without any
Transcribe installation or shortcuts. It exercises HKCU, the Start Menu,
desktop, installed CLI/GUI and uninstaller. The harness requires explicit
confirmation from `-TestInstaller`, verifies native Known Folders against the
profile, and refuses pre-existing data or installer paths. It seeds synthetic
settings, saved history, model placeholders and transcripts in the actual default
locations; use a fresh profile for each run. Portable ZIP smoke uses temporary
explicit data/settings overrides. Do not use `-TestInstaller` on your personal account.

`dist` receives a version/source/run ZIP and setup EXE, their manifest/validation
JSON and retained `.build-inputs.tar.gz`. The sidecars tie both binaries to the
same source and payload. No standalone checksum files are generated; existing
candidates are not overwritten. Use the [release procedure](releasing.md) to
stage canonical names and publish matching source materials before the binaries.

## Installation and upgrades

Setup is per-user, defaults to `%LOCALAPPDATA%\Programs\Transcribe` and
accepts a custom empty local directory (Unicode and spaces supported). It refuses
an existing portable or unrelated nonempty directory, and roots/paths through
junctions and symbolic links. If setup cannot inspect the folder or an ancestor
(including an access-denied or interrupted directory listing), it refuses to
write there and logs the Windows error. Upgrade or same-version repair uses the existing
installation path; uninstall first to relocate or downgrade. A stable AppId
provides a single Installed Apps entry. Start Menu is included; desktop shortcut
and user PATH are opt-in. The Finish page can launch the GUI. English and Russian
are available. A new terminal is needed to pick up PATH changes. PATH points to
the active installed `bin`, not to an extracted ZIP.

Close the app and its CLI tasks before updating. Setup uses Restart Manager
without forced termination to offer to close running installed components. Do not
choose to skip a file after a disk or permission error: setup checks completeness
after extraction and before saving uninstall data or activating a payload, even
in unattended mode with cancellation disabled. New files go to a private, unique slot in the same
installation directory. Until extraction finishes, the last working payload is
unchanged; cancellation and ordinary extraction failures roll back the new slot.
Previously committed slots remain until uninstall so a locked previous binary or
a failed shortcut update cannot mix old and new DLLs. Each upgrade needs disk
space for the new slot. Before changing an existing installation, Setup checks
its local slot, publisher, uninstaller path and Inno log identity, and snapshots
its uninstall registration and files in the current Setup's temporary directory.
After a handled failure, it attempts to restore the previous uninstall files and
registration. Integrations are updated only after the new uninstall log was saved.
A sharing violation at the start of log persistence leaves the old log unchanged;
Setup restores the previous Installed Apps entry if Inno removed it.

This is not crash-safe or a repair mode for arbitrary folders. Forced termination,
power loss, an unwritable registry or disk, and concurrent filesystem changes can
prevent recovery. If Setup reports recovery failure, keep the old files and setup
log. If the previous registration is still valid, retry in that registered directory;
otherwise get help before editing registry entries or uninstall files. If no entry exists and setup refuses an interrupted first
installation directory, use a different empty directory and inspect the old one
before manually removing any files. Never recursively delete a custom directory
as recovery. Shortcut/PATH errors are logged and surfaced interactively; the active
`bin` path can be located via the Installed Apps icon path or setup log.

Uninstall via Windows Installed Apps, or call the registered uninstaller. Inno
removes the file paths it installed; there is no recursive removal of the install
root. Do not place user data at paths belonging to application files. Unrelated
files, models, settings, history and default transcripts are not removed. Portable
and installed trees are separate; they may use the same per-user application data.

```powershell
$Setup = (Resolve-Path .\Transcribe-<version>-windows-x64-setup.exe).Path
Start-Process -FilePath $Setup -Wait -PassThru -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LANG=en /DIR="C:\Apps\Transcribe" /TASKS="userpath,desktopicon" /LOG="C:\Temp\transcribe-setup.log"'
# Obtain the actual executable path from Installed Apps / its HKCU UninstallString:
Start-Process -FilePath '<registered uninstaller path>' -Wait -PassThru -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG="C:\Temp\transcribe-uninstall.log"'
```

For automation, check the process exit code and resulting Installed Apps entry;
exit 0 indicates Inno completed, 4 indicates a fatal installation error (including
an incomplete payload), 5 indicates cancellation/rollback during install,
and 7 means prepare-to-install refused (for example a downgrade or nonempty
folder). See [Inno exit codes](https://jrsoftware.org/ishelp/topic_setupexitcodes.htm).

## Optional Authenticode signing

Only use a legitimate publisher certificate available to the signing account.
Build with the Windows SDK `signtool` on PATH. Pass Inno a named SignTool command
containing its `$f` placeholder; this signs the setup and embedded uninstaller
before their hashes and validation are recorded. For example, with the approved
certificate already in the current user's store (substitute its thumbprint):

```powershell
$SignCommand = 'signtool.exe sign /sha1 CERTIFICATE_THUMBPRINT /fd SHA256 /tr https://timestamp.digicert.com /td SHA256 $f'
./scripts/package-windows.ps1 -QtRoot C:/Qt/6.8.3/msvc2022_64 -Release -RealSmoke -TestInstaller -SignToolCommand $SignCommand
Get-AuthenticodeSignature -LiteralPath 'path\to\tested-setup.exe'
# On the isolated test OS, also verify the registered installed uninstaller.
```

Confirm the publisher, trusted chain and timestamp on both. Do not re-sign or
replace bytes after acceptance. No signing material is in Git or CI, and an
unsigned setup can trigger Windows SmartScreen warnings. This option does not
sign the app EXEs or third-party DLLs.

## Runtime and native integration

`bin/transcribe-gui.exe` and `bin/transcribe.exe` sit beside Qt dependencies;
`bin/tools` has whisper-cli/CPU DLLs, FFmpeg, ffprobe, standalone yt-dlp and the
bundle marker. Models remain external user data. The supplied icon is embedded
in CLI and GUI PE resources; [icon sources](../../packaging/ICONS.md) describe it.
Manifest flags enable PerMonitorV2/long paths/asInvoker; Transcribe still reserves
external-tool path space (240 UTF-16 input, 169 output-parent units).

Whisper uses `GGML_NATIVE=OFF` and runtime CPU dispatch, without CUDA/Vulkan.
The [pinned Unicode/loader patch](../../scripts/patch-whisper-windows.py) checks
original file hashes before editing engine sources: wide argv/audio APIs,
UTF-8 filesystem exports and non-BMP model/VAD paths. It does not patch an
already installed Linux engine.

Backend variants load only beside whisper-cli; `GGML_BACKEND_PATH` is ignored.
Dependency lookup is restricted to the DLL's directory and System32. Bundled
tools receive cleaned GGML/PATH environment; a missing marked bundle fails closed.
MSVC `/DEPENDENTLOADFLAG:0xA00` restricts import-time DLL lookup before `wmain`.
Native smoke checks the PE flag and a benign foreign-DLL positive/negative
marker fixture. Do not weaken these checks to simplify packaging.

## Validation boundaries

The ZIP and native installed smoke verify manifest/file hashes, CRT placement, PE flags,
Unicode unpack and startup with minimal PATH and cleared SDK overrides.
`-RealSmoke` adds QML/Backend → extracted CLI → bundled Whisper with pinned public
Russian speech/small model and bounded exports. That harness itself uses the Qt
SDK; the independent deployed startup and clean desktop check are distinct.
The installer lifecycle check also verifies both output trees match, tasks, Unicode paths, cancellation, failure, upgrade, downgrade and uninstall. Tests preserve diagnostics on failure; private recordings/models are not public
artifacts. Read [candidate validation](../testing/candidate-validation.md),
[notices](../../packaging/windows/THIRD-PARTY.md) and
[release procedure](releasing.md) before distribution.
