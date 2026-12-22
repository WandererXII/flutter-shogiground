#!/usr/bin/env bash
# gen-swift-xcassets.sh
#
# Generates the Xcode asset catalog used by the ShogigroundAssets Swift package
# from the canonical Flutter assets that live in this repo.
#
# Run this script whenever board textures or piece sets are added, removed, or
# updated, then commit the resulting changes in
#   swift/Sources/ShogigroundAssets/Assets.xcassets/
#
#   ./scripts/gen-swift-xcassets.sh
#
# Asset names (with "-" replaced by "_"):
#   assets/boards/<file>.webp                      -> board_<file>
#   assets/piece_sets/<variant>/<set>/<file>.webp  -> piece_<variant>_<set>_<file>

set -euo pipefail
shopt -s nullglob

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BOARDS_SRC="$REPO_ROOT/assets/boards"
PIECES_SRC="$REPO_ROOT/assets/piece_sets"
CATALOG="$REPO_ROOT/swift/Sources/ShogigroundAssets/Assets.xcassets"

# Wipe existing board_ and piece_ imagesets so removed assets don't linger.
mkdir -p "$CATALOG"
find "$CATALOG" -maxdepth 1 -type d \( -name "board_*.imageset" -o -name "piece_*.imageset" \) \
    -exec rm -rf {} +
printf '{\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n' > "$CATALOG/Contents.json"

# Writes the imageset named $1 with the image $2. There is one resolution per image.
imageset() {
    local dest="$CATALOG/${1//-/_}.imageset"
    local file="${2##*/}"
    mkdir "$dest"
    cp "$2" "$dest/$file"
    printf '{\n  "images" : [\n    { "filename" : "%s", "idiom" : "universal" }\n  ],\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n' \
        "$file" > "$dest/Contents.json"
}

board_count=0
for src in "$BOARDS_SRC"/*.webp; do
    name="${src##*/}"
    imageset "board_${name%.webp}" "$src"
    board_count=$((board_count + 1))
done
echo "  boards: $board_count imagesets written"

piece_count=0
for src in "$PIECES_SRC"/*/*/*.webp; do
    path="${src#"$PIECES_SRC"/}"
    path="${path%.webp}"
    imageset "piece_${path//\//_}" "$src"
    piece_count=$((piece_count + 1))
done
echo "  pieces: $piece_count imagesets written"
echo "Done. Commit the changes in swift/Sources/ShogigroundAssets/Assets.xcassets/"
