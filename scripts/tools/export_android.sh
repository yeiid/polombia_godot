#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/home/yeiid/Descargas/Godot_v4.7.2-stable_linux.x86_64}"
OUT_DIR="${PROJECT_DIR}/builds/android"
MODE="${1:-both}" # apk | aab | both

mkdir -p "${OUT_DIR}"

if [ ! -f "${PROJECT_DIR}/export_presets.cfg" ]; then
  echo "ERROR: Falta ${PROJECT_DIR}/export_presets.cfg" >&2
  exit 1
fi

case "${MODE}" in
  apk)
    echo "==> Exportando Android APK (Pruebas)..."
    "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --export-release "Android APK (Pruebas)" "${OUT_DIR}/Polombia-pruebas.apk"
    ;;
  aab)
    echo "==> Exportando Google Play App Bundle (.aab)..."
    "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --export-release "Google Play (AAB)" "${OUT_DIR}/Polombia-GooglePlay.aab"
    ;;
  both)
    echo "==> Exportando Android APK (Pruebas)..."
    "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --export-release "Android APK (Pruebas)" "${OUT_DIR}/Polombia-pruebas.apk"
    echo "==> Exportando Google Play App Bundle (.aab)..."
    "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --export-release "Google Play (AAB)" "${OUT_DIR}/Polombia-GooglePlay.aab"
    ;;
  *)
    echo "Uso: $0 [apk|aab|both]" >&2
    exit 1
    ;;
esac

ls -lh "${OUT_DIR}"
