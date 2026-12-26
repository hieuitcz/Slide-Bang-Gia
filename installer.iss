; Bộ cài đặt Slide Bảng Giá (app chạy slide ảnh toàn màn hình trên
; màn hình thứ 2 — tivi cắm HDMI vào máy tính, Flutter Windows).
; Biên dịch bằng Inno Setup 6 trên CI Windows (xem
; .github/workflows/build-windows.yml): iscc installer.iss
; Cài bundle Windows (build\windows\x64\runner\Release) vào
; {autopf}\Slide Bang Gia, tạo shortcut ngoài desktop tên
; "Slide Bảng Giá" + shortcut Start Menu, có uninstaller.
; Không cần quyền admin (cài cho user hiện tại).

#define MyAppName "Slide Bảng Giá"
; CI truyền /DMyAppVersion="1.0.<số bản>" để version bộ cài đếm theo
; số bản; build tay không truyền thì giữ 1.0.0.
#ifndef MyAppVersion
#define MyAppVersion "1.0.0"
#endif
#define MyAppExeName "slide_bang_gia.exe"

[Setup]
AppId={{D865F4C9-3612-402F-B919-8EF43DADA834}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=Hiếu Lê
DefaultDirName={autopf}\Slide Bang Gia
DefaultGroupName={#MyAppName}
OutputDir=installer-output
OutputBaseFilename=SlideBangGia-Setup
SetupIconFile=windows\runner\resources\app_icon.ico
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=lowest
UninstallDisplayName={#MyAppName}
WizardStyle=modern
; Không dùng [Languages] tiếng Việt: Inno Setup 6 không kèm file
; Vietnamese.isl nên biên dịch lỗi "Couldn't open include file".
; Để wizard tiếng Anh mặc định cho chắc.

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Gỡ cài đặt {#MyAppName}"; Filename: "{uninstallexe}"

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Mở {#MyAppName}"; Flags: nowait postinstall
