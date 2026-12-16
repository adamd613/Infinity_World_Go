; Windows installer for Infinity World. Built by tools/build_release.sh with
; makensis -DVERSION=... -DSRC=<dist/Windows> -DICON=<.ico> -DOUT=<setup.exe>
Unicode true
SetCompressor /SOLID lzma
!include "MUI2.nsh"

Name "Infinity World"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\Infinity World"
InstallDirRegKey HKCU "Software\Infinity World" "InstallDir"
RequestExecutionLevel user
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "Infinity World"
VIAddVersionKey "FileDescription" "Infinity World installer"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "Infinity World"

!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_FINISHPAGE_RUN "$INSTDIR\InfinityWorld.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Play Infinity World"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Section "Install"
  SetOutPath "$INSTDIR"
  ; A reinstall replaces the old files; saves and settings live in the user's AppData, not here.
  RMDir /r "$INSTDIR\node_modules"
  RMDir /r "$INSTDIR\server"
  File /r "${SRC}\*.*"
  File "/oname=InfinityWorld.ico" "${ICON}"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Infinity World.lnk" "$INSTDIR\InfinityWorld.exe" "" "$INSTDIR\InfinityWorld.ico"
  CreateShortcut "$DESKTOP\Infinity World.lnk" "$INSTDIR\InfinityWorld.exe" "" "$INSTDIR\InfinityWorld.ico"
  WriteRegStr HKCU "Software\Infinity World" "InstallDir" "$INSTDIR"
  !define UNINST "Software\Microsoft\Windows\CurrentVersion\Uninstall\InfinityWorld"
  WriteRegStr HKCU "${UNINST}" "DisplayName" "Infinity World"
  WriteRegStr HKCU "${UNINST}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINST}" "Publisher" "Infinity World"
  WriteRegStr HKCU "${UNINST}" "DisplayIcon" "$INSTDIR\InfinityWorld.ico"
  WriteRegStr HKCU "${UNINST}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNINST}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINST}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$SMPROGRAMS\Infinity World.lnk"
  Delete "$DESKTOP\Infinity World.lnk"
  RMDir /r "$INSTDIR"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\InfinityWorld"
  DeleteRegKey HKCU "Software\Infinity World"
SectionEnd
