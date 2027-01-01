@tool
extends EditorPlugin

# Enabled only by the disposable editor-test harness.
var failed := 0

func _enter_tree() -> void:
	exercise.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL editor ", label)

func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func exercise() -> void:
	await wait_frames(40)
	var plugin = get_tree().get_first_node_in_group("smart_regeneration_editor")
	var scene := EditorInterface.get_edited_scene_root()
	if not plugin or not scene or not scene.has_node("house_07"):
		printerr("FAIL editor setup")
		get_tree().quit(1)
		return
	var ui = plugin.review
	plugin.dock.make_visible()
	var house: Node3D = scene.get_node("house_07")
	house.scale.y = 142
	house.name = "Renamed"
	scene.get_node("lamp_00").free()
	var bench := Node3D.new()
	bench.name = "Bench"
	scene.add_child(bench)
	bench.owner = scene
	ui.presets.select(1)
	ui.show_plan()
	if ui.preview.get("rows", []).size() < 5:
		printerr("FAIL editor preset B ", ui.status.text)
		get_tree().quit(1)
		return
	ui.strict.button_pressed = true
	ui.apply_plan()
	check(house.scale.z == 20 and not scene.has_node("lamp_08"), "strict")
	var item: TreeItem = ui.review.get_root().get_first_child()
	check(item.get_text(1) == "Conflict", "conflict first")
	item.set_range(5, 1)
	ui.resolve(item, 1)
	if OS.get_environment("SMART_SCREEN"):
		await wait_frames(18)
		await RenderingServer.frame_post_draw
		var image := EditorInterface.get_base_control().get_viewport().get_texture().get_image()
		image.get_region(Rect2i(ui.get_global_rect())).save_png(OS.get_environment("SMART_SCREEN"))
		image.save_png(OS.get_environment("SMART_SCREEN") + ".full.png")
	ui.apply_plan()
	check(scene.has_node("lamp_08") and house.scale == Vector3(24,142,38), "apply " + ui.status.text)
	var manager := EditorInterface.get_editor_undo_redo()
	var history := manager.get_history_undo_redo(manager.get_object_history_id(scene))
	if history.has_undo():
		history.undo()
		check(house.scale.z == 20 and not scene.has_node("lamp_08"), "undo")
		history.redo()
		check(house.scale.z == 38 and scene.get_node("lamp_08").owner == scene, "redo")
	else:
		check(false, "undo exists")
	ui.show_plan()
	check(ui.preview.get("ops", [1]).is_empty(), "idempotence")
	var prior := history.get_version()
	ui.apply_plan()
	check(prior == history.get_version(), "empty apply leaves history alone")
	ui.show_plan()
	house.position.y += 1
	ui.apply_plan()
	check(ui.status.text.contains("changed"), "stale preview rejected in editor")
	house.position.y -= 1
	var save_path := scene.scene_file_path
	if DisplayServer.get_name() == "headless":
		# EditorInterface.save_scene() requests a thumbnail from the dummy renderer.
		save_path = "user://editor_cycle.tscn"
		var packed := PackedScene.new()
		check(packed.pack(scene) == OK and ResourceSaver.save(packed, save_path) == OK, "headless save")
	else:
		check(EditorInterface.save_scene() == OK, "editor save")
	var saved: PackedScene = ResourceLoader.load(save_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
	var reopened := saved.instantiate()
	check(reopened.get_node("Renamed").scale == Vector3(24,142,38), "saved edit")
	check(reopened.has_node("Bench") and not reopened.has_node("lamp_00"), "saved deletion")
	check(ui.EngineAPI.plan(reopened, ui._proposal()).ops.is_empty(), "reopened scene stable")
	reopened.free()
	ui.strict.button_pressed = false
	ui.presets.select(0)
	ui.show_plan()
	ui.apply_plan()
	check(not scene.has_node("lamp_08"), "remove generated")
	history.undo()
	check(scene.has_node("lamp_08") and scene.get_node("lamp_08").owner == scene, "undo removal")
	history.redo()
	check(not scene.has_node("lamp_08"), "redo removal")
	EditorInterface.set_plugin_enabled("smart_regeneration", false)
	await wait_frames(4)
	EditorInterface.set_plugin_enabled("smart_regeneration", true)
	await wait_frames(6)
	check(get_tree().get_nodes_in_group("smart_regeneration_editor").size() == 1, "one panel")
	print("EDITOR TESTS ", failed, " failures")
	get_tree().quit(1 if failed else 0)
