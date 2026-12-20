#!/bin/bash
# Captures the six store screenshots from the app's screenshot mode
# (store-presence spec) into docs/store/screenshots/<slot>/.
#
#   tool/capture_screenshots.sh ios <simulator udid>    # iPhone 17 or 18 Pro Max (1320 x 2868): ios-6.9 and ios-6.5
#   tool/capture_screenshots.sh android <adb serial>    # 1080 x 1920: android
#
# The simulator or emulator must be running. Nothing is uploaded anywhere.
set -euo pipefail
cd "$(dirname "$0")/.."
export LANG=en_US.UTF-8

platform=$1
device=$2
adb=~/Library/Android/sdk/platform-tools/adb
names=(01-climb-to-the-roof 02-level-up-your-skills 03-jump-further 04-house-to-skyscraper 05-new-season 06-unlock-the-rocket)
log=$(mktemp)

if [[ $platform == android ]]; then
  slot=android
  "$adb" -s "$device" shell wm size 1080x1920
else
  slot=ios-6.9
fi
out=docs/store/screenshots/$slot
mkdir -p "$out"

flutter run -d "$device" --dart-define=SCREENSHOTS=true > "$log" 2>&1 &
run=$!
cleanup() {
  kill $run 2>/dev/null || true
  if [[ $platform == android ]]; then "$adb" -s "$device" shell wm size reset; fi
  rm -f "$log"
}
trap cleanup EXIT

taken=0
while (( taken < 6 )); do
  for n in 1 2 3 4 5 6; do
    file="$out/${names[n-1]}.png"
    if grep -q "SHOT $n ready" "$log" && [[ ! -e "$file.done" ]]; then
      if [[ $platform == android ]]; then
        "$adb" -s "$device" exec-out screencap -p > "$file"
      else
        xcrun simctl io "$device" screenshot "$file" > /dev/null 2>&1
      fi
      touch "$file.done"
      taken=$((taken + 1))
      echo "captured $file"
    fi
  done
  if ! kill -0 $run 2>/dev/null; then echo "flutter run stopped"; cat "$log"; exit 1; fi
  sleep 0.2
done
rm -f "$out"/*.done

if [[ $platform == ios ]]; then
  # 6.5": the 6.9" captures scaled to 1284 wide (1284 x 2790), 12 px cut
  # from the bottom (the home-indicator strip) to 1284 x 2778.
  small=docs/store/screenshots/ios-6.5
  mkdir -p "$small"
  for name in "${names[@]}"; do
    sips --resampleWidth 1284 "$out/$name.png" --out "$small/$name.png" > /dev/null
    sips --cropOffset 0 0 --cropToHeightWidth 2778 1284 "$small/$name.png" > /dev/null
  done
fi
sips -g pixelWidth -g pixelHeight docs/store/screenshots/*/*.png | grep -v "^ *$"
