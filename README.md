# Godot Smart Regeneration

**Regenerate a 3D scene without losing hand edits.** A Godot 4.8 editor plugin for procedural generators. Written in GDScript. MIT licensed.

![A small city block generated from the Street A preset](docs/street.png)

Imagine a building that was 100 units high. You stretch it to 142. A new generator preset wants a height of 120 and a depth of 38. Smart Regeneration flags the height for review and updates the depth independently. You can keep the building at 142, accept 120, or cancel the entire change.

![The Regenerate dock shows the previous height, the edit and the proposal side by side](docs/review.png)

## New in 0.2.0 · Relative anchors

Move a lamp two units away from a road. When the road bends, the lamp keeps those two extra units along the new roadside direction. Its rotation and scale are still independent.

| Straight | Bend |
| --- | --- |
| ![Orange lamp offset on a straight road](docs/straight.png) | ![The same lamp follows the curve](docs/bend.png) |

1. Open [road.tscn](examples/road.tscn) in Godot 4.8. The scene starts on **Straight**. Select the orange `lamp_05` and change **Transform → Position → Z** from **6** to **8**.
2. Open **Regenerate**, choose **Bend** and click **Preview changes**. The **Offset** row shows the +2 local edit. **Follow** previews the resulting position in scene-root coordinates.
3. Try **Reset axis** to see where the lamp would land without that edit. Choose **Keep offset** and **Apply**. Switch between presets, save, reopen or undo. The two-unit correction is applied once.

![Offset decision and final root-space position](docs/anchors.png)

See [the provider example](examples/road.gd) and [the coordinate contract](docs/providers.md#relative-anchors) to add this to your generator.

## Try it in the editor

1. Open this repository's `project.godot` in [Godot 4.8](https://godotengine.org/download/archive/4.8-stable/). Check **Project → Project Settings → Plugins → Smart Regeneration**.
2. Open [street.tscn](examples/street.tscn). It already contains Street A. Select `house_07`, unlink the scale axes in the Inspector and set **Scale Y** to **142**. Keep X at 24 and Z at 20.
3. Rename the building, delete `lamp_00` and add a local Node3D called `Bench`. Save and reopen the scene.
4. Open **Regenerate** in the bottom dock, select **Street B**, then **Preview changes**. The first row shows your height edit. Choose **Keep manual** under **Decision** and click **Apply**.
5. The renamed building now measures **24 × 142 × 38**. The bench stays, the deleted lamp stays gone and the new lamp appears. Undo and redo the change in one step.
6. Save, reopen and preview Street B again. Choose **Generated** on just the height to return control of that axis to the generator. The same choice on the deleted lamp restores it.

Try [posts.tscn](examples/posts.tscn) for a smaller example. Select **Wave** to change the heights. Run the current scene with F6 to see the camera view.

## Install in another project

Extract the release ZIP at the project root, or copy [addons/smart_regeneration](addons/smart_regeneration) into your project's `addons/` directory. Enable **Smart Regeneration** in **Project Settings → Plugins**. The ZIP contains only the plugin and license. The three examples live in the source repository.

Start with a saved scene with a local Node3D root. Save this script inside the project, open **Regenerate → Browse** and select it. Preview and apply **Near**, move the marker on X, then preview **Far**.

```gdscript
@tool
extends RefCounted

func presets() -> Array:
    return ["Near", "Far"]

func propose(preset: String) -> Dictionary:
    var z := 2.0 if preset == "Near" else 8.0
    return {"provider": "markers", "items": [{
        "id": "marker_01", "type": "Node3D",
        "fields": {"position": Vector3(0, 0, z)}
    }]}
```

The marker is an empty node. Select it in the scene tree to inspect its position. Its X edit survives and Z changes to 8. For visible geometry see the [posts provider](examples/posts.gd).

## What the plugin tracks

- Stable IDs survive renames. A deleted node stays deleted until you choose to restore it.
- Position, Euler rotation in degrees, scale and visibility are merged against the last proposal. Vector axes are independent.
- Edited nodes removed by the generator can become ordinary local nodes. Unmodified, unreferenced nodes can be removed.
- **Strict** requires an explicit decision on every conflict. Otherwise manual edits win by default.
- Preview reads the live scene. Apply checks it again and leaves saving to you. History travels with the scene as plain metadata.

**Scope of v0.2.0** — one provider per scene, direct local Node3D and MeshInstance3D children. The provider returns a complete list each time. Omitting an ID requests retirement. The plugin does not edit inherited scenes, nested instances, mesh contents, materials or arbitrary scripts. Existing scene files work with the plugin disabled.

Only use trusted editor scripts. Keep a versioned copy of your scenes, especially when using custom references. Read the [provider contract and recovery guide](docs/providers.md) before integrating a generator.

[Contributing and tests](CONTRIBUTING.md) · [Release notes](docs/release.md) · [MIT license](LICENSE)

## Trademark notice

Godot Smart Regeneration is an independent community project. It is not affiliated with or endorsed by the Godot Foundation. The GODOT® name is used under the [Godot Foundation’s permissive trademark license](https://godot.foundation/policies-and-procedures/trademark-policy/).
