extends SceneTree

func _init() -> void:
	var scene := Node3D.new()
	var proposal := {"provider":"clean", "items":[{"id":"flag", "type":"Node3D", "anchor":Transform3D(Basis.IDENTITY, Vector3.RIGHT), "fields":{"visible":false, "position":Vector3.UP}}]}
	var api = load("res://addons/smart_regeneration/scene/regeneration.gd")
	if api.apply(api.plan(scene, proposal)) != "" or not scene.has_node("flag") or scene.get_node("flag").visible:
		quit(1)
		return
	var flag := scene.get_node("flag") as Node3D
	flag.position.z += 2
	proposal.items[0].anchor.origin.x = 7
	if api.apply(api.plan(scene, proposal)) != "" or flag.position != Vector3(7, 1, 2):
		quit(1)
		return
	scene.free()
	print("INSTALL OK")
	quit()
