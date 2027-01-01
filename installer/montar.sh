#!/bin/bash
# Monta o instalador completo no Linux.
# Precisa de: Godot 4.4.1 com o modelo de exportação do Windows, Go, makensis (NSISDIR definido)
# e PIPER=pasta com piper.exe e uma voz .onnx. Uso: GODOT=... PIPER=... installer/montar.sh 4.5.0
set -euo pipefail
cd "$(dirname "$0")/.."
V="$1"; B="$PWD/build/win64"; mkdir -p "$B/piper"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Windows Desktop" "$B/ShowDoBuiu.exe"
"$GODOT" --headless --path . --export-pack "Windows Patch" "$PWD/build/ShowDoBuiu_Patch.pck"
for p in buiu_tts buiu_relay buiu_launcher; do
  n=$p; [ $p = buiu_launcher ] && n=ShowDoBuiu_Launcher
  (cd tools/$p && CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags="-s -w -H=windowsgui" -o "$B/$n.exe" .)
done
cp -r "$PIPER"/. "$B/piper/"
printf '{\n  "repo": "xessencee20-cloud/show-do-buiu-3d",\n  "auto_update": true,\n  "game_executable": "ShowDoBuiu.exe"\n}\n' > "$B/launcher_config.json"
printf '{\n  "version": "%s"\n}\n' "$V" > "$B/version.json"
makensis -V2 -INPUTCHARSET UTF8 -DAPP_VERSION="$V" installer/ShowDoBuiu_Setup.nsi
ls -la build/ShowDoBuiu_Setup.exe
