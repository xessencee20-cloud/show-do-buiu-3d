; SHOW DO BUIU 3D — Instalador Oficial para Windows (PC) com Auto-Updater via GitHub Releases
; Compilado com NSIS (https://sourceforge.net/projects/nsis/, licença zlib/libpng)

Unicode true
!include "MUI2.nsh"

!define APP_NAME "SHOW DO BUIU 3D"
!ifndef APP_VERSION
  !define APP_VERSION "4.5.0"
!endif
!ifndef SAIDA
  !define SAIDA "..\build\ShowDoBuiu_Setup.exe"
!endif
!define APP_PUBLISHER "Show do Buiu Studio"
!define LAUNCHER_EXE "ShowDoBuiu_Launcher.exe"
!define APP_EXE "ShowDoBuiu.exe"
!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\ShowDoBuiu3D"

Name "${APP_NAME} ${APP_VERSION}"
OutFile "${SAIDA}"
InstallDir "$LOCALAPPDATA\Programs\ShowDoBuiu3D"
InstallDirRegKey HKCU "${UNINSTALL_KEY}" "InstallLocation"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 32

!define MUI_ICON "show_do_buiu.ico"
!define MUI_UNICON "show_do_buiu.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${LAUNCHER_EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Abrir ${APP_NAME} agora!"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "PortugueseBR"

Section "SHOW DO BUIU 3D (Jogo + Launcher Auto-Updater + Voz Neural HD PT-BR)" SecMain
  SectionIn RO
  ; Instalando por cima: fecha o jogo e tira a atualização antiga, que taparia a versão nova
  nsExec::ExecToStack 'taskkill /F /IM ShowDoBuiu.exe'
  nsExec::ExecToStack 'taskkill /F /IM buiu_tts.exe'
  nsExec::ExecToStack 'taskkill /F /IM buiu_relay.exe'
  Sleep 600
  Delete "$INSTDIR\patches\update.pck"
  SetOutPath "$INSTDIR"

  ; Launcher Auto-Updater (verifica GitHub Releases e aplica patches leves automaticamente)
  File "..\build\win64\ShowDoBuiu_Launcher.exe"
  File "..\build\win64\launcher_config.json"
  File "..\build\win64\version.json"

  ; Executável Godot 4 + pacote 3D base (7 personagens, gestos e 2.426 perguntas)
  File "..\build\win64\ShowDoBuiu.exe"
  File "..\build\win64\ShowDoBuiu.pck"

  ; Motor nativo de voz neural PT-BR (Edge-TTS + cache local + Piper offline)
  File "..\build\win64\buiu_tts.exe"
  ; Servidor da sala na rede local ou Radmin
  File "..\build\win64\buiu_relay.exe"
  File "show_do_buiu.ico"

  ; Piper TTS 100% offline embutido (reserva automática sem internet)
  SetOutPath "$INSTDIR\piper"
  File /r "..\build\win64\piper\*.*"

  ; Pasta de patches incrementais gerenciada pelo Launcher
  CreateDirectory "$INSTDIR\patches"

  ; Atalhos no Menu Iniciar e na Área de Trabalho apontando para o Launcher Auto-Updater
  SetOutPath "$INSTDIR"
  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${LAUNCHER_EXE}" "" "$INSTDIR\show_do_buiu.ico" 0
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\Desinstalar ${APP_NAME}.lnk" "$INSTDIR\Desinstalar.exe" "" "$INSTDIR\show_do_buiu.ico" 0
  CreateShortCut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\${LAUNCHER_EXE}" "" "$INSTDIR\show_do_buiu.ico" 0

  ; Registro no Painel de Controle do Windows
  WriteUninstaller "$INSTDIR\Desinstalar.exe"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "${APP_NAME}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${APP_VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "Publisher" "${APP_PUBLISHER}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\show_do_buiu.ico"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\Desinstalar.exe"'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  nsExec::ExecToStack 'taskkill /F /IM buiu_tts.exe'
  nsExec::ExecToStack 'taskkill /F /IM buiu_relay.exe'
  nsExec::ExecToStack 'taskkill /F /IM ShowDoBuiu.exe'
  Delete "$DESKTOP\${APP_NAME}.lnk"
  RMDir /r "$SMPROGRAMS\${APP_NAME}"
  Sleep 600
  ; Apaga só o que o jogo instalou: a pessoa pode ter escolhido uma pasta com outras coisas
  Delete "$INSTDIR\ShowDoBuiu*.exe"
  Delete "$INSTDIR\ShowDoBuiu*.exe.old"
  Delete "$INSTDIR\ShowDoBuiu*.pck"
  Delete "$INSTDIR\buiu_tts.exe"
  Delete "$INSTDIR\buiu_tts.exe.old"
  Delete "$INSTDIR\buiu_relay.exe"
  Delete "$INSTDIR\buiu_relay.exe.old"
  Delete "$INSTDIR\launcher_config.json"
  Delete "$INSTDIR\version.json"
  Delete "$INSTDIR\last_update_error.log"
  Delete "$INSTDIR\show_do_buiu.ico"
  Delete "$INSTDIR\Desinstalar.exe"
  RMDir /r "$INSTDIR\piper"
  RMDir /r "$INSTDIR\patches"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
SectionEnd
