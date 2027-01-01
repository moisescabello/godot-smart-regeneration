@tool
extends RefCounted

# A lamp and its road tile share the same rigid frame. Their IDs stay stable.
func presets() -> Array:
	return ["Straight", "Bend"]

func point(x: float, bend: bool) -> Vector3:
	return Vector3(x, 0, 7.0 * sin(x / 12.0) if bend else 0.0)

func propose(preset: String) -> Dictionary:
	var bend := preset == "Bend"
	var items := []
	for i in 21:
		var x := 4.0 * (i - 10)
		var a := point(x - 2, bend)
		var b := point(x + 2, bend)
		var forward := (b - a).normalized()
		var frame := Transform3D(Basis(forward, Vector3.UP, forward.cross(Vector3.UP)), (a + b) / 2)
		if i % 2 == 0:
			items.append({"id": "lamp_%02d" % (i / 2), "type": "MeshInstance3D",
				"mesh": "res://examples/marker.tres" if i == 10 else "res://examples/lamp.tres",
				"anchor": frame,
				"fields": {"position": Vector3(0, 0, 6), "scale": Vector3(0.7, 0.8, 0.7)}})
		items.append({"id": "tile_%02d" % i, "type": "MeshInstance3D",
			"mesh": "res://examples/asphalt.tres", "fields": {
				"position": frame.origin, "rotation_degrees": frame.basis.get_euler() * (180.0 / PI),
				"scale": Vector3(a.distance_to(b) + 1.3, 0.22, 10)}})
	return {"provider":"road", "items":items}
