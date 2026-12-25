#!/bin/zsh
# Construit mSIGNS.app (ou, avec DEV=1, « mSIGNS dev.app », identifiant fr.stephan.msigns.dev, données séparées),
# la signe (Developer ID, via sign_app.sh) puis l'installe dans ~/Applications/Applications Personnelles.
# NO_INSTALL=1 : ne pas installer ; NO_OPEN=1 : ne pas lancer.
set -euo pipefail
cd "$(dirname "$0")"
DEST="$HOME/Applications/Applications Personnelles"
if [ -n "${DEV:-}" ]; then NAME="mSIGNS dev"; else NAME="mSIGNS"; fi
APP="$NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -whole-module-optimization -swift-version 5 -parse-as-library -target arm64-apple-macos15 \
  -framework AppKit -framework SwiftUI -framework WebKit -framework Contacts -framework UniformTypeIdentifiers -framework ImageIO -framework CoreGraphics -framework CoreImage -framework CoreText -framework Security -framework Vision \
  -o "$APP/Contents/MacOS/mSIGNS" Sources/*.swift
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
[ -f assets/compile/Assets.car ] || ./assets/make_car.sh
cp assets/compile/Assets.car "$APP/Contents/Resources/"
if [ -d Resources/Fonts ]; then
  mkdir -p "$APP/Contents/Resources/Fonts"
  cp Resources/Fonts/*.ttf Resources/Fonts/OFL*.txt "$APP/Contents/Resources/Fonts/"
fi
cp Resources/Info.plist "$APP/Contents/Info.plist"
for l in fr en es it; do
  mkdir -p "$APP/Contents/Resources/$l.lproj"
  cp "Resources/$l.lproj/InfoPlist.strings" "$APP/Contents/Resources/$l.lproj/InfoPlist.strings"
done
if [ -n "${DEV:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier fr.stephan.msigns.dev" "$APP/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName mSIGNS dev" "$APP/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleName mSIGNS dev" "$APP/Contents/Info.plist"
fi
SIGN="/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh"
if [ -x "$SIGN" ]; then "$SIGN" "$APP"; else codesign --force --deep -s - "$APP"; fi
if [ -z "${NO_INSTALL:-}" ] && [ -z "${DEV:-}" ]; then
  mkdir -p "$DEST"
  pkill -x mSIGNS 2>/dev/null || true
  rm -rf "$DEST/$APP"
  cp -R "$APP" "$DEST/$APP"
  echo "Installée : $DEST/$APP"
fi
echo "OK : $APP"
