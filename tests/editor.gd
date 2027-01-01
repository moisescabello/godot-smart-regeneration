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

func road_controls() -> void:
	EditorInterface.open_scene_from_path("res://examples/road.tscn")
	await wait_frames(20)
	var scene := EditorInterface.get_edited_scene_root()
	var plugin = get_tree().get_first_node_in_group("smart_regeneration_editor")
	var ui = plugin.review
	if not scene.has_node("lamp_05") or not ui.provider or ui.presets.get_item_text(1) != "Bend":
		check(false, "load anchors provider")
		return
	plugin.dock.make_visible()
	var lamp: Node3D = scene.get_node("lamp_05")
	lamp.position.z += 2
	var original := lamp.position
	ui.presets.select(1)
	ui.show_plan()
	var item: TreeItem = ui.review.get_root().get_first_child()
	check(item.get_metadata(1) == "offset", "panel shows an offset first")
	var follow := item.get_next()
	check(follow.get_metadata(1) == "follow", "panel shows destination")
	var destination := follow.get_tooltip_text(4)
	if OS.get_environment("SMART_SCREEN"):
		await wait_frames(12)
		RenderingServer.force_draw(false, 1.0 / 60.0)
		var image := EditorInterface.get_base_control().get_viewport().get_texture().get_image()
		image.get_region(Rect2i(ui.get_global_rect())).save_png(OS.get_environment("SMART_SCREEN") + ".anchor.png")
	item.set_range(5, 1)
	ui.resolve(item, 2)
	check(follow.get_tooltip_text(4) != destination and lamp.position == original, "reset updates preview only")
	item.set_range(5, 0)
	ui.resolve(item, 0)
	check(follow.get_tooltip_text(4) == destination, "restoring decision updates preview")
	ui.apply_plan()
	check(str(lamp.position) == destination, "apply follows preview")
	var manager := EditorInterface.get_editor_undo_redo()
	var history := manager.get_history_undo_redo(manager.get_object_history_id(scene))
	history.undo()
	check(lamp.position == original and scene.get_meta("_smart_regeneration_state").offsets.is_empty(), "undo anchor change")
	history.redo()
	check(str(lamp.position) == destination and scene.get_meta("_smart_regeneration_state").offsets.lamp_05 == Vector3(0,0,2), "redo anchor change")
	ui.show_plan()
	item = ui.review.get_root().get_first_child()
	ui.resolve(item, 2)
	check(not ui.apply_button.disabled, "axis reset enables apply")
	ui.apply_plan()
	check(is_equal_approx(lamp.position.length(), 6.0), "reset returns to six units")
	history.undo()
	check(str(lamp.position) == destination, "undo axis reset")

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
		RenderingServer.force_draw(false, 1.0 / 60.0)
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
	await road_controls()
	print("EDITOR TESTS ", failed, " failures")
	get_tree().quit(1 if failed else 0)
