#define MyAppName "FlashRead"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "FlashRead"
#define MyAppExeName "FlashRead.exe"
#define MyAssocProgId "FlashRead.Markdown"

[Setup]
AppId={{9B7C5E8A-4A9E-4B8F-9C2F-1F2E3D4C5B6A}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
AllowNoIcons=yes
OutputDir=..\..\dist
OutputBaseFilename=FlashRead-Setup-{#MyAppVersion}
SetupIconFile=..\..\resources\FlashRead.ico
UninstallDisplayIcon={app}\bin\{#MyAppExeName}
Compression=lzma2/normal
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
ChangesAssociations=yes
WizardStyle=modern
PrivilegesRequired=admin

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务:"
Name: "associate_md"; Description: "将 FlashRead 设为 .md / .markdown / .mdown 默认打开方式"; GroupDescription: "文件关联:"

[Files]
Source: "..\..\dist\FlashRead\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "bin\capture_tool.exe,bin\flashread_debug.log,启动FlashRead.bat"

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\bin\{#MyAppExeName}"
Name: "{group}\卸载 {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\bin\{#MyAppExeName}"; Tasks: desktopicon

[Registry]
; ProgID (system-wide HKCR + per-user HKCU)
Root: HKCR; Subkey: "{#MyAssocProgId}"; ValueType: string; ValueName: ""; ValueData: "Markdown Document"; Flags: uninsdeletekey; Tasks: associate_md
Root: HKCR; Subkey: "{#MyAssocProgId}\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\bin\{#MyAppExeName},0"; Tasks: associate_md
Root: HKCR; Subkey: "{#MyAssocProgId}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\bin\{#MyAppExeName}"" ""%1"""; Tasks: associate_md

Root: HKCU; Subkey: "Software\Classes\{#MyAssocProgId}"; ValueType: string; ValueName: ""; ValueData: "Markdown Document"; Flags: uninsdeletekey; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\{#MyAssocProgId}\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\bin\{#MyAppExeName},0"; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\{#MyAssocProgId}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\bin\{#MyAppExeName}"" ""%1"""; Tasks: associate_md

; File extensions (.md, .markdown, .mdown)
Root: HKCR; Subkey: ".md"; ValueType: string; ValueName: ""; ValueData: "{#MyAssocProgId}"; Tasks: associate_md
Root: HKCR; Subkey: ".md\OpenWithProgids"; ValueType: string; ValueName: "{#MyAssocProgId}"; ValueData: ""; Flags: uninsdeletevalue; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\.md"; ValueType: string; ValueName: ""; ValueData: "{#MyAssocProgId}"; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\.md\OpenWithProgids"; ValueType: string; ValueName: "{#MyAssocProgId}"; ValueData: ""; Flags: uninsdeletevalue; Tasks: associate_md

Root: HKCR; Subkey: ".markdown"; ValueType: string; ValueName: ""; ValueData: "{#MyAssocProgId}"; Tasks: associate_md
Root: HKCR; Subkey: ".markdown\OpenWithProgids"; ValueType: string; ValueName: "{#MyAssocProgId}"; ValueData: ""; Flags: uninsdeletevalue; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\.markdown"; ValueType: string; ValueName: ""; ValueData: "{#MyAssocProgId}"; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\.markdown\OpenWithProgids"; ValueType: string; ValueName: "{#MyAssocProgId}"; ValueData: ""; Flags: uninsdeletevalue; Tasks: associate_md

Root: HKCR; Subkey: ".mdown"; ValueType: string; ValueName: ""; ValueData: "{#MyAssocProgId}"; Tasks: associate_md
Root: HKCR; Subkey: ".mdown\OpenWithProgids"; ValueType: string; ValueName: "{#MyAssocProgId}"; ValueData: ""; Flags: uninsdeletevalue; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\.mdown"; ValueType: string; ValueName: ""; ValueData: "{#MyAssocProgId}"; Tasks: associate_md
Root: HKCU; Subkey: "Software\Classes\.mdown\OpenWithProgids"; ValueType: string; ValueName: "{#MyAssocProgId}"; ValueData: ""; Flags: uninsdeletevalue; Tasks: associate_md

; Windows Default Apps Capabilities & App Paths
Root: HKLM; Subkey: "SOFTWARE\FlashRead\Capabilities"; ValueType: string; ValueName: "ApplicationName"; ValueData: "FlashRead"; Flags: uninsdeletekey
Root: HKLM; Subkey: "SOFTWARE\FlashRead\Capabilities"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "Fast native Markdown reader and editor"
Root: HKLM; Subkey: "SOFTWARE\FlashRead\Capabilities\FileAssociations"; ValueType: string; ValueName: ".md"; ValueData: "{#MyAssocProgId}"
Root: HKLM; Subkey: "SOFTWARE\FlashRead\Capabilities\FileAssociations"; ValueType: string; ValueName: ".markdown"; ValueData: "{#MyAssocProgId}"
Root: HKLM; Subkey: "SOFTWARE\FlashRead\Capabilities\FileAssociations"; ValueType: string; ValueName: ".mdown"; ValueData: "{#MyAssocProgId}"
Root: HKLM; Subkey: "SOFTWARE\RegisteredApplications"; ValueType: string; ValueName: "FlashRead"; ValueData: "SOFTWARE\FlashRead\Capabilities"; Flags: uninsdeletevalue
Root: HKLM; Subkey: "SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\{#MyAppExeName}"; ValueType: string; ValueName: ""; ValueData: "{app}\bin\{#MyAppExeName}"; Flags: uninsdeletekey

[Run]
Filename: "{app}\bin\{#MyAppExeName}"; Description: "启动 {#MyAppName}"; Flags: nowait postinstall skipifsilent
