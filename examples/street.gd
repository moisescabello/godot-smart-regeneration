@tool
extends RefCounted

func presets() -> Array:
	return ["Street A", "Street B"]

func propose(preset: String) -> Dictionary:
	var revised := preset == "Street B"
	var items := []
	var heights := [40, 73, 52, 36, 54, 100, 46, 60, 26, 34, 30, 21]
	for i in heights.size():
		var id := "house_%02d" % (i + 2)
		var height: float = heights[i]
		var depth := 20.0
		if revised and id == "house_07":
			height = 120
			depth = 38
		elif revised and i in [1, 3, 10]:
			height += 18
		var point := Vector3((i % 4 - 1.5) * 46, 0, (floori(i / 4.0) - 1) * 58)
		items.append({"id": id, "type": "MeshInstance3D", "mesh": "res://examples/tower.tres",
			"fields": {"position": point, "scale": Vector3(24, height, depth)}})
	for i in (9 if revised else 8):
		items.append({"id": "lamp_%02d" % i, "type": "MeshInstance3D",
			"mesh": "res://examples/lamp.tres", "fields": {"position": Vector3(-84 + i * 21, 0, 37)}})
	return {"provider": "street", "items": items}
