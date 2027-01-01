@tool
extends RefCounted

const Anchor = preload("../core/anchor.gd")
const Merge = preload("../core/merge.gd")
const ID := &"_smart_regeneration_id"
const STATE := &"_smart_regeneration_state"
const FIELDS := ["position", "rotation_degrees", "scale", "visible"]

static func validate(item: Dictionary) -> String:
	if not item.get("id") is String or item.id.is_empty() or String(item.id).validate_node_name() != item.id or item.id.begins_with("@"):
		return "Use a stable ID that is a valid Godot node name."
	for key in item:
		if key not in ["type", "fields", "id", "mesh", "anchor"]:
			return "Unexpected item key: " + str(key)
	if item.get("type") not in ["Node3D", "MeshInstance3D"]:
		return "Unsupported node type for " + item.id
	if item.type == "MeshInstance3D":
		var path = item.get("mesh", "")
		if not path is String or not path.begins_with("res://") or not ResourceLoader.exists(path, "Mesh") or not load(path) is Mesh:
			return "Expected a project mesh resource for " + item.id
	elif item.has("mesh"):
		return "Only MeshInstance3D accepts a mesh."
	if not item.get("fields") is Dictionary:
		return "Missing fields for " + item.id
	for key in item.fields:
		var v = item.fields[key]
		if key not in FIELDS or (key == "visible" and not v is bool):
			return "Unsupported field or type: %s / %s" % [item.id, key]
		if key != "visible" and (not v is Vector3 or not v.is_finite()):
			return "Expected a finite Vector3 for %s / %s" % [item.id, key]
		if key == "scale" and minf(v.x, minf(v.y, v.z)) <= 0.0:
			return "Use positive scale on " + item.id
	if item.has("anchor") and not Anchor.valid(item):
		return "Expected position and a rigid, right-handed Transform3D anchor for " + item.id
	return ""

static func create(item: Dictionary) -> Node3D:
	var node := MeshInstance3D.new() if item.type == "MeshInstance3D" else Node3D.new()
	if node is MeshInstance3D:
		node.mesh = load(item.mesh)
	node.name = item.id
	node.set_meta(ID, item.id)
	for field in item.fields:
		node.set(field, Anchor.placed(item) if field == "position" and item.has("anchor") else item.fields[field])
	return node

static func fields(node: Node3D, spec: Dictionary) -> Dictionary:
	var result := {}
	for key in spec.fields:
		result[key] = node.get(key)
	return result

static func has_links(node: Node) -> bool:
	var links := node.get_incoming_connections()
	for sig in node.get_signal_list():
		links.append_array(node.get_signal_connection_list(sig.name))
	for connection in links:
		if connection.flags & Object.CONNECT_PERSIST:
			return true
	return false

static func clean(node: Node3D, spec: Dictionary) -> bool:
	if node.name != StringName(spec.id) or node.get_child_count() or node.get_groups() or has_links(node):
		return false
	if node.get_meta_list().size() != 1 or node.get_script() != null:
		return false
	var blank := create(spec)
	var identical := true
	for p in node.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and not Merge.same(node.get(p.name), blank.get(p.name)):
			identical = false
			break
	blank.free()
	return identical

# Index direct scene references once, even when retiring an entire generation.
static func references(root: Node) -> Dictionary:
	var targets := {}
	var queue := [root]
	while queue:
		var node: Node = queue.pop_back()
		queue.append_array(node.get_children())
		for p in node.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_NODE_PATH, TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]:
				_collect(node, node.get(p.name), targets, 0)
		if node is AnimationMixer:
			var anchor := node.get_node_or_null(node.root_node)
			if anchor:
				for name in node.get_animation_list():
					var animation: Animation = node.get_animation(name)
					for i in animation.get_track_count():
						_collect(anchor, animation.track_get_path(i), targets, 0)
	return targets

static func _collect(node: Node, v: Variant, targets: Dictionary, depth: int) -> void:
	if depth > 12:
		targets["uncertain"] = true
	elif v is Node:
		targets[v] = true
	elif v is NodePath and not v.is_empty():
		if v.is_absolute():
			targets["uncertain"] = true
		elif v.get_name_count() > 0:
			var target := node.get_node_or_null(NodePath(v.get_concatenated_names()))
			if target:
				targets[target] = true
	elif v is Array or v is Dictionary:
		for entry in v:
			_collect(node, entry, targets, depth + 1)
			if v is Dictionary:
				_collect(node, v[entry], targets, depth + 1)

# Capture live editor values, including unsaved edits. Never serialize executable objects.
static func fingerprint(root: Node) -> PackedByteArray:
	var snapshot := []
	var queue := [root]
	while queue:
		var node: Node = queue.pop_back()
		queue.append_array(node.get_children())
		var record := [node.get_instance_id(), node.name, node.get_index(), node.get_parent(),
			node.owner, node.get_groups(), node.scene_file_path, has_links(node)]
		for key in node.get_meta_list():
			record.append([key, node.get_meta(key)])
		for p in node.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE:
				record.append([p.name, node.get(p.name)])
		snapshot.append(record)
	return var_to_bytes(snapshot)
