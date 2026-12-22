; Skrip installer KalaArtha (Inno Setup 6)
; Mengemas seluruh folder Release Flutter Windows menjadi satu file
; KalaArtha-Setup.exe. Compile dengan:
;   "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" installer\kalaartha.iss
; Hasil: installer\Output\KalaArtha-Setup.exe

#define MyAppName "KalaArtha"
#define MyAppVersion "1.1.0"
#define MyAppPublisher "KalaArtha"
#define MyAppExeName "kalaartha.exe"

[Setup]
; AppId tetap: jangan diubah antar versi agar upgrade/uninstall dikenali.
AppId={{7E4A2C91-5B3D-4F08-9A6E-1C8D2B5F4073}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
; Install per-user: tanpa hak administrator.
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
LicenseFile=..\LICENSE
OutputDir=Output
OutputBaseFilename=KalaArtha-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
MinVersion=10.0
UninstallDisplayIcon={app}\{#MyAppExeName}
; Ikon installer dipakai hanya bila file .ico ada di folder ini,
; jadi skrip tetap bisa di-compile walau .ico belum ikut terunggah.
#if FileExists(AddBackslash(SourcePath) + "kalaartha.ico")
SetupIconFile=kalaartha.ico
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Seluruh hasil build Flutter Windows (kalaartha.exe + DLL + data\).
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
