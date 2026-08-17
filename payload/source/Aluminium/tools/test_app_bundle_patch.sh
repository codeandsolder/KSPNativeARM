#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/old.app/Contents/MacOS" "$TMP/new.app/Contents/MacOS" "$TMP/new.app/empty"
printf 'old binary\n' > "$TMP/old.app/Contents/MacOS/KSP"
printf 'new binary\n' > "$TMP/new.app/Contents/MacOS/KSP"
printf 'same\n' > "$TMP/old.app/same.txt"
cp "$TMP/old.app/same.txt" "$TMP/new.app/same.txt"
printf 'removed\n' > "$TMP/old.app/removed.txt"
printf 'added\n' > "$TMP/new.app/added.txt"
ln -s added.txt "$TMP/new.app/link"
chmod 755 "$TMP/new.app/Contents/MacOS/KSP"

python3 "$ROOT/tools/app_bundle_patch.py" --no-bsdiff \
    "$TMP/old.app" "$TMP/new.app" "$TMP/patch"
sh "$TMP/patch/apply.sh" "$TMP/old.app" "$TMP/patched.app"

cmp "$TMP/new.app/Contents/MacOS/KSP" "$TMP/patched.app/Contents/MacOS/KSP"
cmp "$TMP/new.app/same.txt" "$TMP/patched.app/same.txt"
cmp "$TMP/new.app/added.txt" "$TMP/patched.app/added.txt"
test "$(readlink "$TMP/patched.app/link")" = added.txt
test "$(stat -f '%Lp' "$TMP/patched.app/Contents/MacOS/KSP")" = 755
test ! -e "$TMP/patched.app/removed.txt"
echo "app bundle patch self-test: ok"
