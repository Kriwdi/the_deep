; DEEP Windows installer (NSIS 3). Built by tools/build_installer.sh:
;   makensis -DVERSION=x.y.z -DSRC=<export dir> -DOUT=<setup.exe> installer/deep.nsi
;   add -DUPDATE for the small update installer that only replaces the game pack.
; Installs per user (no admin prompt) into %LOCALAPPDATA%\Programs\DEEP.

Unicode true
SetCompressor /SOLID lzma
SetCompressorDictSize 64
RequestExecutionLevel user
ManifestDPIAware true

!ifndef VERSION
  !define VERSION "0.0.0"
!endif
!ifndef SRC
  !define SRC "..\build\windows"
!endif
!ifndef OUT
  !define OUT "DEEP_Setup.exe"
!endif

!define APP "DEEP"
!define REGKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\DEEP"

!include "MUI2.nsh"

Name "${APP} ${VERSION}"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\${APP}"
InstallDirRegKey HKCU "${REGKEY}" "InstallLocation"
BrandingText "${APP} ${VERSION}"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "FileDescription" "${APP} installer"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" " "

!define MUI_ABORTWARNING
!define MUI_ICON "..\assets\icon\deep.ico"
!define MUI_UNICON "..\assets\icon\deep.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\DEEP.exe"

!ifdef UPDATE
  !insertmacro MUI_PAGE_INSTFILES
  !insertmacro MUI_PAGE_FINISH
!else
  !insertmacro MUI_PAGE_DIRECTORY
  !insertmacro MUI_PAGE_INSTFILES
  !insertmacro MUI_PAGE_FINISH
  !insertmacro MUI_UNPAGE_CONFIRM
  !insertmacro MUI_UNPAGE_INSTFILES
!endif

!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Hungarian"

LangString NeedFull ${LANG_ENGLISH} "DEEP is not installed yet. Please run the full DEEP setup first."
LangString NeedFull ${LANG_HUNGARIAN} "A DEEP még nincs telepítve. Először a teljes DEEP telepítőt futtasd."
LangString StillRunning ${LANG_ENGLISH} "Please close DEEP before continuing."
LangString StillRunning ${LANG_HUNGARIAN} "Kérlek, zárd be a DEEP-et a folytatás előtt."

Function .onInit
  !insertmacro MUI_LANGDLL_DISPLAY
!ifdef UPDATE
  ReadRegStr $0 HKCU "${REGKEY}" "InstallLocation"
  StrCmp $0 "" 0 +3
    MessageBox MB_ICONSTOP "$(NeedFull)"
    Abort
  StrCpy $INSTDIR $0
!endif
FunctionEnd

Section "DEEP" SecMain
  SectionIn RO
  SetOutPath "$INSTDIR"
  ; A running game keeps its packs locked.
  retry:
  ClearErrors
  IfFileExists "$INSTDIR\DEEP.pck" 0 +4
    FileOpen $1 "$INSTDIR\DEEP.pck" a
    IfErrors 0 +2
      MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "$(StillRunning)" IDRETRY retry IDCANCEL quit
    FileClose $1
  Goto go
  quit:
  Quit
  go:
  File "${SRC}\DEEP.pck"
!ifndef UPDATE
  File "${SRC}\DEEP.exe"
  File "${SRC}\DEEP_assets.pck"
  File "..\assets\icon\deep.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateDirectory "$SMPROGRAMS\${APP}"
  CreateShortcut "$SMPROGRAMS\${APP}\${APP}.lnk" "$INSTDIR\DEEP.exe" "" "$INSTDIR\deep.ico" 0
  CreateShortcut "$SMPROGRAMS\${APP}\Uninstall ${APP}.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\DEEP.exe" "" "$INSTDIR\deep.ico" 0
  WriteRegStr HKCU "${REGKEY}" "DisplayName" "${APP}"
  WriteRegStr HKCU "${REGKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${REGKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${REGKEY}" "DisplayIcon" "$INSTDIR\deep.ico"
  WriteRegDWORD HKCU "${REGKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${REGKEY}" "NoRepair" 1
!endif
  WriteRegStr HKCU "${REGKEY}" "DisplayVersion" "${VERSION}"
SectionEnd

!ifndef UPDATE
Section "Uninstall"
  Delete "$INSTDIR\DEEP.exe"
  Delete "$INSTDIR\DEEP.pck"
  Delete "$INSTDIR\DEEP_assets.pck"
  Delete "$INSTDIR\deep.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${APP}\${APP}.lnk"
  Delete "$SMPROGRAMS\${APP}\Uninstall ${APP}.lnk"
  RMDir "$SMPROGRAMS\${APP}"
  Delete "$DESKTOP\${APP}.lnk"
  DeleteRegKey HKCU "${REGKEY}"
  ; Saves and settings in %APPDATA%\Godot\app_userdata\DEEP are kept.
SectionEnd
!endif
