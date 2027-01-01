@tool
extends EditorPlugin

const PanelUI = preload("editor/review.gd")
var dock: EditorDock
var review: PanelUI

func _enter_tree() -> void:
	add_to_group("smart_regeneration_editor")
	dock = EditorDock.new()
	dock.title = "Regenerate"
	dock.layout_key = "SmartRegeneration"
	dock.default_slot = EditorDock.DOCK_SLOT_BOTTOM
	dock.available_layouts = EditorDock.DOCK_LAYOUT_HORIZONTAL | EditorDock.DOCK_LAYOUT_FLOATING
	dock.title_color = Color("71dcc1")
	review = PanelUI.new()
	dock.add_child(review)
	add_dock(dock)
	scene_changed.connect(review.bind_scene)
	review.bind_scene.call_deferred(EditorInterface.get_edited_scene_root())

func _exit_tree() -> void:
	scene_changed.disconnect(review.bind_scene)
	remove_dock(dock)
	dock.queue_free()
