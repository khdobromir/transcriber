[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$QtRoot,
    [string]$WorkDirectory = "$env:TEMP\transcribe-package",
    [string]$Destination = "$PSScriptRoot\..\dist",
    [switch]$SkipTests,
    [switch]$RealSmoke,
    [switch]$TestInstaller,
    [string]$SignToolCommand,
    [switch]$Release
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$Project = (Resolve-Path "$PSScriptRoot\..").Path
$QtRoot = (Resolve-Path $QtRoot).Path
$Inno = Get-Content "$Project\packaging\windows\inno-setup.json" -Raw | ConvertFrom-Json
$Lock = Get-Content "$Project\packaging\windows\dependencies.json" -Raw | ConvertFrom-Json
# The same exact upstream source tarball is retained on both platforms.
$WhisperSource = (Get-Content "$Project\packaging\linux\dependencies.json" -Raw | ConvertFrom-Json).downloads.whisper
if ($WhisperSource.revision -ne $Lock.whisper.revision) { throw 'Whisper binary and retained source pins differ.' }
$SourceLock = Get-Content "$Project\packaging\source-inputs.json" -Raw -Encoding utf8 | ConvertFrom-Json
$SourceRecordsJson = & python "$Project\scripts\package_inputs.py" select-sources "$Project\packaging\source-inputs.json" "$Project\packaging\windows\dependencies.json"
if ($LASTEXITCODE -ne 0) { throw 'Source input mappings do not match pinned binaries/SDK.' }
$WindowsSdk = $SourceLock.windows_sdk_dependencies
$Sources = @(($SourceRecordsJson | ConvertFrom-Json).downloads) + @($WindowsSdk.downloads) + @($WindowsSdk.upstream_qt_binary)
if (-not [Environment]::Is64BitProcess) { throw 'Run 64-bit PowerShell on Windows x64.' }
if (-not (Test-Path "$QtRoot\bin\windeployqt.exe")) { throw 'QtRoot must be the MSVC x64 Qt SDK directory.' }
$QtVersion = (& "$QtRoot\bin\qmake.exe" -query QT_VERSION).Trim()
if ($QtVersion -ne $Lock.qt) { throw "The package requires Qt $($Lock.qt), found $QtVersion." }
$env:PATH = "$QtRoot\bin;$env:PATH"
New-Item -ItemType Directory -Force -Path $WorkDirectory, $Destination | Out-Null
$WorkDirectory = (Resolve-Path $WorkDirectory).Path
$Destination = (Resolve-Path $Destination).Path
$Stage = Join-Path $WorkDirectory ("run-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Stage | Out-Null
$Build = Join-Path $Stage 'build'
$Whisper = Join-Path $Stage 'whisper-source'
$WhisperBuild = Join-Path $Stage 'whisper-build'
$Bundle = Join-Path $Stage 'Transcribe'
$RetainedCache = Join-Path $Stage 'retained-inputs'
function Invoke-Checked([string]$Executable, [string[]]$Arguments) {
    & $Executable @Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "$Executable failed with exit code $LASTEXITCODE" }
}
function Get-Verified($Dependency) {
    $Target = Join-Path $Stage $Dependency.filename
    $Retained = Join-Path $RetainedCache $Dependency.filename
    if (Test-Path -LiteralPath $Retained) {
        if ((Get-FileHash -LiteralPath $Retained -Algorithm SHA256).Hash.ToLowerInvariant() -ne $Dependency.sha256) {
            throw "Retained input checksum mismatch: $($Dependency.filename)"
        }
        Copy-Item -LiteralPath $Retained -Destination $Target
        return $Target
    }
    if ($Dependency.PSObject.Properties.Name -contains 'cargo_input') {
        Invoke-Checked python @("$Project\scripts\package_cargo_sources.py", $Dependency.url,
            $Dependency.upstream_sha256, $Target, $Dependency.sha256)
        return $Target
    }
    if (($Dependency.PSObject.Properties.Name -contains 'svn_snapshot') -and $Dependency.svn_snapshot -eq $true) {
        Invoke-Checked python @("$Project\scripts\package_svn_sources.py", $Dependency.url, $Dependency.revision,
            $Dependency.svn_repository_uuid, $Dependency.svn_archive_prefix, $Target, $Dependency.sha256)
        return $Target
    }
    if (($Dependency.PSObject.Properties.Name -contains 'git_snapshot') -and $Dependency.git_snapshot -eq $true) {
        $GitArguments = @("$Project\scripts\package_git_sources.py", $Dependency.url, $Dependency.revision,
            $Dependency.git_archive_prefix, $Target, $Dependency.sha256)
        if ($Dependency.PSObject.Properties.Name -contains 'git_archive_paths') {
            foreach ($SourcePath in $Dependency.git_archive_paths) { $GitArguments += @('--path', [string]$SourcePath) }
        }
        Invoke-Checked python $GitArguments
        return $Target
    }
    Invoke-WebRequest -Uri $Dependency.url -UserAgent 'Transcribe-package/1' -OutFile ($Target + '.part')
    if (($Dependency.PSObject.Properties.Name -contains 'canonical_tar') -and $Dependency.canonical_tar -eq $true) {
        $CanonicalArguments = @("$Project\scripts\package_canonical_sources.py", ($Target + '.part'), $Target, $Dependency.sha256)
        if ($Dependency.PSObject.Properties.Name -contains 'canonical_tar_paths') {
            foreach ($SourcePath in $Dependency.canonical_tar_paths) { $CanonicalArguments += @('--path', [string]$SourcePath) }
        }
        if ($Dependency.PSObject.Properties.Name -contains 'upstream_sha256') {
            $CanonicalArguments += @('--upstream-sha256', [string]$Dependency.upstream_sha256)
        }
        Invoke-Checked python $CanonicalArguments
        Remove-Item -LiteralPath ($Target + '.part')
        return $Target
    }
    $Hash = (Get-FileHash ($Target + '.part') -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($Hash -ne $Dependency.sha256) { throw "SHA-256 mismatch: $($Dependency.name)" }
    Move-Item ($Target + '.part') $Target
    return $Target
}
function Get-SourceIdentity([string]$Expected = '') {
    $Arguments = @("$Project\scripts\package_source.py", $Project)
    if ($Expected) { $Arguments += @('--expect', $Expected) }
    if ($Release) { $Arguments += '--release' }
    if ($SkipTests) { $Arguments += '--skip-tests' }
    $Result = & python @Arguments
    if ($LASTEXITCODE -ne 0) { throw 'Source identity/release guard failed.' }
    return ($Result | ConvertFrom-Json)
}
$Identity = Get-SourceIdentity
$Version = $Identity.application_version
$SourceOffer = "https://github.com/khdobromir/transcriber-build-inputs/releases/tag/v$Version"
$CompilerInstaller = Get-Verified $Inno.compiler
$null = Get-Verified $Inno.source
$null = Get-Verified $WhisperSource
$InnoDirectory = Join-Path $Stage 'inno-compiler'
# Upstream portable mode writes no normal install, associations or shortcuts.
$InnoProcess = Start-Process -FilePath $CompilerInstaller -ArgumentList @(
    '/PORTABLE=1', '/CURRENTUSER', '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART',
    ('/DIR="' + $InnoDirectory + '"')) -Wait -PassThru
$ISCC = Join-Path $InnoDirectory 'ISCC.exe'
if ($InnoProcess.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $ISCC -PathType Leaf)) {
    throw "Cannot prepare the pinned Inno Setup compiler (exit $($InnoProcess.ExitCode))."
}
$IdentityFile = Join-Path $Stage 'source-identity.json'
$Identity | ConvertTo-Json | Set-Content $IdentityFile -Encoding utf8
$SdkSettings = Join-Path $Stage 'qt-sdk-build-settings.tar'
Invoke-Checked python @("$Project\scripts\package_sdk_settings.py", $QtRoot, $QtVersion, $SdkSettings)
Invoke-Checked cmake @('-S', $Project, '-B', $Build, '-G', 'Visual Studio 17 2022', '-A', 'x64',
    "-DCMAKE_PREFIX_PATH=$QtRoot", '-DTRANSCRIBE_BUILD_GUI=ON', '-DBUILD_TESTING=ON', '-DTRANSCRIBE_WARNINGS_AS_ERRORS=ON')
Invoke-Checked cmake @('--build', $Build, '--config', 'Release', '--parallel', '4')
# The GUI test executables share gui/Release. Their import policy, like the
# shipped GUI's, excludes PATH, so deploy Qt (including QtTest) beside them
# before CTest. This test-only deployment never enters the installed bundle.
Invoke-Checked "$QtRoot\bin\windeployqt.exe" @('--release', '--qmldir', "$Project\gui", "$Build\gui\Release\test_qml.exe")
if (-not $SkipTests) { Invoke-Checked ctest @('--test-dir', $Build, '-C', 'Release', '--output-on-failure') }
Invoke-Checked cmake @('--install', $Build, '--config', 'Release', '--prefix', $Bundle)
# Keep the app/CLI beside each other; qt.conf and deployed QML/plugins stay in bin.
$Bin = Join-Path $Bundle 'bin'
$Tools = Join-Path $Bin 'tools'
$Licenses = Join-Path $Bundle 'licenses'
New-Item -ItemType Directory -Force -Path $Tools, $Licenses | Out-Null
'1' | Set-Content "$Tools\.transcribe-bundle" -Encoding ascii
Invoke-Checked git @('init', $Whisper)
# The source SHA-256 pins are Git blob bytes (LF), independent of the host's
# global Git settings. Configure this checkout before materializing the pin.
Invoke-Checked git @('-C', $Whisper, 'config', 'core.autocrlf', 'false')
Invoke-Checked git @('-C', $Whisper, 'config', 'core.eol', 'lf')
Invoke-Checked git @('-C', $Whisper, 'remote', 'add', 'origin', $Lock.whisper.repository)
Invoke-Checked git @('-C', $Whisper, 'fetch', '--depth', '1', 'origin', $Lock.whisper.revision)
Invoke-Checked git @('-C', $Whisper, 'checkout', '--detach', $Lock.whisper.revision)
Invoke-Checked python @("$Project\scripts\patch-whisper-windows.py", $Whisper)
Invoke-Checked cmake @('-S', $Whisper, '-B', $WhisperBuild, '-G', 'Visual Studio 17 2022', '-A', 'x64',
    '-DCMAKE_CXX_STANDARD=17', '-DCMAKE_CXX_STANDARD_REQUIRED=ON',
    '-DWHISPER_BUILD_TESTS=OFF', '-DWHISPER_BUILD_EXAMPLES=ON', '-DWHISPER_SDL2=OFF',
    '-DGGML_NATIVE=OFF', '-DGGML_BACKEND_DL=ON', '-DGGML_CPU_ALL_VARIANTS=ON', '-DBUILD_SHARED_LIBS=ON',
    '-DGGML_OPENMP=OFF', '-DGGML_CUDA=OFF', '-DGGML_VULKAN=OFF', '-DGGML_OPENCL=OFF')
Invoke-Checked cmake @('--build', $WhisperBuild, '--config', 'Release', '--parallel', '4')
Copy-Item "$WhisperBuild\bin\Release\whisper-cli.exe" $Tools
Get-ChildItem "$WhisperBuild\bin\Release" -Filter '*.dll' | Copy-Item -Destination $Tools
Copy-Item "$Whisper\LICENSE" "$Licenses\whisper-MIT.txt"
Invoke-Checked python @("$Project\scripts\package_retained_inputs.py", 'windows', $RetainedCache)
Copy-Item "$Project\packaging\windows\licenses\*" $Licenses
Copy-Item "$Project\third_party\nlohmann\LICENSE.MIT" "$Licenses\nlohmann-json-MIT.txt"
Copy-Item "$Project\third_party\material-color-utilities\LICENSE" "$Licenses\Material-Color-Utilities-Apache-2.0.txt"
Copy-Item "$Project\LICENSE" "$Licenses\Transcribe-MIT.txt"
foreach ($Dependency in $Lock.downloads) {
    $Archive = Get-Verified $Dependency
    if ($Dependency.name -eq 'yt-dlp') {
        Copy-Item $Archive "$Tools\yt-dlp.exe"
        Invoke-Checked python @("$Project\scripts\package_standalone_notices.py", $Archive, $Dependency.sha256,
            "$Licenses\yt-dlp-embedded-notices")
    }
    elseif ($Dependency.name -eq 'ffmpeg') {
        $Extract = Join-Path $Stage 'ffmpeg'
        Expand-Archive -LiteralPath $Archive -DestinationPath $Extract
        $FFmpeg = @(Get-ChildItem $Extract -Recurse -Filter ffmpeg.exe)
        if ($FFmpeg.Count -ne 1) { throw 'Expected exactly one FFmpeg executable.' }
        Copy-Item "$($FFmpeg[0].Directory.FullName)\*" $Tools
        Get-ChildItem $Extract -Recurse -File | Where-Object { $_.Name -match '^(LICENSE|COPYING|README)' } |
            ForEach-Object { Copy-Item $_.FullName (Join-Path $Licenses ('FFmpeg-' + $_.Name)) }
    } else { throw "Unknown dependency $($Dependency.name)" }
}
foreach ($Source in $Sources) { $null = Get-Verified $Source }
Invoke-Checked python @("$Project\scripts\package_notices.py", "$Project\packaging\source-inputs.json", $Stage,
    "$Licenses\Qt-source-notices", '--windows-bin', $Bin)
Invoke-Checked python @("$Project\scripts\package_ffmpeg_sources.py", "$Project\packaging\source-inputs.json",
    "$Project\packaging\windows\dependencies.json", $Stage, $Licenses, "$Tools\ffmpeg.exe")
if (-not $SkipTests) { Invoke-Checked "$Build\Release\test_split.exe" @("$Tools\ffmpeg.exe") }
# A ZIP must run on a machine without Visual Studio or an installed VC runtime.
# Deploy app-local CRT DLLs to both executable directories; child tools cannot
# rely on DLLs located in their parent application's bin directory.
$VsWhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$VisualStudio = (& $VsWhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath).Trim()
if ($LASTEXITCODE -ne 0 -or -not $VisualStudio) { throw 'Cannot locate the Visual Studio redistributable runtime.' }
$CRT = @(Get-ChildItem "$VisualStudio\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT" -Directory |
    Sort-Object FullName -Descending | Select-Object -First 1)
if ($CRT.Count -ne 1) { throw 'Cannot locate the x64 VC CRT DLLs for app-local deployment.' }
$CRTFiles = @(Get-ChildItem -LiteralPath ($CRT[0].FullName) -Filter '*.dll')
$CRTFiles | Copy-Item -Destination $Bin -Force
$CRTFiles | Copy-Item -Destination $Tools -Force
# Qt may otherwise take the D3D compiler from PATH or its SDK. Only distribute
# the unmodified copy explicitly supplied for redistribution with the Windows SDK.
$KitsRoot = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots' -Name KitsRoot10).KitsRoot10
$D3D = Get-Item -LiteralPath (Join-Path $KitsRoot 'Redist\D3D\x64\d3dcompiler_47.dll')
Copy-Item -LiteralPath $D3D.FullName -Destination "$Bin\D3Dcompiler_47.dll" -Force
$GraphicsExtras = @(Get-ChildItem $Bin -File | Where-Object {
    $_.Name -match '^(d3dcompiler_[0-9]+|dxcompiler|dxil)\.dll$' -and $_.Name -ne 'D3Dcompiler_47.dll'
})
if ($GraphicsExtras.Count) { throw 'Unexpected Direct3D deployment; review provenance and redistribution before packaging.' }
# Do not ship an unnecessary, additional redistributable installer even when
# windeployqt finds one (for example in a Visual Studio developer shell).
$RedistributableSetup = @(Get-ChildItem $Bin -File | Where-Object { $_.Name -match '^vc_?redist[._-].*\.exe$' })
if ($RedistributableSetup.Count) { $RedistributableSetup | Remove-Item }
@'
Unmodified app-local MSVC CRT DLLs are Microsoft redistributable code.
Source: Visual Studio 2022 VC/Redist/MSVC/<version>/x64/Microsoft.VC*.CRT.
Distributable list: https://learn.microsoft.com/en-us/visualstudio/releases/2022/redistribution
Microsoft software license terms: https://visualstudio.microsoft.com/license-terms/
D3Dcompiler_47.dll is the x64 Windows SDK Redist/D3D copy, not a system DLL copy.
Windows SDK terms: https://developer.microsoft.com/windows/downloads/windows-sdk/
No Visual Studio installation is required to run this package.
'@ | Set-Content "$Licenses\Microsoft-redistributables.txt" -Encoding utf8
Copy-Item "$Project\packaging\windows\README.txt" "$Bundle\README.txt"
@"
Corresponding sources and build materials for Transcribe $Version
Application commit: $($Identity.source)
$SourceOffer

This version-specific offer is intended for published release binaries.
Unpublished development packages may not have a public source release.
See THIRD-PARTY.md and licenses/ for applicable terms and replacement rights.
"@ | Set-Content "$Bundle\SOURCE-MATERIALS.txt" -Encoding utf8
Copy-Item "$Project\packaging\windows\dependencies.json" "$Bundle\dependencies.json"
Copy-Item "$Project\packaging\windows\THIRD-PARTY.md" "$Bundle\THIRD-PARTY.md"
Copy-Item "$Project\scripts\patch-whisper-windows.py" "$Bundle\whisper-unicode-patch.py"
Copy-Item "$Project\packaging\windows\whisper-unicode.hpp" "$Bundle\whisper-unicode.hpp"
Invoke-Checked "$Bin\transcribe.exe" @('--version')
Invoke-Checked "$Tools\ffmpeg.exe" @('-version')
Invoke-Checked "$Tools\yt-dlp.exe" @('--version')
Invoke-Checked "$Tools\whisper-cli.exe" @('--help')
$null = Get-SourceIdentity $IdentityFile
$CompilerMetadata = @(Get-ChildItem "$Build\CMakeFiles" -Recurse -Filter CMakeCXXCompiler.cmake)
if ($CompilerMetadata.Count -ne 1) { throw 'Cannot identify the configured C++ compiler.' }
$CompilerVersion = [regex]::Match((Get-Content $CompilerMetadata[0].FullName -Raw), 'set\(CMAKE_CXX_COMPILER_VERSION "([^"]+)"\)').Groups[1].Value
if (-not $CompilerVersion) { throw 'Missing configured C++ compiler version.' }
$Manifest = [ordered]@{
    version = 1; platform = 'Windows 11 x64'; qt = $QtVersion
    application_version = $Identity.application_version
    source = $Identity.source; dirty = $Identity.dirty
    source_fingerprint = $Identity.source_fingerprint; release = [bool]$Release
    toolchain = [ordered]@{ compiler = "MSVC $CompilerVersion"; cmake = (& cmake --version | Select-Object -First 1); python = (& python --version) }
    whisper = $Lock.whisper.revision; tested = (-not $SkipTests)
    source_offer = $SourceOffer; installer_compiler = $Inno
    d3d_compiler = [ordered]@{ filename = 'D3Dcompiler_47.dll'; sdk_path = 'Redist/D3D/x64'; version = $D3D.VersionInfo.FileVersion }
    msvc_crt = @($CRTFiles | ForEach-Object {
        [ordered]@{ filename = $_.Name; version = $_.VersionInfo.FileVersion }
    })
    downloads = $Lock.downloads; source_inputs = $SourceLock
    qt_sdk_settings_sha256 = (Get-FileHash -LiteralPath $SdkSettings -Algorithm SHA256).Hash.ToLowerInvariant()
    files = @()
}
$Manifest.files = @(Get-ChildItem $Bundle -Recurse -File | ForEach-Object {
    [ordered]@{ path = $_.FullName.Substring($Bundle.Length + 1).Replace('\', '/'); sha256 = (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
})
$Manifest | ConvertTo-Json -Depth 8 | Set-Content "$Bundle\package-manifest.json" -Encoding utf8
$Mode = if ($Release) { 'release' } else { 'diagnostic' }
$Stem = 'Transcribe-' + $Version + '-windows-x64-' + $Mode + '-' + $Identity.source.Substring(0, 12) + '-' + (Split-Path $Stage -Leaf)
$Zip = Join-Path $Stage ($Stem + '.zip')
$Setup = Join-Path $Stage ($Stem + '-setup.exe')
$PayloadList = Join-Path $Stage 'payload-files.txt'
@($Manifest.files | ForEach-Object { $_.path.Replace('/', '\') }) + 'package-manifest.json' |
    Set-Content -LiteralPath $PayloadList -Encoding utf8BOM
$SetupScript = "$Project\packaging\windows\transcribe.iss"
$InnoArguments = @('/Qp', "/O$Stage", "/DOutputName=$Stem-setup", "/DPayload=$Bundle", "/DPayloadList=$PayloadList", "/DAppVersion=$Version",
    ('/DNumericVersion=' + ($Version -split '-')[0]))
if ($SignToolCommand) {
    $SigningCache = Join-Path $Stage 'signed-uninstaller'
    New-Item -ItemType Directory -Path $SigningCache | Out-Null
    $InnoArguments += @('/DSignWith=release', "/DSignedUninstallerCache=$SigningCache", "/Srelease=$SignToolCommand")
}
Invoke-Checked $ISCC ($InnoArguments + @($SetupScript))
Compress-Archive -Path $Bundle -DestinationPath $Zip -CompressionLevel Optimal
# Validate and run the actual final archive from a fresh Unicode directory.
$SmokeArguments = @("$Project\tests\smoke_windows_package.py", $Zip, $Manifest.source,
    '--backend-probe', "$Build\Release\test_backend_probe.dll",
    '--backend-dependency', "$Build\Release\test_backend_dependency.dll")
if ($RealSmoke) {
    $SmokeArguments += @('--real-gui', "$Build\gui\Release\test_gui_real.exe", '--workspace', "$Stage\real-smoke")
}
Invoke-Checked python $SmokeArguments
$SetupHash = (Get-FileHash -LiteralPath $Setup -Algorithm SHA256).Hash.ToLowerInvariant()
$SetupValidation = [ordered]@{
    schema = 1; source = $Identity.source; dirty = $Identity.dirty; application_version = $Version
    setup_sha256 = $SetupHash; installer_lifecycle = $false; authenticode_requested = [bool]$SignToolCommand
    manual_clean_windows_11 = 'unverified'
}
if ($TestInstaller) {
    Invoke-Checked python @("$Project\tests\smoke_windows_installer.py", $Setup, $Zip, $ISCC,
        "$Stage\installer-test", "$Build\Release\test_backend_probe.dll", "$Build\Release\test_backend_dependency.dll", $Identity.source, '--disposable-profile')
    $SetupValidation.installer_lifecycle = $true
}
$SetupValidation | ConvertTo-Json -Depth 8 | Set-Content ($Setup + '.validation.json') -Encoding utf8
$Inputs = [ordered]@{ downloads = @($Lock.downloads) + @($Inno.compiler, $Inno.source) + $Sources + @($WhisperSource) }
$InputsFile = Join-Path $Stage 'build-input-records.json'
$Inputs | ConvertTo-Json -Depth 8 | Set-Content $InputsFile -Encoding utf8
$InputsArchive = $Zip + '.build-inputs.tar.gz'
Invoke-Checked python @("$Project\scripts\package_inputs.py", 'archive', $InputsFile, $Stage, $InputsArchive,
    '--material', "$Project\packaging\windows\dependencies.json", '--material', "$Project\scripts\patch-whisper-windows.py",
    '--material', "$Project\packaging\windows\whisper-unicode.hpp", '--material', "$Bundle\package-manifest.json",
    '--material', "$Project\packaging\source-inputs.json", '--material', "$Project\scripts\package_git_sources.py",
    '--material', "$Project\scripts\package_canonical_sources.py", '--material', "$Project\scripts\package_source.py", '--material', "$Project\scripts\package_svn_sources.py",
    '--material', "$Project\scripts\package_cargo_sources.py", '--material', "$Project\docs\build\dependency-source-materials.md",
    '--material', "$Project\packaging\windows\transcribe.iss", '--material', "$Project\packaging\windows\inno-setup.json",
    '--material', $SdkSettings, '--material', "$Project\scripts\package_sdk_settings.py")
$null = Get-SourceIdentity $IdentityFile
$ZipHash = (Get-FileHash $Zip -Algorithm SHA256).Hash.ToLowerInvariant()
$InputsHash = (Get-FileHash $InputsArchive -Algorithm SHA256).Hash.ToLowerInvariant()
$Validation = Get-Content ($Zip + '.validation.json') -Raw | ConvertFrom-Json
if ($Validation.zip_sha256 -ne $ZipHash) { throw 'ZIP changed after final smoke.' }
$Validation | Add-Member -NotePropertyName build_inputs_sha256 -NotePropertyValue $InputsHash
$Validation | Add-Member -NotePropertyName setup_sha256 -NotePropertyValue $SetupHash
$Validation | ConvertTo-Json -Depth 8 | Set-Content ($Zip + '.validation.json') -Encoding utf8
$ZipManifest = $Zip + '.manifest.json'
Copy-Item -LiteralPath "$Bundle\package-manifest.json" -Destination $ZipManifest
$Artifacts = @($Zip, $Setup, $InputsArchive, $ZipManifest, ($Zip + '.validation.json'), ($Setup + '.validation.json'))
foreach ($Artifact in $Artifacts) {
    if (Test-Path -LiteralPath (Join-Path $Destination (Split-Path $Artifact -Leaf))) {
        throw 'Refusing to replace an existing candidate.'
    }
}
foreach ($Artifact in $Artifacts) { Move-Item -LiteralPath $Artifact -Destination $Destination }
foreach ($Check in @(@{ File = $Zip; Hash = $ZipHash }, @{ File = $Setup; Hash = $SetupHash },
    @{ File = $InputsArchive; Hash = $InputsHash })) {
    $Published = Join-Path $Destination (Split-Path $Check.File -Leaf)
    if ((Get-FileHash -LiteralPath $Published -Algorithm SHA256).Hash.ToLowerInvariant() -ne $Check.Hash) {
        throw "Artifact changed during staging: $Published"
    }
}
Write-Host "Packages: $Destination\$Stem.zip and $Destination\$Stem-setup.exe"
Write-Host "Build evidence and staged files: $Stage"
