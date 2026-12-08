#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="MDE"
BUNDLE_ID="com.congqianv.mde"
VERSION="${MDE_VERSION:-1.0.0}"
UNIVERSAL=false

for arg in ${1+"$@"}; do
  case "$arg" in
    --universal)
      UNIVERSAL=true
      ;;
  esac
done

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
DMG_STAGING="$DIST_DIR/dmg-root"
DMG_OUTPUT="$DIST_DIR/${APP_NAME}.dmg"
ZIP_OUTPUT="$DIST_DIR/${APP_NAME}-macOS.zip"

rm -rf "$DIST_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

echo "==> Building ${APP_NAME} (${VERSION})..."
EXTRA_FLAGS=()
if [ -n "${SWIFT_BUILD_EXTRA_FLAGS:-}" ]; then
  # shellcheck disable=SC2206
  EXTRA_FLAGS=(${SWIFT_BUILD_EXTRA_FLAGS})
fi

if [ "$UNIVERSAL" = true ]; then
  swift build -c release --triple arm64-apple-macosx13.0 ${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"}
  ARM64_DIR="$(swift build -c release --triple arm64-apple-macosx13.0 --show-bin-path ${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"})"
  swift build -c release --triple x86_64-apple-macosx13.0 ${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"}
  X64_DIR="$(swift build -c release --triple x86_64-apple-macosx13.0 --show-bin-path ${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"})"
  lipo -create -output "$APP_BUNDLE/Contents/MacOS/${APP_NAME}" "${ARM64_DIR}/${APP_NAME}" "${X64_DIR}/${APP_NAME}"
else
  swift build -c release ${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"}
  BIN_DIR="$(swift build -c release --show-bin-path ${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"})"
  cp "${BIN_DIR}/${APP_NAME}" "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
fi

chmod +x "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"

echo "==> Generating Retina AppIcon.icns..."
SCRIPT_FLAGS=()
if [ -n "${SWIFT_SCRIPT_EXTRA_FLAGS:-}" ]; then
  # shellcheck disable=SC2206
  SCRIPT_FLAGS=(${SWIFT_SCRIPT_EXTRA_FLAGS})
fi
swift ${SCRIPT_FLAGS[@]+"${SCRIPT_FLAGS[@]}"} "$ROOT_DIR/scripts/generate-icon.swift" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${APP_NAME}</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>CFBundleDocumentTypes</key>
  <array>
    <dict>
      <key>CFBundleTypeExtensions</key>
      <array>
        <string>md</string>
        <string>markdown</string>
        <string>mdown</string>
        <string>mkd</string>
      </array>
      <key>CFBundleTypeName</key>
      <string>Markdown Document</string>
      <key>CFBundleTypeRole</key>
      <string>Editor</string>
      <key>LSHandlerRank</key>
      <string>Alternate</string>
      <key>LSItemContentTypes</key>
      <array>
        <string>net.daringfireball.markdown</string>
        <string>public.plain-text</string>
      </array>
    </dict>
    <dict>
      <key>CFBundleTypeExtensions</key>
      <array>
        <string>pdf</string>
      </array>
      <key>CFBundleTypeName</key>
      <string>PDF Document</string>
      <key>CFBundleTypeRole</key>
      <string>Viewer</string>
      <key>LSHandlerRank</key>
      <string>Alternate</string>
      <key>LSItemContentTypes</key>
      <array>
        <string>com.adobe.pdf</string>
      </array>
    </dict>
    <dict>
      <key>CFBundleTypeExtensions</key>
      <array>
        <string>json</string>
        <string>jsonc</string>
      </array>
      <key>CFBundleTypeName</key>
      <string>JSON Document</string>
      <key>CFBundleTypeRole</key>
      <string>Editor</string>
      <key>LSHandlerRank</key>
      <string>Alternate</string>
      <key>LSItemContentTypes</key>
      <array>
        <string>public.json</string>
        <string>public.plain-text</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
EOF

printf "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

echo "==> Ad-hoc signing ${APP_NAME}.app..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Archiving ${APP_NAME}-macOS.zip..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_OUTPUT"

echo "==> Packaging ${APP_NAME}.dmg..."
mkdir -p "$DMG_STAGING"
cp -R "$APP_BUNDLE" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"

if hdiutil create -volname "${APP_NAME}" -srcfolder "$DMG_STAGING" -ov -format UDZO "$DMG_OUTPUT"; then
  rm -rf "$DMG_STAGING"
  echo "==> Built successfully:"
  echo "    App: $APP_BUNDLE"
  echo "    ZIP: $ZIP_OUTPUT"
  echo "    DMG: $DMG_OUTPUT"
else
  rm -rf "$DMG_STAGING"
  if [ "${CI:-false}" = "true" ]; then
    echo "Error: hdiutil failed to create DMG in CI environment" >&2
    exit 1
  fi
  echo "Warning: hdiutil DMG creation skipped/restricted in this environment. App bundle & ZIP are ready at $DIST_DIR"
fi
