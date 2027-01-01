#!/usr/bin/env bash
# All generated projects and editor metadata stay under the temporary directory.
set -euo pipefail
export GODOT="${GODOT:-godot}"
work=$(mktemp -d "${TMPDIR:-/tmp}/smart-regen.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" XDG_CACHE_HOME="$work/cache" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data"
mkdir -p "$HOME" "$work/project" "$work/empty" "$work/runtime"
cp -R project.godot addons examples tests tools "$work/project/"
run_checked() {
    local expected="$1"
    shift
    "$@" 2>&1 | tee "$work/output.log"
    grep -Fq "$expected" "$work/output.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$work/output.log"; then exit 1; fi
}
(
    cd "$work/project"
    run_checked 'Godot Engine' "$GODOT" --headless --editor --import
    run_checked 'checks, 0 failures' "$GODOT" --headless -s tests/run.gd
    touch .disposable-smart-test
    run_checked 'EDITOR TESTS 0 failures' bash tools/test-editor.sh
)
python3 -B tools/package.py
unzip -q dist/godot-smart-regeneration-v0.2.0.zip -d "$work/empty"
cat > "$work/empty/project.godot" <<'CFG'
config_version=5
[editor_plugins]
enabled=PackedStringArray("res://addons/smart_regeneration/plugin.cfg")
CFG
cp tests/installed.gd "$work/empty/"
run_checked 'Godot Engine' "$GODOT" --headless --path "$work/empty" --editor --import
run_checked 'INSTALL OK' "$GODOT" --headless --path "$work/empty" -s installed.gd
cp -R examples "$work/runtime/"
echo 'config_version=5' > "$work/runtime/project.godot"
for demo in street posts road; do
    run_checked 'Godot Engine' "$GODOT" --headless --path "$work/runtime" --quit-after 3 "res://examples/$demo.tscn"
done
echo 'Verified all three scenes without the addon.'
