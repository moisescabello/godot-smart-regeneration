# Provider contract

A provider is a trusted `@tool` GDScript extending `RefCounted`, with a zero-argument constructor, a nonempty `presets()` list of unique strings and a `propose(preset)` function. Choose it with **Browse**. To select it automatically when opening the scene, give the root a string metadata field named `smart_provider` containing the script's `res://` path. This loads editor code when the scene opens.

## Proposal

Return a Dictionary with a stable string `provider` and an Array of `items`. Emit the entire desired population, including unchanged items. The same preset must produce the same result each time. Use an explicit seed for randomness. The editor calls the provider for both preview and apply. It must leave the scene, resources and files untouched.

| Item key | Accepted value |
| --- | --- |
| `id` | Unique string that is also a valid initial node name. Keep it across revisions and preset changes. |
| `type` | `Node3D` or `MeshInstance3D`. |
| `mesh` | Required for MeshInstance3D only. Supply a local `res://` path to an existing Mesh resource. |
| `fields` | Dictionary of owned properties. Use finite Vector3 values for `position`, `rotation_degrees` or strictly positive `scale`. Use a bool for `visible`. |

For a given ID, keep its type, mesh path and field set stable. Give a genuinely new object a new ID. The generator controls local coordinates. Changing the parent transform affects every child normally. Prefer canonical Euler angles that round-trip through Godot's transform serialization. The comparison uses floating point tolerances. It does not resolve equivalent Euler representations or shear.

The example [street generator](../examples/street.gd) uses the Y and Z scale components for height and depth. Its shader places the box base on the pavement. That convention belongs to the example.

## Integrating another editor tool

```gdscript
const Regen = preload("res://addons/smart_regeneration/scene/regeneration.gd")

func review(root: Node3D, provider: RefCounted, preset: String) -> Dictionary:
    return Regen.plan(root, provider.propose(preset))

func accept(plan: Dictionary, choices: Dictionary, latest: Dictionary) -> String:
    if plan.has("error"):
        return plan.error
    if plan.root != EditorInterface.get_edited_scene_root():
        return "Reopen the original scene and preview again."
    return Regen.apply(plan, choices, EditorInterface.get_editor_undo_redo(), true, latest)
```

Treat the plan as read-only. Check `plan.has("error")` first. Each row has a path array, opaque key, kind, previous proposal (`base`), current scene value (`current`) and new value (`proposed`). Pass a dictionary keyed by `row.key` with values `"manual"` or `"generated"` for manual, deleted or conflict rows. Recompute the proposal for `latest` immediately before applying. An empty return string indicates success. A stale plan must be discarded.

The third argument supplies the editor undo history. Omitting it is intended for standalone scene generation and tests, where removal frees nodes immediately. Neither mode saves the scene automatically. See [the editor integration](../addons/smart_regeneration/editor/review.gd) for a full example.

## Decisions and persistence

| Row | Meaning |
| --- | --- |
| Update | The field was untouched. The new proposal wins. |
| Manual | Keep the local edit, or choose Generated to reset it. |
| Conflict | Both sides changed the same component differently. Strict mode blocks unresolved conflicts. |
| Add | A new ID creates a direct child owned by the scene root. |
| Deleted | A missing managed child stays absent. Generated recreates it if its name is free. |
| Remove | The provider retired an untouched child. |
| Keep as local | The provider retired a customized or referenced child. Its tracking ID is removed. |

The root's `_smart_regeneration_state` stores schema version 1, provider ID, the previous proposal, protected paths and remembered deletions. The child marker is `_smart_regeneration_id`. If an artist changes a value to 150 and the next proposal also happens to be 150, the plugin remembers the edit. A later proposal of 200 still requires a decision. A field that was never different from its previous proposal cannot be inferred as a deliberate edit.

## Recovery and limits

- **Preview changed** — regenerate the preview after editing the scene or changing the preset. Cancel discards the preview only.
- **Duplicate marker** — undo the duplicate operation or remove the tracking metadata from the manual copy. Renaming a copy leaves its ID intact. Move a managed node back under the root before regenerating.
- **Name collision** — rename the local node or choose a distinct ID. A local object is never adopted based on its name.
- **Unknown provider or schema** — reopen the matching provider or restore the complete scene from version control. Removing only the root record leaves orphan IDs.
- **Retirement** — the plugin checks local properties, groups, persistent connections, children, metadata, direct node references, relative NodePaths and animation tracks. Code-built paths, string references, links in arbitrary resources and consumers outside the scene cannot be inferred. Add explicit metadata to an important node before retiring it to keep it local.
- **Shared assets** — updates to materials and mesh contents belong to their resource files. The plugin cannot undo edits in those files. Review them separately.
- **Uninstall** — disable the plugin and remove its addon directory. The generated nodes, metadata and mesh references remain in the scene. Keep the provider and assets if you plan to regenerate later.
