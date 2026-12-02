#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DIST="$SCRIPT_DIR/dist"
APP="$DIST/LiveToMotion.app"
RES="$APP/Contents/Resources"
BUNDLED="$RES/bundled"
TOOLS_DIR="$SCRIPT_DIR/.tools"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

MAKE_ZIP=false
OFFLINE=false
for arg in "$@"; do
  case "$arg" in
    --zip) MAKE_ZIP=true ;;
    --offline) OFFLINE=true ;;
    *) echo "Невідомий параметр: $arg (доступні: --zip, --offline)"; exit 1 ;;
  esac
done

for cmd in swiftc swift sips iconutil /usr/bin/python3; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Помилка: не знайдено '$cmd'. Встановіть Xcode Command Line Tools: xcode-select --install"
    exit 1
  fi
done

echo "Підготовка структури LiveToMotion.app..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$RES"

cat << 'PLIST' > "$APP/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>LiveToMotion</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.livetomotion</string>
    <key>CFBundleName</key>
    <string>LiveToMotion</string>
    <key>CFBundleVersion</key>
    <string>3.0</string>
    <key>CFBundleShortVersionString</key>
    <string>3.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

if [[ "$OFFLINE" == true ]]; then
  if [[ ! -f "$TOOLS_DIR/MotionPhoto2/motionphoto2.py" || ! -x "$TOOLS_DIR/exiftool/exiftool" ]]; then
    echo "Помилка: прапорець --offline потребує попередньо завантаженої папки .tools/ (запустіть ./run.sh або ./build.sh без --offline)."
    exit 1
  fi
  echo "1/3 Копіювання компонентів із локальної папки .tools/ (офлайн)..."
  cp -R "$TOOLS_DIR" "$BUNDLED"
else
  echo "1/3 Завантаження останніх компонентів у програму..."
  "$SCRIPT_DIR/scripts/fetch_deps.sh" "$BUNDLED"
fi

cp "$SCRIPT_DIR/THIRD_PARTY_NOTICES.md" "$RES/THIRD_PARTY_NOTICES.md"
cp "$SCRIPT_DIR/LICENSE" "$RES/LICENSE"

echo "2/3 Генерація значка AppIcon.icns..."
swift "$SCRIPT_DIR/scripts/make_icon.swift" "$TMP_DIR/icon_1024.png"
mkdir -p "$TMP_DIR/AppIcon.iconset"
for sz in 16 32 128 256 512; do
  sips -z $sz $sz "$TMP_DIR/icon_1024.png" --out "$TMP_DIR/AppIcon.iconset/icon_${sz}x${sz}.png" >/dev/null
  d=$((sz * 2))
  sips -z $d $d "$TMP_DIR/icon_1024.png" --out "$TMP_DIR/AppIcon.iconset/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$TMP_DIR/AppIcon.iconset" -o "$RES/AppIcon.icns"

echo "3/3 Компіляція LiveToMotion..."
swiftc -O "$SCRIPT_DIR/src/LiveToMotion.swift" -o "$APP/Contents/MacOS/LiveToMotion"
touch "$APP"

echo "Перевірка офлайн-компонентів..."
EXIF_CHECK=$(PATH="$BUNDLED/exiftool:$PATH" exiftool -ver)
PYTHONPATH="$BUNDLED/pylibs" /usr/bin/python3 "$BUNDLED/MotionPhoto2/motionphoto2.py" -h >/dev/null

echo "✔ Готово! Програма зібрана: $APP (ExifTool ${EXIF_CHECK})"

if [[ "$MAKE_ZIP" == true ]]; then
  ARCH="$(uname -m)"
  ZIP_PATH="$DIST/LiveToMotion-macOS-${ARCH}.zip"
  rm -f "$ZIP_PATH"
  ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP_PATH"
  echo "✔ Архів для GitHub Releases створено: $ZIP_PATH"
fi
