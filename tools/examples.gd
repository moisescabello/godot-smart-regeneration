extends SceneTree

# Rebuild only the bundled example scenes in a disposable checkout.
const API = preload("../addons/smart_regeneration/scene/regeneration.gd")

func attach(scene: Node3D, parent: Node, child: Node, label: String) -> void:
	child.name = label
	parent.add_child(child, true)
	child.owner = scene

func box(scene: Node3D, parent: Node, pos: Vector3, size: Vector3, tint: String) -> void:
	var body := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color(tint)
	shape.material = surface
	body.mesh = shape
	body.position = pos
	attach(scene, parent, body, "Detail")

func build(id: String) -> void:
	var street := id == "street"
	var scene := Node3D.new()
	scene.name = id.capitalize()
	var factor := 0.035 if street else 0.15
	if id == "road":
		factor = 0.09
	scene.scale = Vector3.ONE * factor
	var path := "res://examples/" + id + ".gd"
	scene.set_meta("smart_provider", path)
	var provider = load(path).new()
	var stage := Node3D.new()
	attach(scene, scene, stage, "Backdrop")
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = (242 if street else 42) * factor
	if id == "road":
		camera.size = 62 * factor
	camera.current = true
	var center := Vector3.UP * (34 if street else 7)
	camera.position = center + (Vector3(144, 182, 306) if street else Vector3(18, 30, 74))
	if id == "road":
		center = Vector3.UP
		camera.position = Vector3(28, 88, 82)
	camera.transform = camera.transform.looking_at(center)
	attach(scene, stage, camera, "Overview")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54, -32, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 620 * factor
	attach(scene, stage, sun, "Sun")
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("152839")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6cde7")
	env.ambient_light_energy = 0.65
	sky.environment = env
	attach(scene, stage, sky, "Sky")
	if street:
		box(scene, stage, Vector3(0,-4,0), Vector3(192,6,180), "245060")
		box(scene, stage, Vector3(0,-1.2,0), Vector3(190,1,178), "354452")
		for x in [-69,-23,23,69]:
			for z in [-58,0,58]:
				box(scene, stage, Vector3(x,-0.5,z), Vector3(36,1,44), "c9cfbf")
				for dx in [-14,14]:
					var pos := Vector3(x+dx,0,z+15)
					box(scene, stage, pos+Vector3.UP*2, Vector3(1,4,1), "725648")
					box(scene, stage, pos+Vector3.UP*6, Vector3(5,6,5), "42ad85")
		for z in [-29,29]:
			for x in range(-90,94,12):
				box(scene, stage, Vector3(x,-0.6,z), Vector3(6,0.1,0.65), "ffd59c")
	elif id == "road":
		box(scene, stage, Vector3(0,-1,0), Vector3(90,2,38), "3d9587")
		box(scene, stage, Vector3(0,-2.5,0), Vector3(89,1,37), "254c59")
	else:
		box(scene, stage, Vector3(0,-1,0), Vector3(58,2,10), "94bdb9")
	stage.set_display_folded(true)
	var preview := API.plan(scene, provider.propose(provider.presets()[0]))
	var error := API.apply(preview)
	if not error.is_empty():
		printerr(error)
		quit(1)
		return
	var packed := PackedScene.new()
	assert(packed.pack(scene) == OK)
	assert(ResourceSaver.save(packed, "res://examples/" + id + ".tscn") == OK)
	scene.free()

func _init() -> void:
	for id in ["street", "posts", "road"]:
		build(id)
	quit()
