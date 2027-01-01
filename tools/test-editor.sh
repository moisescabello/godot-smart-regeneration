#!/usr/bin/env bash
# Run only inside a disposable copy. The harness changes the open scene.
set -euo pipefail
: "${GODOT:=godot}"
test -f .disposable-smart-test || { echo "Use a disposable checkout with .disposable-smart-test"; exit 1; }
mkdir -p addons/test_runner
cp tests/editor.gd addons/test_runner/runner.gd
cat > addons/test_runner/plugin.cfg <<'CFG'
[plugin]
name="Test runner"
description="Run editor tests"
author="Smart Regeneration contributors"
version="1"
script="runner.gd"
CFG
python3 -B -c 'from pathlib import Path
p = Path("project.godot")
s = p.read_text()
if "test_runner/plugin.cfg" not in s:
    p.write_text(s.replace("regeneration/plugin.cfg\"", "regeneration/plugin.cfg\", \"res://addons/test_runner/plugin.cfg\""))'
flags=(--headless)
if [[ -n "${SMART_SCREEN:-}" ]]; then flags=(--resolution 1460x950); fi
"$GODOT" "${flags[@]}" --editor --path . res://examples/street.tscn --quit-after 320
