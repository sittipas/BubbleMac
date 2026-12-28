#!/bin/zsh
set -eu
cd "${0:A:h}"
for suffix in app saver; do
  bundle="BubbleMac.$suffix"
  if [[ $suffix == app ]]; then
    bundle="Desktop/$bundle"
  fi
  dir="$bundle/Contents"
  mkdir -p "$dir/MacOS" "$dir/Resources"
  cp Assets/BubbleMac.icns "$dir/Resources/"
  sources=(main.swift Pop.swift Playback.swift)
  kind=APPL
  extra='<key>LSUIElement</key><true/>'
  flags=()
  if [[ $suffix == saver ]]; then
    sources=(Saver.swift)
    kind=BNDL
    extra='<key>NSPrincipalClass</key><string>BubbleMacSaverView</string>'
    flags=(-Xlinker -bundle)
  fi
  cat > "$dir/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.sittipas.BubbleMac.desktop.$suffix</string>
<key>CFBundleExecutable</key><string>BubbleMac</string>
<key>CFBundleName</key><string>BubbleMac</string>
<key>CFBundlePackageType</key><string>$kind</string>
<key>CFBundleIconFile</key><string>BubbleMac.icns</string>
<key>CFBundleVersion</key><string>4</string>
<key>CFBundleShortVersionString</key><string>1.2</string>
$extra
</dict></plist>
PLIST
  swiftc -swift-version 6 -module-cache-path /tmp/BubbleMacCache -O Bubbles.swift "${sources[@]}" "${flags[@]}" -o "$dir/MacOS/BubbleMac"
  codesign --force --sign - "$bundle"
  codesign --verify --strict "$bundle"
  touch "$bundle"
done
