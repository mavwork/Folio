#!/bin/zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Folio"
VERSION="1.0.0"
APP_BUNDLE="$PROJECT_DIR/$APP_NAME.app"
BG_IMAGE="$PROJECT_DIR/Resources/dmg_background.png"
ICON_ICNS="$PROJECT_DIR/Resources/AppIcon.icns"
STAGE_DIR="/tmp/folio-dmg-stage"
RW_DMG="/tmp/$APP_NAME-rw.dmg"
FINAL_DMG="$PROJECT_DIR/$APP_NAME-$VERSION.dmg"

if [[ ! -d "$APP_BUNDLE" ]]; then
    "$PROJECT_DIR/build_app.sh"
fi

if [[ ! -f "$BG_IMAGE" ]]; then
    swift "$PROJECT_DIR/Resources/make_dmg_bg.swift" "$BG_IMAGE"
fi

# Clean previous staging / mounted volume
hdiutil detach "/Volumes/$APP_NAME" -quiet 2>/dev/null || true
rm -rf "$STAGE_DIR" "$RW_DMG" "$FINAL_DMG"
mkdir -p "$STAGE_DIR/.background"

cp -R "$APP_BUNDLE" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"
cp "$BG_IMAGE" "$STAGE_DIR/.background/background.png"
if [[ -f "$ICON_ICNS" ]]; then
    cp "$ICON_ICNS" "$STAGE_DIR/.VolumeIcon.icns"
fi

# Create writable DMG
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGE_DIR" \
    -ov \
    -format UDRW \
    -size 40m \
    "$RW_DMG"

# Mount writable DMG
DEVICE=$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" | awk '/\/Volumes\// {print $1; exit}')
MOUNT_POINT="/Volumes/$APP_NAME"
sleep 1

# Mark custom volume icon flag if SetFile is available
if command -v SetFile >/dev/null 2>&1; then
    SetFile -a C "$MOUNT_POINT" || true
fi

# Style the Finder DMG window via AppleScript
osascript <<EOF
tell application "Finder"
    tell disk "$APP_NAME"
        open
        delay 0.5
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {240, 180, 860, 588}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 96
        set text size of viewOptions to 12
        set background picture of viewOptions to file ".background:background.png"
        set position of item "$APP_NAME.app" of container window to {165, 195}
        set position of item "Applications" of container window to {455, 195}
        update without registering applications
        delay 1
        set the bounds of container window to {240, 180, 860, 588}
        close
        open
        delay 1
        set the bounds of container window to {240, 180, 860, 588}
        delay 1
        close
    end tell
end tell
EOF

sync
sleep 1
hdiutil detach "$DEVICE" -quiet || hdiutil detach "$MOUNT_POINT" -force

# Compress to final read-only UDZO DMG
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$FINAL_DMG"
rm -rf "$STAGE_DIR" "$RW_DMG"

echo "Built DMG installer: $FINAL_DMG"
ls -lh "$FINAL_DMG"
