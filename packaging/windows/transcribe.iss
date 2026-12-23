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
CreateUninstallRegKey=HasCompletePayload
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
en.ExistingFolder=This version must be installed in the existing Transcribe installation folder: %1
ru.ExistingFolder=Эту версию нужно установить в существующую папку Transcribe: %1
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
Source: "{#Payload}\bin\tools\.transcribe-bundle"; DestDir: "{code:PayloadDir}\bin\tools"; Flags: ignoreversion
#ifdef LifecycleFixture
Source: "{#Payload}\package-manifest.json"; DestDir: "{code:PayloadDir}"; DestName: "fixture.json"; Flags: ignoreversion; AfterInstall: FixtureCancel
Source: "{tmp}\transcribe-intentionally-missing-fixture.bin"; DestDir: "{code:PayloadDir}"; Flags: external; ExternalSize: 1; Check: FixtureFails
#endif

[Run]
Filename: "{code:PayloadDir}\bin\transcribe-gui.exe"; WorkingDir: "{code:PayloadDir}\bin"; Description: "{cm:RunTranscribe}"; Flags: postinstall nowait skipifsilent; Check: HasCompletePayload

[Code]
const
  UninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#AppId}_is1';
  IntegrationKey = 'Software\Transcribe\{#AppId}';
  EnvironmentKey = 'Environment';

var
  Slot, PreviousDir, PreviousVersion, PreviousIcon: String;
  CompletePayload, CancellingIncomplete: Boolean;

function MoveFileEx(Existing, NewName: String; Flags: Cardinal): Boolean;
  external 'MoveFileExW@kernel32.dll stdcall';
function GetFileAttributes(FileName: String): Cardinal;
  external 'GetFileAttributesW@kernel32.dll stdcall';
function RegGetValue(Key: LongWord; Subkey, Value: String; Flags: LongWord;
  var ValueType: LongWord; Data: LongWord; var Size: LongWord): LongInt;
  external 'RegGetValueW@advapi32.dll stdcall';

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

function EmptyDir(const Dir: String): Boolean;
var
  Item: TFindRec;
begin
  Result := True;
  if FindFirst(AddBackslash(Dir) + '*', Item) then begin
    try
      repeat
        if (Item.Name <> '.') and (Item.Name <> '..') then begin
          Result := False;
          exit;
        end;
      until not FindNext(Item);
    finally
      FindClose(Item);
    end;
  end;
end;

function SafeLocalDir(Dir: String): Boolean;
var
  Attr: Cardinal;
begin
  Result := False;
  if (Length(Dir) < 4) or (Copy(Dir, 2, 2) <> ':\') or
     (Pos(';', Dir) <> 0) or (Pos('%', Dir) <> 0) then exit;
  while Length(Dir) > 3 do begin
    Attr := GetFileAttributes(Dir);
    if (Attr <> $FFFFFFFF) and ((Attr and $410) <> $10) then exit;
    Dir := ExtractFileDir(Dir);
  end;
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Dir: String;
begin
  Dir := RemoveBackslashUnlessRoot(WizardDirValue);
  Result := CustomMessage('EmptyFolder');
  if not SafeLocalDir(Dir) or (GetFileAttributes(AddBackslash(Dir) + Slot) <> $FFFFFFFF) then exit;
  if PreviousDir <> '' then begin
    if CompareText(Dir, PreviousDir) <> 0 then begin
      Result := FmtMessage(CustomMessage('ExistingFolder'), [PreviousDir]);
      exit;
    end;
    if OlderThanPrevious then begin
      Result := FmtMessage(CustomMessage('OlderVersion'), [PreviousVersion]);
      exit;
    end;
  end else if not EmptyDir(Dir) then exit;
  Result := '';
end;

procedure RegisterExtraCloseApplicationsResources;
var
  Bin, Name: String;
  N: Integer;
begin
  if PreviousIcon = '' then exit;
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

procedure CheckCompletePayload;
var
  Files: TArrayOfString;
  I: Integer;
begin
  try
    ExtractTemporaryFile('payload-files.txt');
  except
    Log(GetExceptionMessage);
  end;
  if LoadStringsFromFile(ExpandConstant('{tmp}\payload-files.txt'), Files) then begin
    I := 0;
    while (I < GetArrayLength(Files)) and FileExists(AddBackslash(PayloadDir('')) + Files[I]) do
      I := I + 1;
    CompletePayload := (I > 0) and (I = GetArrayLength(Files));
    if CompletePayload then exit;
    if I < GetArrayLength(Files) then Log('Missing application file: ' + Files[I]);
  end;
  Log('Incomplete application payload; cancelling before saving uninstall data.');
  SuppressibleMsgBox(CustomMessage('IncompletePayload'), mbError, MB_OK, IDOK);
  CancellingIncomplete := True;
  WizardForm.Close;
end;

function NeedRestart: Boolean;
begin
  Result := False;
  CheckCompletePayload;
end;

function HasCompletePayload: Boolean;
begin
  Result := CompletePayload;
end;

function GetCustomSetupExitCode: Integer;
begin
  Result := 0;
  if not CompletePayload then Result := 4;
end;

procedure CancelButtonClick(Page: Integer; var Cancel, Confirm: Boolean);
begin
  if (Page = wpInstalling) and not CompletePayload and CancellingIncomplete then Confirm := False;
#ifdef LifecycleFixture
  if ExpandConstant('{param:fixture|}') = 'cancel' then Confirm := False;
#endif
end;

procedure CurStepChanged(Step: TSetupStep);
begin
  if (Step = ssPostInstall) and CompletePayload then UpdateIntegrations(True);
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if Step = usUninstall then UpdateIntegrations(False);
end;

#ifdef LifecycleFixture
procedure FixtureCancel;
begin
  if ExpandConstant('{param:fixture|}') = 'cancel' then WizardForm.Close;
end;

function FixtureFails: Boolean;
begin
  Result := ExpandConstant('{param:fixture|}') = 'fail';
end;
#endif
