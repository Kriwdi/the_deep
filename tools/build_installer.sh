#!/usr/bin/env bash
# Exports DEEP for Windows and wraps it in two NSIS installers:
#   build/DEEP_Setup_<ver>.exe   full install: DEEP.exe + DEEP.pck + DEEP_assets.pck
#   build/DEEP_Update_<ver>.exe  game pack only (DEEP.pck), for an existing install
# Usage: tools/build_installer.sh [path/to/godot]   (needs makensis: apt-get install nsis; npx for the exe icon)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${1:-godot}"
VER=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
OUT=build/windows
rm -rf "$OUT"; mkdir -p "$OUT"
touch build/.gdignore
"$GODOT" --headless --path . --export-release "Windows Desktop" "$OUT/DEEP.exe"
"$GODOT" --headless --path . --export-pack "Windows Assets" "$OUT/DEEP_assets.pck"
for f in DEEP.exe DEEP.pck DEEP_assets.pck; do
	[ -s "$OUT/$f" ] || { echo "export failed: $f missing" >&2; exit 1; }
done
# The exe's own icon: Godot needs rcedit (a Windows tool) for this, so swap the
# icon group with resedit-cli (pure JS, via npx) where Node is available.
if command -v npx >/dev/null 2>&1; then
	if npx --yes resedit-cli@3 --in "$OUT/DEEP.exe" --out "$OUT/DEEP_icon.exe" --icon GODOT_ICON,assets/icon/deep.ico; then
		mv "$OUT/DEEP_icon.exe" "$OUT/DEEP.exe"
	else
		echo "warning: could not set the exe icon (shortcuts still use deep.ico)" >&2
	fi
fi
makensis -V2 -DVERSION="$VER" -DSRC="../$OUT" -DOUT="../build/DEEP_Setup_$VER.exe" installer/deep.nsi
makensis -V2 -DVERSION="$VER" -DSRC="../$OUT" -DOUT="../build/DEEP_Update_$VER.exe" -DUPDATE installer/deep.nsi
ls -la "build/DEEP_Setup_$VER.exe" "build/DEEP_Update_$VER.exe"
