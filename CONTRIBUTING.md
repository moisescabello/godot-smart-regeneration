# Contributing

Use Godot 4.8 stable. Keep the merge engine independent of the scene tree and the scene adapter independent of the editor UI. Add a minimal regression test for any change to conflict resolution, identity or persistence. Use original examples that can run offline.

## Verify the release

From the repository root on Linux or macOS with Bash, Python 3, unzip and the Godot editor binary available, run

```sh
GODOT=/path/to/godot bash tools/verify.sh
```

The script uses a disposable copy under the system temporary directory or `TMPDIR`. It imports the project, runs merge and persistence tests, drives the editor dock, checks undo and redo, builds the ZIP, installs it in an empty project and opens all three scenes with the addon absent. Results include timings for **initial creation** of 100 and 1,000 plain nodes. They exclude editor rendering and are not a benchmark for arbitrary levels.

For a quick check run `godot --headless -s tests/run.gd` after importing the project. Run `python3 tools/package.py` to build just the allowlisted ZIP and SHA-256 file in `dist/`. Commit Godot UID files alongside their scripts.

For visual QA, use the [README walkthrough](README.md) with the editor open. Check that Cancel leaves the scene untouched, Strict blocks unresolved conflicts, and reopening an applied preset produces no pending writes. In the road demo, switch between Straight and Bend, reset one offset axis and undo the reset. The example builder in `tools/examples.gd` overwrites the example scenes. Run it only in a disposable copy.

Please report the Godot version, operating system, proposal and smallest reproducible scene. Remove private assets and paths before sharing.
