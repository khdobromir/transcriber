; Production defines come only from the verified Windows packaging stage.
#define AppId "31cf078e-25eb-490a-b21b-6e06896b905b"
#define ProjectURL "https://github.com/khdobromir/transcriber"

[Setup]
AppId={#AppId}
AppName=Transcribe
AppVersion={#AppVersion}
AppPublisher=khdobromir
AppPublisherURL={#ProjectURL}
AppSupportURL={#ProjectURL}/issues
VersionInfoVersion={#NumericVersion}
VersionInfoProductVersion={#NumericVersion}
VersionInfoTextVersion={#AppVersion}
VersionInfoProductTextVersion={#AppVersion}
VersionInfoDescription=Transcribe Setup
VersionInfoProductName=Transcribe
SetupIconFile=transcribe.ico
UninstallDisplayIcon={code:PayloadDir}\bin\transcribe-gui.exe
DefaultDirName={localappdata}\Programs\Transcribe
DisableDirPage=no
DisableProgramGroupPage=yes
DefaultGroupName=Transcribe
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
; Windows Server 2022 is used by native CI. Enforce Windows 11 for workstations.
MinVersion=10.0.20348
SetupMutex={#AppId}.Setup
UninstallLogMode=append
CreateUninstallRegKey=CheckCompletePayload
CloseApplications=yes
RestartApplications=no
RedirectionGuard=yes
ChangesEnvironment=yes
AllowCancelDuringInstall=yes
SetupLogging=yes
Compression=lzma2
SolidCompression=yes
OutputBaseFilename={#OutputName}
#ifdef SignWith
SignTool={#SignWith}
SignedUninstaller=yes
SignedUninstallerDir={#SignedUninstallerCache}
#endif

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:DesktopTask}"; Flags: unchecked
Name: "userpath"; Description: "{cm:PathTask}"; Flags: unchecked

[CustomMessages]
en.DesktopTask=Create a desktop shortcut
ru.DesktopTask=Создать ярлык на рабочем столе
en.PathTask=Add the command-line tools to my PATH
ru.PathTask=Добавить команду transcribe в мой PATH
en.RunTranscribe=Launch Transcribe
ru.RunTranscribe=Запустить Transcribe
en.UnsupportedWindows=Transcribe requires Windows 11 x64.
ru.UnsupportedWindows=Для Transcribe требуется Windows 11 x64.
en.EmptyFolder=Choose an empty local folder. Setup will not overwrite a portable copy or an unrelated directory.
ru.EmptyFolder=Выберите пустую локальную папку. Установщик не будет перезаписывать переносную копию или постороннюю папку.
en.DirectoryInspection=Setup could not inspect the installation folder or its parent. Check access permissions and the setup log, or choose another local folder.
ru.DirectoryInspection=Не удалось проверить папку установки или её родительскую папку. Проверьте права доступа и журнал установки либо выберите другую локальную папку.
en.ExistingFolder=This version must be installed in the existing Transcribe installation folder: %1
ru.ExistingFolder=Эту версию нужно установить в существующую папку Transcribe: %1
en.RegistrationInvalid=Setup could not verify or back up the previous Transcribe installation. No files have been updated. See the setup log.
ru.RegistrationInvalid=Не удалось проверить или сохранить данные предыдущей установки Transcribe. Файлы не изменены. Подробности в журнале.
en.RecoveryFailed=Setup could not fully restore the previous uninstall information. Keep the application files and see the setup log.
ru.RecoveryFailed=Не удалось полностью восстановить данные удаления предыдущей установки. Сохраните файлы программы и проверьте журнал установки.
en.OlderVersion=An older version cannot replace Transcribe %1. Uninstall Transcribe first; your data will be kept.
ru.OlderVersion=Нельзя заменить Transcribe %1 более ранней версией. Сначала удалите программу; ваши данные сохранятся.
en.IntegrationWarning=Transcribe is installed, but Setup could not update a shortcut or your PATH. See the setup log. You can start the app from %1.
en.IncompletePayload=Setup could not write every application file. Transcribe has not been updated.
ru.IncompletePayload=Не удалось записать все файлы программы. Transcribe не был обновлён.
ru.IntegrationWarning=Transcribe установлен, но не удалось обновить ярлык или PATH. Подробности в журнале. Программу можно запустить из %1.

[Files]
; Included in the installer for the pre-commit completeness check, not installed.
Source: "{#PayloadList}"; DestName: "payload-files.txt"; Flags: dontcopy
; Every run writes to a new slot; a failed extract cannot mix old/new DLLs.
Source: "{#Payload}\*"; DestDir: "{code:PayloadDir}"; Excludes: ".transcribe-bundle"; Flags: ignoreversion recursesubdirs
; Inno's wildcard scan skips files with the Hidden attribute. This required
; marker must be present even on hosts that treat dot names as hidden.
#ifdef LifecycleFixture
Source: "{#Payload}\bin\tools\.transcribe-bundle"; DestDir: "{code:PayloadDir}\bin\tools"; Flags: ignoreversion; Check: FixtureIncludesMarker
#else
Source: "{#Payload}\bin\tools\.transcribe-bundle"; DestDir: "{code:PayloadDir}\bin\tools"; Flags: ignoreversion
#endif
#ifdef LifecycleFixture
Source: "{#Payload}\package-manifest.json"; DestDir: "{code:PayloadDir}"; DestName: "fixture.json"; Flags: ignoreversion; AfterInstall: FixtureCancel
Source: "{tmp}\transcribe-intentionally-missing-fixture.bin"; DestDir: "{code:PayloadDir}"; Flags: external; ExternalSize: 1; Check: FixtureFails
#endif

[Run]
Filename: "{code:PayloadDir}\bin\transcribe-gui.exe"; WorkingDir: "{code:PayloadDir}\bin"; Description: "{cm:RunTranscribe}"; Flags: postinstall nowait skipifsilent

[Code]
const
  UninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#AppId}_is1';
  IntegrationKey = 'Software\Transcribe\{#AppId}';
  EnvironmentKey = 'Environment';

  InvalidAttributes = $FFFFFFFF;
  FileNotFound = 2;
  NoMoreFiles = 18;
  Uninstaller = 'unins000'; { A fresh install starts in an empty directory. }

type
  TDirectoryState = (dsUnknown, dsUnsafe, dsAbsent, dsDirectory, dsEmpty, dsNonempty);
  TWin32FindData = record
    Attributes, CreationLow, CreationHigh, AccessLow, AccessHigh,
      WriteLow, WriteHigh, SizeHigh, SizeLow, Reserved0, Reserved1: Cardinal;
    Name: array[0..259] of Char;
    AlternateName: array[0..13] of Char;
  end;

  TRegistryValue = record
    Name, Text: String;
    ValueType, Number: Cardinal;
  end;

var
  Slot, PreviousDir, PreviousVersion, PreviousIcon, PreviousSlot: String;
  PreviousValues: array of TRegistryValue;
  UpgradePrepared, RegistrationStarted, Committed: Boolean;
#ifdef LifecycleFixture
  LockedLog: THandle;
#endif

function MoveFileEx(Existing, NewName: String; Flags: Cardinal): Boolean;
  external 'MoveFileExW@kernel32.dll stdcall';
function GetFileAttributes(FileName: String): Cardinal;
  external 'GetFileAttributesW@kernel32.dll stdcall';
function DriveType(Root: String): Cardinal;
  external 'GetDriveTypeW@kernel32.dll stdcall';
function FirstFile(Pattern: String; var Item: TWin32FindData): THandle;
  external 'FindFirstFileW@kernel32.dll stdcall';
function NextFile(Handle: THandle; var Item: TWin32FindData): Boolean;
  external 'FindNextFileW@kernel32.dll stdcall';
function CloseFind(Handle: THandle): Boolean;
  external 'FindClose@kernel32.dll stdcall';
function RegGetValue(Key: LongWord; Subkey, Value: String; Flags: LongWord;
  var ValueType: LongWord; Data: LongWord; var Size: LongWord): LongInt;
  external 'RegGetValueW@advapi32.dll stdcall';

function CRC32(Initial: Cardinal; Buffer: AnsiString; Count: Cardinal): Cardinal;
  external 'RtlComputeCrc32@ntdll.dll stdcall';
#ifdef LifecycleFixture
function OpenForRead(Name: String; Access, Share, Security, Disposition, Flags, Template: Cardinal): THandle;
  external 'CreateFileW@kernel32.dll stdcall';
function CloseHandle(Handle: THandle): Boolean;
  external 'CloseHandle@kernel32.dll stdcall';
#endif

function PayloadDir(Param: String): String;
begin
  Result := AddBackslash(ExpandConstant('{app}')) + Slot;
end;

function InitializeSetup: Boolean;
var
  OS: TWindowsVersion;
begin
  GetWindowsVersionEx(OS);
  Result := (OS.ProductType <> VER_NT_WORKSTATION) or (OS.Build >= 22000) or (OS.Major > 10);
  if not Result then begin
    SuppressibleMsgBox(CustomMessage('UnsupportedWindows'), mbError, MB_OK, IDOK);
    exit;
  end;
  RegQueryStringValue(HKCU, UninstallKey, 'InstallLocation', PreviousDir);
  RegQueryStringValue(HKCU, UninstallKey, 'DisplayVersion', PreviousVersion);
  RegQueryStringValue(HKCU, UninstallKey, 'DisplayIcon', PreviousIcon);
  PreviousDir := RemoveBackslashUnlessRoot(PreviousDir);
end;

procedure InitializeWizard;
begin
  Slot := 'application-' + ExtractFileName(RemoveBackslashUnlessRoot(ExpandConstant('{tmp}')));
end;

function Prerelease(const Version: String; var Number: Integer): Integer;
var
  Suffix: String;
  P: Integer;
begin
  P := Pos('-', Version);
  Number := 0;
  Result := 4;  { Final sorts after rc, beta and alpha. }
  if P = 0 then exit;
  Suffix := Copy(Version, P + 1, MaxInt);
  P := Pos('.', Suffix);
  Number := StrToIntDef(Copy(Suffix, P + 1, MaxInt), -1);
  Suffix := Copy(Suffix, 1, P - 1);
  if (Number < 1) or (P = 0) then Result := 0
  else if Suffix = 'alpha' then Result := 1
  else if Suffix = 'beta' then Result := 2
  else if Suffix = 'rc' then Result := 3
  else Result := 0;
end;

function NumericPart(const Version: String): String;
var
  P: Integer;
begin
  P := Pos('-', Version);
  if P = 0 then Result := Version else Result := Copy(Version, 1, P - 1);
end;

function OlderThanPrevious: Boolean;
var
  OldNumeric, NewNumeric: Int64;
  OldStage, NewStage, OldNumber, NewNumber, Comparison: Integer;
begin
  Result := True;
  if not StrToVersion(NumericPart(PreviousVersion) + '.0', OldNumeric) or
     not StrToVersion('{#NumericVersion}.0', NewNumeric) then exit;
  Comparison := ComparePackedVersion(NewNumeric, OldNumeric);
  OldStage := Prerelease(PreviousVersion, OldNumber);
  NewStage := Prerelease('{#AppVersion}', NewNumber);
  Result := (OldStage = 0) or (NewStage = 0) or (Comparison < 0) or
    ((Comparison = 0) and ((NewStage < OldStage) or
      ((NewStage = OldStage) and (NewNumber < OldNumber))));
end;

function InspectDirectory(const Dir: String): TDirectoryState;
var
  Attr, Error, Drive: Cardinal;
  Name: String;
begin
  Result := dsUnsafe;
  if (Length(Dir) < 3) or (Copy(Dir, 2, 2) <> ':\') or
     (Pos(';', Dir) <> 0) or (Pos('%', Dir) <> 0) then exit;
  if Length(Dir) > 3 then begin
    Name := ExtractFileName(Dir);
    if Name = '' then exit;
    if (Name[Length(Name)] = '.') or (Name[Length(Name)] = ' ') then exit;
    Result := InspectDirectory(ExtractFileDir(Dir));
    if Result <> dsDirectory then exit;
  end else begin
    Drive := DriveType(Dir);
    if (Drive <> 2) and (Drive <> 3) and (Drive <> 6) then exit;
  end;
  Attr := GetFileAttributes(Dir);
  Error := DllGetLastError;
#ifdef LifecycleFixture
  if (CompareText(Dir, WizardDirValue) = 0) and (ExpandConstant('{param:fixture|}') = 'attributes-denied') then begin
    Attr := InvalidAttributes;
    Error := 5; { ERROR_ACCESS_DENIED }
  end;
#endif
  if Attr = InvalidAttributes then begin
    if (Error = FileNotFound) and (Length(Dir) > 3) then Result := dsAbsent
    else begin
      Log(Format('Cannot inspect folder attributes (%d): %s', [Error, Dir]));
      Result := dsUnknown;
    end;
  end else if (Attr and $410) = $10 then Result := dsDirectory
  else Result := dsUnsafe;
end;

function InspectContents(const Dir: String): TDirectoryState;
var
  Handle: THandle;
  Item: TWin32FindData;
  Error: Integer;
begin
  Result := dsUnknown;
  Handle := FirstFile(AddBackslash(Dir) + '*', Item);
  if Handle = THandle(-1) then begin
    Error := DllGetLastError;
    { FindFirstFile returns FILE_NOT_FOUND if the search has no matches. }
    if (Error = FileNotFound) and (InspectDirectory(Dir) = dsDirectory) then Result := dsEmpty
    else Log(Format('Cannot start folder enumeration (%d): %s', [Error, Dir]));
    exit;
  end;
  try
    repeat
      if not ((Item.Name[0] = '.') and ((Item.Name[1] = #0) or
          ((Item.Name[1] = '.') and (Item.Name[2] = #0)))) then begin
        Result := dsNonempty;
        exit;
      end;
    until not NextFile(Handle, Item);
    Error := DllGetLastError;
#ifdef LifecycleFixture
    if ExpandConstant('{param:fixture|}') = 'enumeration-interrupted' then Error := 5;
#endif
    if Error = NoMoreFiles then Result := dsEmpty
    else Log(Format('Cannot finish folder enumeration (%d): %s', [Error, Dir]));
  finally
    CloseFind(Handle);
  end;
end;

function IsRegularFile(const Path: String): Boolean;
var
  Attr: Cardinal;
begin
  Attr := GetFileAttributes(Path);
  Result := (Attr <> InvalidAttributes) and ((Attr and $410) = 0);
end;

function PreviousPayloadExists: Boolean;
begin
  Result := (InspectDirectory(PreviousSlot + '\bin\tools') = dsDirectory) and
    IsRegularFile(PreviousIcon) and IsRegularFile(PreviousSlot + '\bin\tools\.transcribe-bundle') and
    IsRegularFile(PreviousSlot + '\package-manifest.json');
end;

function OwnsPreviousInstallation: Boolean;
var
  Dir, Command, Location, Name, Publisher: String;
  Header: AnsiString;
  Size: Int64;
  CRC: Cardinal;
begin
  Result := False;
  if (PreviousDir = '') or (PreviousVersion = '') or (InspectDirectory(PreviousDir) <> dsDirectory) then exit;
  if not RegQueryStringValue(HKCU, UninstallKey, 'UninstallString', Command) or
     not RegQueryStringValue(HKCU, UninstallKey, 'Inno Setup: App Path', Location) or
     not RegQueryStringValue(HKCU, UninstallKey, 'Publisher', Publisher) then exit;
  if (CompareText(Location, PreviousDir) <> 0) or (Publisher <> 'khdobromir') then exit;
  Dir := AddBackslash(PreviousDir);
  if CompareText(Command, '"' + Dir + Uninstaller + '.exe"') <> 0 then exit;
  PreviousSlot := ExtractFileDir(ExtractFileDir(PreviousIcon));
  Name := Lowercase(ExtractFileName(PreviousSlot));
  if (CompareText(ExtractFileDir(PreviousSlot), PreviousDir) <> 0) or
     (Pos('application-is-', Name) <> 1) or (ExtractFileExt(Name) <> '.tmp') or
     (CompareText(PreviousIcon, PreviousSlot + '\bin\transcribe-gui.exe') <> 0) or
     not PreviousPayloadExists then exit;
  if not IsRegularFile(Dir + Uninstaller + '.exe') or not IsRegularFile(Dir + Uninstaller + '.dat') or
     not FileSize64(Dir + Uninstaller + '.dat', Size) or (Size < 448) or (Size > 16 * 1024 * 1024) or
     not LoadStringFromFile(Dir + Uninstaller + '.dat', Header) or (Length(Header) < 448) then exit;
  { Inno 6.7.3's packed 64-bit uninstall header: ID[64], AppId[128],
    CRC32 over the first 444 bytes (Setup.UninstallLog.pas). }
  CRC := Ord(Header[445]) or (Ord(Header[446]) shl 8) or
    (Ord(Header[447]) shl 16) or (Cardinal(Ord(Header[448])) shl 24);
  Result := (Copy(Header, 1, 36) = 'Inno Setup Uninstall Log (b) 64-bit'#0) and
    (Copy(Header, 65, 37) = '{#AppId}'#0) and (CRC32(0, Header, 444) = CRC);
end;

function UninstallFile(Index: Integer): String;
begin
  case Index of
    0: Result := Uninstaller + '.exe';
    1: Result := Uninstaller + '.dat';
    2: Result := Uninstaller + '.msg';
  end;
end;

function SavePreviousRegistration: Boolean;
var
  Names, Subkeys: TArrayOfString;
  I: Integer;
  Kind, Size: Cardinal;
  Original, Backup: String;
begin
  Result := False;
  if not RegGetValueNames(HKCU, UninstallKey, Names) or (GetArrayLength(Names) = 0) or
     (GetArrayLength(Names) > 64) or not RegGetSubkeyNames(HKCU, UninstallKey, Subkeys) or
     (GetArrayLength(Subkeys) <> 0) then exit;
  SetArrayLength(PreviousValues, GetArrayLength(Names));
  for I := 0 to GetArrayLength(Names) - 1 do begin
    PreviousValues[I].Name := Names[I];
    Size := 0;
    if RegGetValue($80000001, UninstallKey, Names[I], $10000016, Kind, 0, Size) <> 0 then exit;
    PreviousValues[I].ValueType := Kind;
    case Kind of
      1, 2: if not RegQueryStringValue(HKCU, UninstallKey, Names[I], PreviousValues[I].Text) then exit;
      4: if not RegQueryDWordValue(HKCU, UninstallKey, Names[I], PreviousValues[I].Number) then exit;
      else exit;
    end;
  end;
  for I := 0 to 2 do begin
    Original := AddBackslash(PreviousDir) + UninstallFile(I);
    if (I = 2) and (GetFileAttributes(Original) = InvalidAttributes) and (DllGetLastError = FileNotFound) then continue;
    if not IsRegularFile(Original) then exit;
    Backup := ExpandConstant('{tmp}\') + UninstallFile(I);
    if not CopyFile(Original, Backup, True) or (GetSHA256OfFile(Backup) <> GetSHA256OfFile(Original)) then exit;
  end;
  Result := True;
end;

function RestorePreviousRegistration: Boolean;
var
  I: Integer;
  Icon, Original, Backup, Temp: String;
  Attr, Error: Cardinal;
  OK: Boolean;
begin
  Result := False;
  if not PreviousPayloadExists then exit;
  { Never overwrite a different registration seen after rollback. }
  if RegQueryStringValue(HKCU, UninstallKey, 'DisplayIcon', Icon) and
     (CompareText(Icon, PreviousIcon) <> 0) and (CompareText(Icon, PayloadDir('') + '\bin\transcribe-gui.exe') <> 0) then exit;
  for I := 0 to 2 do begin
    Backup := ExpandConstant('{tmp}\') + UninstallFile(I);
    if not FileExists(Backup) then continue;
    Original := AddBackslash(PreviousDir) + UninstallFile(I);
    Attr := GetFileAttributes(Original);
    Error := DllGetLastError;
    if Attr = InvalidAttributes then begin
      if Error <> FileNotFound then exit;
    end else begin
      if (Attr and $410) <> 0 then exit;
      if GetSHA256OfFile(Backup) = GetSHA256OfFile(Original) then continue;
    end;
    Temp := Original + '.' + Slot + '.restore';
    if not CopyFile(Backup, Temp, True) then exit;
    if not MoveFileEx(Temp, Original, 9) then begin
      DeleteFile(Temp);
      exit;
    end;
  end;
  if RegistrationStarted then
    for I := 0 to GetArrayLength(PreviousValues) - 1 do with PreviousValues[I] do begin
      case ValueType of
        1: OK := RegWriteStringValue(HKCU, UninstallKey, Name, Text);
        2: OK := RegWriteExpandStringValue(HKCU, UninstallKey, Name, Text);
        4: OK := RegWriteDWordValue(HKCU, UninstallKey, Name, Number);
      end;
      if not OK then exit;
    end;
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Dir: String;
  State, SlotState: TDirectoryState;
begin
  Dir := RemoveBackslashUnlessRoot(WizardDirValue);
  Result := CustomMessage('EmptyFolder');
  State := InspectDirectory(Dir);
  SlotState := InspectDirectory(AddBackslash(Dir) + Slot);
  if (State = dsUnknown) or (SlotState = dsUnknown) then begin
    Result := CustomMessage('DirectoryInspection');
    exit;
  end;
  if (Length(Dir) <= 3) or (State = dsUnsafe) or (SlotState <> dsAbsent) then exit;
  if RegKeyExists(HKCU, UninstallKey) then begin
    Result := CustomMessage('RegistrationInvalid');
    if not OwnsPreviousInstallation then begin
      Log('Refusing to use unverified previous installation registration.');
      exit;
    end;
    if CompareText(Dir, PreviousDir) <> 0 then begin
      Result := FmtMessage(CustomMessage('ExistingFolder'), [PreviousDir]);
      exit;
    end;
    if OlderThanPrevious then begin
      Result := FmtMessage(CustomMessage('OlderVersion'), [PreviousVersion]);
      exit;
    end;
    Result := CustomMessage('RegistrationInvalid');
    if not UpgradePrepared then UpgradePrepared := SavePreviousRegistration;
    if not UpgradePrepared then begin
      Log('Could not snapshot the previous uninstall information.');
      exit;
    end;
  end else if State = dsDirectory then begin
    State := InspectContents(Dir);
    if State = dsUnknown then Result := CustomMessage('DirectoryInspection');
    if State <> dsEmpty then exit;
  end;
  Result := '';
end;

procedure RegisterExtraCloseApplicationsResources;
var
  Bin, Name: String;
  N: Integer;
begin
  if not OwnsPreviousInstallation then exit;
  Bin := AddBackslash(ExtractFileDir(PreviousIcon));
  for N := 0 to 5 do begin
    case N of
      0: Name := 'transcribe-gui.exe';
      1: Name := 'transcribe.exe';
      2: Name := 'tools\whisper-cli.exe';
      3: Name := 'tools\ffmpeg.exe';
      4: Name := 'tools\yt-dlp.exe';
      5: Name := 'tools\ffprobe.exe';
    end;
    if FileExists(Bin + Name) then RegisterExtraCloseApplicationsResource(False, Bin + Name);
  end;
end;

function FindPathEntry(const Value, Entry: String; var First, Last: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  First := 1;
  if Entry = '' then exit;
  for I := 1 to Length(Value) + 1 do begin
    if (I <= Length(Value)) and (Value[I] <> ';') then continue;
    Last := I - 1;
    if CompareText(Copy(Value, First, I - First), Entry) = 0 then begin
      Result := True;
      exit;
    end;
    First := I + 1;
  end;
end;

function UpdatePath(const NewEntry: String): Boolean;
var
  OldEntry, Value, Original, Own: String;
  First, Last: Integer;
  ValueType, Size: LongWord;
  Lookup: LongInt;
begin
  Result := False;
  RegQueryStringValue(HKCU, IntegrationKey, 'PathEntry', OldEntry);
  if (OldEntry = '') and (NewEntry = '') then begin
    Result := True;
    exit;
  end;
  Size := 0;
  { Read the type without expanding the user's %VARIABLE% references. }
  Lookup := RegGetValue($80000001, EnvironmentKey, 'Path', $10000006, ValueType, 0, Size);
  if Lookup = 2 then ValueType := 2
  else if (Lookup <> 0) or not RegQueryStringValue(HKCU, EnvironmentKey, 'Path', Value) then exit;
  Original := Value;
  if FindPathEntry(Value, OldEntry, First, Last) then begin
    if Last < Length(Value) then Last := Last + 1
    else if First > 1 then First := First - 1;
    Delete(Value, First, Last - First + 1);
  end;
  Own := '';
  if (NewEntry <> '') and not FindPathEntry(Value, NewEntry, First, Last) then begin
    if Value <> '' then Value := Value + ';';
    Value := Value + NewEntry;
    Own := NewEntry;
  end;
  if Length(Value) > 32766 then exit;
  if not RegWriteStringValue(HKCU, IntegrationKey, 'PathEntry', Own) then exit;
  Result := Value = Original;
  if not Result then begin
    if ValueType = 1 then Result := RegWriteStringValue(HKCU, EnvironmentKey, 'Path', Value)
    else Result := RegWriteExpandStringValue(HKCU, EnvironmentKey, 'Path', Value);
  end;
  if not Result then RegWriteStringValue(HKCU, IntegrationKey, 'PathEntry', OldEntry)
  else if Own = '' then RegDeleteValue(HKCU, IntegrationKey, 'PathEntry');
end;

function UpdateLink(const Link, Target, Entry: String): Boolean;
var
  OldHash, Temp, NewHash: String;
begin
  Result := False;
  RegQueryStringValue(HKCU, IntegrationKey, Entry, OldHash);
  if FileExists(Link) and ((OldHash = '') or (OldHash <> GetSHA256OfFile(Link))) then begin
    { Don't overwrite or remove a shortcut we don't own. }
    Result := Target = '';
    exit;
  end;
  if Target = '' then begin
    Result := not FileExists(Link) or DeleteFile(Link);
    if Result then RegDeleteValue(HKCU, IntegrationKey, Entry);
    exit;
  end;
  if not ForceDirectories(ExtractFileDir(Link)) then exit;
  Temp := Link + '.' + Slot + '.lnk';
  if GetFileAttributes(Temp) <> $FFFFFFFF then exit;
  try
    CreateShellLink(Temp, 'Transcribe', Target, '', ExtractFileDir(Target), Target, 0, 1);
    NewHash := GetSHA256OfFile(Temp);
    if not RegWriteStringValue(HKCU, IntegrationKey, Entry, NewHash) then exit;
    Result := MoveFileEx(Temp, Link, 9); { Replace existing; write through. }
    if not Result then RegWriteStringValue(HKCU, IntegrationKey, Entry, OldHash);
  except
    Log(GetExceptionMessage);
  end;
  if FileExists(Temp) then DeleteFile(Temp);
end;

procedure UpdateIntegrations(Installing: Boolean);
var
  Target, Desktop, Bin: String;
  StartOK, DesktopOK, PathOK: Boolean;
begin
  if Installing then begin
    Target := PayloadDir('') + '\bin\transcribe-gui.exe';
    if WizardIsTaskSelected('desktopicon') then Desktop := Target;
    if WizardIsTaskSelected('userpath') then Bin := ExtractFileDir(Target);
  end;
  StartOK := UpdateLink(ExpandConstant('{userprograms}\Transcribe.lnk'), Target, 'StartLink');
  DesktopOK := UpdateLink(ExpandConstant('{userdesktop}\Transcribe.lnk'), Desktop, 'DesktopLink');
  PathOK := UpdatePath(Bin);
  if not (StartOK and DesktopOK and PathOK) then begin
    Log(Format('Integration status: Start=%d Desktop=%d PATH=%d', [Ord(StartOK), Ord(DesktopOK), Ord(PathOK)]));
    if Installing then SuppressibleMsgBox(FmtMessage(CustomMessage('IntegrationWarning'), [ExtractFileDir(Target)]),
      mbInformation, MB_OK, IDOK);
  end else if not Installing then RegDeleteKeyIfEmpty(HKCU, IntegrationKey);
end;

function CheckCompletePayload: Boolean;
var
  Files: TArrayOfString;
  I: Integer;
begin
  { Inno 6.7.3 evaluates CreateUninstallRegKey inside PerformInstall, before
    RegisterUninstallInfo/Save/Clear. EvalDirectiveCheck propagates a fatal
    error (unlike NeedRestart and AfterInstall), so Inno rolls back. }
  ExtractTemporaryFile('payload-files.txt');
  if LoadStringsFromFile(ExpandConstant('{tmp}\payload-files.txt'), Files) then begin
    I := 0;
    while (I < GetArrayLength(Files)) and FileExists(AddBackslash(PayloadDir('')) + Files[I]) do
      I := I + 1;
    Result := (I > 0) and (I = GetArrayLength(Files));
    if Result then begin
      RegistrationStarted := True;
      exit;
    end;
    if I < GetArrayLength(Files) then Log('Missing application file: ' + Files[I]);
  end;
  RaiseException(CustomMessage('IncompletePayload'));
end;

#ifdef LifecycleFixture
procedure CancelButtonClick(Page: Integer; var Cancel, Confirm: Boolean);
begin
  if ExpandConstant('{param:fixture|}') = 'cancel' then Confirm := False;
end;
#endif

procedure CurStepChanged(Step: TSetupStep);
begin
  if Step = ssPostInstall then begin
    Committed := True;
    UpdateIntegrations(True);
  end;
end;

procedure DeinitializeSetup;
var
  Restored: Boolean;
begin
#ifdef LifecycleFixture
  if (LockedLog <> 0) and (LockedLog <> THandle(-1)) then CloseHandle(LockedLog);
#endif
  if not UpgradePrepared or Committed then exit;
  Restored := False;
  try
    Restored := RestorePreviousRegistration;
  except
    Log(GetExceptionMessage);
  end;
  if Restored then Log('Previous uninstall information preserved after failed upgrade.')
  else begin
    Log('Could not restore previous uninstall information in ' + PreviousDir);
    SuppressibleMsgBox(CustomMessage('RecoveryFailed'), mbError, MB_OK, IDOK);
  end;
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if Step = usUninstall then UpdateIntegrations(False);
end;

#ifdef LifecycleFixture
procedure RegisterPreviousData(PreviousDataKey: Integer);
begin
  if ExpandConstant('{param:fixture|}') <> 'uninstall-log' then exit;
  { RegisterUninstallInfo has written the replacement entry; Save has not yet
    opened the already selected .dat. Deny its exclusive read/write open. }
  LockedLog := OpenForRead(AddBackslash(PreviousDir) + Uninstaller + '.dat', $80000000, 1, 0, 3, 0, 0);
  if LockedLog <> THandle(-1) then Log('Fault fixture: locked previous uninstall log before Save.');
end;

procedure FixtureCancel;
begin
  if ExpandConstant('{param:fixture|}') = 'cancel' then WizardForm.Close;
end;

function FixtureIncludesMarker: Boolean;
begin
  Result := ExpandConstant('{param:fixture|}') <> 'incomplete';
end;

function FixtureFails: Boolean;
begin
  Result := ExpandConstant('{param:fixture|}') = 'fail';
end;
#endif
