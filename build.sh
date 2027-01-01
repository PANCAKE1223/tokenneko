#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
app="dist/tokenneko.app"
mkdir -p "$app/Contents/MacOS" build
python3 -m PyInstaller --clean --noconfirm --log-level WARN --onefile --specpath . --name PulseService --add-data 'src/pet.html:.' --add-data 'src/pulse.html:.' src/pulse.py
mv dist/PulseService "$app/Contents/MacOS/"
clang -O2 -framework QuartzCore -framework Cocoa -framework WebKit src/Pulse.m -o "$app/Contents/MacOS/tokenneko"
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
python3 src/sprites.py
cp build/*.svg "$app/Contents/Resources/"
cp assets/tokenneko.icns "$app/Contents/Resources/"
codesign --force --sign - "$app/Contents/MacOS/PulseService"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
ditto -c -k --keepParent --norsrc "$app" "dist/tokenneko-0.3.0-$(uname -m).zip"
