#!/bin/zsh
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <target_dir>"
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="$1"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

for cmd in git curl tar /usr/bin/python3; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Помилка: не знайдено '$cmd'. Встановіть Xcode Command Line Tools: xcode-select --install"
    exit 1
  fi
done

rm -rf "$TARGET"
mkdir -p "$TARGET/pylibs/gooey"

echo "1/3 Завантаження MotionPhoto2..."
git clone --depth 1 https://github.com/PetrVys/MotionPhoto2.git "$TARGET/MotionPhoto2"
MP_SHA=$(git -C "$TARGET/MotionPhoto2" rev-parse --short HEAD)
MP_TAG=$(curl -fsSL https://api.github.com/repos/PetrVys/MotionPhoto2/releases/latest 2>/dev/null \
  | /usr/bin/python3 -c 'import sys,json; print(json.load(sys.stdin).get("tag_name",""))' 2>/dev/null || echo "")
[[ -z "$MP_TAG" ]] && MP_TAG="$MP_SHA"
rm -rf "$TARGET/MotionPhoto2/.git"

echo "2/3 Завантаження ExifTool..."
EXIF_VER=$(curl -fsSL https://exiftool.org/ver.txt | tr -d '[:space:]')
if ! curl -fsSL "https://exiftool.org/Image-ExifTool-${EXIF_VER}.tar.gz" -o "$TMP_DIR/exif.tar.gz" 2>/dev/null \
   || ! tar -tzf "$TMP_DIR/exif.tar.gz" >/dev/null 2>&1; then
  echo "    Використовується дзеркало SourceForge..."
  curl -fsSL "https://sourceforge.net/projects/exiftool/files/Image-ExifTool-${EXIF_VER}.tar.gz/download" -o "$TMP_DIR/exif.tar.gz"
fi
tar -xzf "$TMP_DIR/exif.tar.gz" -C "$TARGET"
mv "$TARGET/Image-ExifTool-${EXIF_VER}" "$TARGET/exiftool"

echo "3/3 Пакування бібліотек Python..."
/usr/bin/python3 -m pip install --target "$TARGET/pylibs" --prefer-binary --upgrade --disable-pip-version-check lxml PyExifTool six
cp "$SCRIPT_DIR/src/gooey_shim.py" "$TARGET/pylibs/gooey/__init__.py"

/usr/bin/python3 -c 'import json,sys; json.dump({"mp_tag":sys.argv[1],"mp_sha":sys.argv[2],"exif_ver":sys.argv[3]}, open(sys.argv[4],"w"))' \
  "$MP_TAG" "$MP_SHA" "$EXIF_VER" "$TARGET/versions.json"

echo "Перевірка завантажених компонентів..."
EXIF_CHECK=$(PATH="$TARGET/exiftool:$PATH" exiftool -ver)
PYTHONPATH="$TARGET/pylibs" /usr/bin/python3 "$TARGET/MotionPhoto2/motionphoto2.py" -h >/dev/null
echo "✔ Компоненти готові: MotionPhoto2 ${MP_TAG}, ExifTool ${EXIF_CHECK}"
