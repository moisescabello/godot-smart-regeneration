extends SceneTree

func _init() -> void:
	var scene := Node3D.new()
	var proposal := {"provider":"clean", "items":[{"id":"flag", "type":"Node3D", "fields":{"visible":false}}]}
	var api = load("res://addons/smart_regeneration/scene/regeneration.gd")
	if api.apply(api.plan(scene, proposal)) != "" or not scene.has_node("flag") or scene.get_node("flag").visible:
		quit(1)
		return
	scene.free()
	print("INSTALL OK")
	quit()
