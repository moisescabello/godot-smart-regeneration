extends SceneTree

func _init() -> void:
	capture.call_deferred()

func capture() -> void:
	var scene: Node3D = load("res://examples/street.tscn").instantiate()
	root.add_child(scene)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	quit(pic.save_png(OS.get_environment("SMART_IMAGE")))
