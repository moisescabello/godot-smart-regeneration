# Godot Smart Regeneration v0.1.0

First preview for Godot 4.8 stable. Regenerate local 3D scenes from a GDScript provider, compare each changed field with its previous and proposed values, and apply the result in one undoable action.

This preview supports direct Node3D and MeshInstance3D children and one provider per scene. It records renames through stable IDs, protects edits that converge with the generator and remembers manual deletions. The street and posts demos are in the source repository. See the [provider guide](providers.md) for limitations and recovery.

## Release files

- `godot-smart-regeneration-v0.1.0.zip` installs under `addons/smart_regeneration/`.
- `godot-smart-regeneration-v0.1.0.zip.sha256` contains the SHA-256 digest. Verify from the download directory with `shasum -a 256 -c godot-smart-regeneration-v0.1.0.zip.sha256`.

## Maintainer checklist

1. Confirm license, attribution, version and public contents. Run [verification](../CONTRIBUTING.md) from a clean checkout and review the editor walkthrough.
2. Check the GitHub Actions run on the intended commit. Download its artifact or use the exact locally verified pair. Keep the checksum with the matching ZIP.
3. Tag that commit as `v0.1.0`, create a GitHub pre-release and attach both files. The workflow only builds artifacts. Publication is manual.
