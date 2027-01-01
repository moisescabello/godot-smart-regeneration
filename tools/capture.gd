extends SceneTree

func _init() -> void:
	capture.call_deferred()

func capture() -> void:
	var road := OS.get_environment("SMART_ROAD")
	var scene: Node3D = load("res://examples/street.tscn" if road.is_empty() else "res://examples/road.tscn").instantiate()
	if not road.is_empty():
		var lamp := scene.get_node("lamp_05") as Node3D
		lamp.position.z += 2
		if road == "Bend":
			var api = preload("../addons/smart_regeneration/scene/regeneration.gd")
			var proposal := preload("../examples/road.gd").new().propose("Bend")
			assert(api.apply(api.plan(scene, proposal)) == "")
	root.add_child(scene)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	quit(pic.save_png(OS.get_environment("SMART_IMAGE")))
