#!/usr/bin/env bash
# Fetches the third-party assets the game needs at build time.
# Assets are not stored in git; every URL is public and pinned.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODELS="$ROOT/godot/assets/models"
FONTS="$ROOT/godot/assets/fonts"
mkdir -p "$MODELS" "$FONTS"

fetch() {
  local url="$1" out="$2" min="$3"
  if [ -s "$out" ] && [ "$(stat -c%s "$out")" -ge "$min" ]; then
    return 0
  fi
  echo "Fetching $(basename "$out")"
  curl -fsSL --retry 4 --retry-delay 2 -o "$out.part" "$url"
  local size
  size="$(stat -c%s "$out.part")"
  if [ "$size" -lt "$min" ]; then
    echo "ERROR: $(basename "$out") is only $size bytes (expected >= $min)" >&2
    rm -f "$out.part"
    exit 1
  fi
  mv "$out.part" "$out"
}

HF="https://huggingface.co/datasets/codepawl/quaternius-glb/resolve/main/engine"
for kit in \
  "animatedmen__Smooth_Male_Suit" \
  "animatedmen__Smooth_Male_Shirt" \
  "animatedmen__Smooth_Male_Casual" \
  "animatedmen__Smooth_Male_LongSleeve" \
  "animatedwomen__Smooth_Female_Dress" \
  "animatedwomen__Smooth_Female_Casual" \
  "animatedwomen__Smooth_Female_TankTop" \
  "animatedwomen__Smooth_Female_Alternative"; do
  name="${kit#*__}"
  fetch "$HF/$kit/$kit.glb" "$MODELS/$name.glb" 400000
done

FS="https://cdn.jsdelivr.net/npm/@fontsource"
fetch "$FS/barlow-condensed@5.0.0/files/barlow-condensed-latin-500-normal.woff2" "$FONTS/BarlowCondensed-500-normal.woff2" 4000
fetch "$FS/barlow-condensed@5.0.0/files/barlow-condensed-latin-600-normal.woff2" "$FONTS/BarlowCondensed-600-normal.woff2" 4000
fetch "$FS/barlow-condensed@5.0.0/files/barlow-condensed-latin-700-normal.woff2" "$FONTS/BarlowCondensed-700-normal.woff2" 4000
fetch "$FS/inter@5.0.0/files/inter-latin-400-normal.woff2" "$FONTS/Inter-400-normal.woff2" 4000
fetch "$FS/inter@5.0.0/files/inter-latin-500-normal.woff2" "$FONTS/Inter-500-normal.woff2" 4000
fetch "$FS/inter@5.0.0/files/inter-latin-600-normal.woff2" "$FONTS/Inter-600-normal.woff2" 4000
fetch "$FS/special-elite@5.0.0/files/special-elite-latin-400-normal.woff2" "$FONTS/SpecialElite-400-normal.woff2" 4000
fetch "$FS/caveat@5.0.0/files/caveat-latin-500-normal.woff2" "$FONTS/Caveat-500-normal.woff2" 4000
fetch "$FS/caveat@5.0.0/files/caveat-latin-700-normal.woff2" "$FONTS/Caveat-700-normal.woff2" 4000

echo "Assets ready: $(ls "$MODELS" | grep -c '\.glb$') models, $(ls "$FONTS" | grep -c '\.woff2$') fonts"
ls -l "$MODELS" "$FONTS"
