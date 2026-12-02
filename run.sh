#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TOOLS_DIR="$SCRIPT_DIR/.tools"

if [[ ! -f "$TOOLS_DIR/MotionPhoto2/motionphoto2.py" || ! -x "$TOOLS_DIR/exiftool/exiftool" ]]; then
  echo "Перший запуск у режимі без .app — завантажую компоненти у локальну папку .tools/..."
  "$SCRIPT_DIR/scripts/fetch_deps.sh" "$TOOLS_DIR"
  echo ""
fi

exec /usr/bin/python3 "$SCRIPT_DIR/src/cli_convert.py" --tools-dir "$TOOLS_DIR" "$@"
