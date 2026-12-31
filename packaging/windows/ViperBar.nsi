; Built by scripts/build-installer.ps1 from the portable preview payload.
; Interactive startup is opt-in. For a requested silent install use /S /STARTUP.
Unicode true
RequestExecutionLevel user
ManifestDPIAware true
SetCompressor /SOLID lzma
CRCCheck force
Name "ViperBar"
Caption "ViperBar for Windows"
OutFile "${OUTPUT}"
BrandingText "ViperBar   /   ${VERSION}   /   ${REV}"
InstallDir "$LOCALAPPDATA\Programs\ViperBar"
VIProductVersion "${FILEVERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "ProductName" "ViperBar"
VIAddVersionKey "FileDescription" "ViperBar Windows ${ARCH} preview setup"
VIAddVersionKey "FileVersion" "${FILEVERSION}"
VIAddVersionKey "LegalCopyright" "Copyright (c) 2026 kaonis, GPL-3.0-only"

!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "FileFunc.nsh"
!include "Sections.nsh"
!include "x64.nsh"
!define APPKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ViperBar"
!define RUNKEY "Software\Microsoft\Windows\CurrentVersion\Run"
!define MUI_ICON "${WORK}\ViperBar.ico"
!define MUI_UNICON "${WORK}\ViperBar.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${WORK}\wizard.bmp"
!define MUI_ABORTWARNING
!define MUI_COMPONENTSPAGE_SMALLDESC
!define MUI_WELCOMEPAGE_TITLE "ViperBar for Windows"
!define MUI_WELCOMEPAGE_TEXT "Your mouse battery, at a glance.$\r$\n$\r$\nThis ${ARCH} preview installs the tray app, command line tool and runtime for your account only.$\r$\n$\r$\nClose ViperBar before continuing."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "You're ready to play"
!define MUI_FINISHPAGE_TEXT "Click the mouse in your system tray for a battery check. Look under hidden icons if you don't see it."
!define MUI_FINISHPAGE_RUN "$INSTDIR\ViperBar.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Open ViperBar in the system tray"
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ShowSupport
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; Only the finish page has support links. No requests are made during setup.
Function ShowSupport
  ${NSD_CreateLabel} 120u 122u 190u 25u "Enjoying ViperBar? A coffee helps me test more mice. Thanks for playing!"
  Pop $0
  SetCtlColors $0 33434A FFFFFF
  ${NSD_CreateLink} 120u 153u 95u 14u "GitHub Sponsors"
  Pop $0
  SetCtlColors $0 006C58 FFFFFF
  ${NSD_OnClick} $0 OpenSponsors
  ${NSD_CreateLink} 218u 153u 80u 14u "Ko-fi"
  Pop $0
  SetCtlColors $0 006C58 FFFFFF
  ${NSD_OnClick} $0 OpenCoffee
FunctionEnd

Function OpenSponsors
  Pop $0
  ExecShell "open" "https://github.com/sponsors/kaonis"
FunctionEnd

Function OpenCoffee
  Pop $0
  ExecShell "open" "https://ko-fi.com/harrykaonis"
FunctionEnd

!macro RequireClosed
  retry:
  FindWindow $0 "ViperBar.Tray"
  ${If} $0 != 0
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "Choose Exit in the ViperBar tray menu, then click Retry." /SD IDCANCEL IDRETRY retry
    SetErrorLevel 2
    Abort
  ${EndIf}
!macroend

Section "ViperBar tray app and CLI" App
  SectionIn RO
  !insertmacro RequireClosed
  SetOutPath "$INSTDIR"
  SetOverwrite on
  ClearErrors
  File "${PAYLOAD}\*.*"
  File "${WORK}\ViperBar.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\ViperBar.lnk" "$INSTDIR\ViperBar.exe" "" "$INSTDIR\ViperBar.ico"
  WriteRegStr HKCU "${APPKEY}" "DisplayName" "ViperBar (Windows preview)"
  WriteRegStr HKCU "${APPKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${APPKEY}" "Publisher" "ViperBar"
  WriteRegStr HKCU "${APPKEY}" "URLInfoAbout" "https://github.com/kaonis/viperbar"
  WriteRegStr HKCU "${APPKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${APPKEY}" "DisplayIcon" "$INSTDIR\ViperBar.ico,0"
  WriteRegStr HKCU "${APPKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${APPKEY}" "EstimatedSize" ${SIZE_KB}
  WriteRegDWORD HKCU "${APPKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${APPKEY}" "NoRepair" 1
  ${If} ${Errors}
    SetErrorLevel 1
    Abort "Could not complete the installation."
  ${EndIf}
