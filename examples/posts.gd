@tool
extends RefCounted

func presets() -> Array:
	return ["Low", "Wave"]

func propose(preset: String) -> Dictionary:
	var items := []
	for i in 11:
		var height := 1.0 if preset == "Low" else 1.5 + cos(i * 0.9)
		items.append({"id": "post_%02d" % i, "type": "MeshInstance3D",
			"mesh": "res://examples/lamp.tres",
			"fields": {"position": Vector3((i - 5) * 5, 0, 0), "scale": Vector3(2, height, 2)}})
	return {"provider": "posts", "items": items}
