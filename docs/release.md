# Godot Smart Regeneration v0.2.0

Relative anchors for Godot 4.8 stable. A generator can now supply a rigid Transform3D per item. Move a lamp by hand and its offset follows the road through translations and turns. Review the final position, reset individual local axes and undo or redo the whole regeneration.

Open `examples/road.tscn`, change the orange lamp’s Position Z from 6 to 8, preview Bend and apply. The offset survives saving, reopening and repeated regeneration. Ordinary providers keep their existing storage format. Anchored scenes require v0.2.0 or later for regeneration.

This preview supports direct Node3D and MeshInstance3D children and one provider per scene. It records renames through stable IDs, protects edits that converge with the generator and remembers manual deletions. The road, street and posts demos are in the source repository. See the [provider guide](providers.md) for limitations and recovery.

## Release files

- `godot-smart-regeneration-v0.2.0.zip` installs under `addons/smart_regeneration/`.
- `godot-smart-regeneration-v0.2.0.zip.sha256` contains the SHA-256 digest. Verify from the download directory with `shasum -a 256 -c godot-smart-regeneration-v0.2.0.zip.sha256`.

## Maintainer checklist

1. Confirm license, attribution, version and public contents. Run [verification](../CONTRIBUTING.md) from a clean checkout and review the editor walkthrough.
2. Check the GitHub Actions run on the intended commit. Download its artifact or use the exact locally verified pair. Keep the checksum with the matching ZIP.
3. Tag that commit as `v0.2.0`, create a GitHub pre-release and attach both files. The workflow only builds artifacts. Publication is manual.