SectionEnd

Section /o "Start ViperBar at sign-in" Startup
  ReadRegStr $0 HKCU "${RUNKEY}" "ViperBar"
  ${If} $0 == ""
  ${OrIf} $0 == '"$INSTDIR\ViperBar.exe"'
    ClearErrors
    WriteRegStr HKCU "${RUNKEY}" "ViperBar" '"$INSTDIR\ViperBar.exe"'
    ${If} ${Errors}
      SetErrorLevel 1
      Abort "Could not enable startup."
    ${EndIf}
  ${Else}
    SetErrorLevel 1
    Abort "Another ViperBar location is registered for startup."
  ${EndIf}
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${App} "Install ViperBar and viper-battery in your local Programs folder and add a Start menu shortcut."
  !insertmacro MUI_DESCRIPTION_TEXT ${Startup} "Open the tray app when you sign in. You can change this later in Settings."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Function .onInit
  !if "${ARCH}" == "arm64"
    ${IfNot} ${IsNativeARM64}
  !else
    ${IfNot} ${IsNativeAMD64}
  !endif
    MessageBox MB_ICONSTOP "This build requires Windows ${ARCH}." /SD IDOK
    SetErrorLevel 3
    Abort
  ${EndIf}
  SetRegView 64
  SetShellVarContext current
  StrCpy $INSTDIR "$LOCALAPPDATA\Programs\ViperBar"
  ReadRegStr $0 HKCU "${APPKEY}" "InstallLocation"
  ${If} $0 != ""
  ${OrIf} ${FileExists} "$INSTDIR\*.*"
  ${OrIf} ${FileExists} "$SMPROGRAMS\ViperBar.lnk"
    MessageBox MB_ICONEXCLAMATION "ViperBar already exists. Uninstall the previous copy first." /SD IDOK
    SetErrorLevel 4
    Abort
  ${EndIf}
  ReadRegStr $0 HKCU "${RUNKEY}" "ViperBar"
  ${If} $0 != ""
  ${AndIf} $0 != '"$INSTDIR\ViperBar.exe"'
    MessageBox MB_ICONEXCLAMATION "Turn off Start at sign-in in your portable copy first." /SD IDOK
    SetErrorLevel 4
    Abort
  ${EndIf}
  ${GetParameters} $0
  ClearErrors
  ${GetOptions} $0 "/STARTUP" $1
  ${IfNot} ${Errors}
    !insertmacro SelectSection ${Startup}
  ${EndIf}
  ClearErrors
FunctionEnd

Function un.onInit
  SetRegView 64
  SetShellVarContext current
  ReadRegStr $0 HKCU "${APPKEY}" "InstallLocation"
  ${If} $0 != "$INSTDIR"
  ${OrIf} $INSTDIR != "$LOCALAPPDATA\Programs\ViperBar"
    SetErrorLevel 1
    Abort
  ${EndIf}
FunctionEnd

Section "Uninstall"
  !insertmacro RequireClosed
  ReadRegStr $0 HKCU "${RUNKEY}" "ViperBar"
  ${If} $0 == '"$INSTDIR\ViperBar.exe"'
    DeleteRegValue HKCU "${RUNKEY}" "ViperBar"
  ${EndIf}
  Delete "$SMPROGRAMS\ViperBar.lnk"
  !include "${WORK}\remove-payload.nsh"
  Delete "$INSTDIR\ViperBar.ico"
  Delete "$INSTDIR\Uninstall.exe"
  DeleteRegKey HKCU "${APPKEY}"
  RMDir "$INSTDIR"
SectionEnd
