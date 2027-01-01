@tool
extends RefCounted

const Nodes = preload("nodes.gd")
const Merge = preload("../core/merge.gd")
const Transaction = preload("transaction.gd")
const Anchor = preload("../core/anchor.gd")
const SCHEMA := 2

## Returns a read-only preview by convention. No nodes are added during planning.
static func plan(root: Node, proposal: Dictionary) -> Dictionary:
	if not is_instance_valid(root) or not root is Node3D:
		return {"error": "Open a local 3D scene."}
	if not root.scene_file_path.is_empty() and ResourceLoader.exists(root.scene_file_path):
		var scene := load(root.scene_file_path) as PackedScene
		if scene and scene.get_state().get_node_count() and scene.get_state().get_node_instance(0) != null:
			return {"error": "Inherited scenes are not supported."}
	if root.owner != null:
		return {"error": "Select the edited scene root, not an instance."}
	var result := _build(root, proposal, {})
	if not result.has("error"):
		result.root = root
		result.proposal = proposal.duplicate(true)
		result.stamp = Nodes.fingerprint(root)
	return result

## Empty string means success. Use an EditorUndoRedoManager for editor writes.
static func apply(preview: Dictionary, choices: Dictionary = {}, history: Variant = null,
		strict := false, latest: Variant = null) -> String:
	if preview.has("error") or not is_instance_valid(preview.get("root")):
		return "Preview again before applying."
	var root: Node = preview.root
	if latest != null and latest != preview.proposal:
		return "The generator changed. Preview again."
	if Nodes.fingerprint(root) != preview.stamp:
		return "The scene changed. Preview again."
	var allowed := {}
	for row in preview.rows:
		if row.kind in ["manual", "conflict", "deleted", "offset"]:
			allowed[row.key] = true
		if strict and row.kind == "conflict" and not choices.has(row.key):
			return "Resolve every conflict before applying."
	for key in choices:
		if not allowed.has(key) or choices[key] not in ["manual", "generated"]:
			return "Invalid resolution. Preview again."
	var next := _build(root, preview.proposal, choices)
	if next.has("error"):
		return next.error
	if next.ops.is_empty():
		return ""
	# No history entries should be made for a rejected or empty transaction.
	for op in next.ops:
		if op.action == "add":
			op.node = Nodes.create(op.spec)
	return Transaction.execute(root, next.ops, history)

static func _build(root: Node, proposal: Dictionary, choices: Dictionary) -> Dictionary:
	var provider = proposal.get("provider")
	if not provider is String or provider.is_empty() or not proposal.get("items") is Array:
		return {"error": "Expected a provider ID and an items array."}
	var initial := not root.has_meta(Nodes.STATE)
	var blank := {"version": 1, "provider": provider, "base": {}, "pins": {}, "deleted": {}}
	var old = root.get_meta(Nodes.STATE, blank)
	if not old is Dictionary or old.get("version") not in [1, SCHEMA] or old.get("provider") != provider:
		return {"error": "Incompatible history or provider. Use the original generator."}
	for key in ["base", "pins", "deleted"]:
		if not old.get(key) is Dictionary:
			return {"error": "Invalid history. Restore a saved scene."}
	for id in old.base:
		var spec = old.base[id]
		if not spec is Dictionary or not Nodes.validate(spec).is_empty() or spec.id != id:
			return {"error": "Invalid baseline for " + str(id)}
		if old.version == 1 and spec.has("anchor"):
			return {"error": "Invalid anchor history."}
	var remembered = old.get("offsets", {})
	if not remembered is Dictionary or (old.version == 1 and old.has("offsets")):
		return {"error": "Invalid offset history."}
	for id in remembered:
		if not old.base.has(id) or not old.base[id].has("anchor") or not remembered[id] is Vector3 or not remembered[id].is_finite():
			return {"error": "Invalid offset history for " + str(id)}
	for key in old.pins:
		if not key is String or not JSON.parse_string(key) is Array or old.pins[key] != true:
			return {"error": "Invalid protection record."}
	var incoming := {}
	for item in proposal.items:
		if not item is Dictionary:
			return {"error": "Each generated item must be a dictionary."}
		var issue := Nodes.validate(item)
		if not issue.is_empty():
			return {"error": issue}
		if incoming.has(item.id):
			return {"error": "Duplicate proposal ID: " + item.id}
		if old.base.has(item.id):
			var prev: Dictionary = old.base[item.id]
			if prev.has("anchor") != item.has("anchor"):
				return {"error": "Changing coordinate space requires a new ID: " + item.id}
			if prev.type != item.type or prev.get("mesh") != item.get("mesh") or not _same_keys(prev.fields, item.fields):
				return {"error": "Changing type, mesh or field set requires a new ID: " + item.id}
		incoming[item.id] = item.duplicate(true)
	var live := {}
	var names := {}
	for child in root.get_children():
		names[str(child.name)] = true
	for node in root.find_children("*", "", true, false):
		if not node.has_meta(Nodes.ID):
			continue
		var id = node.get_meta(Nodes.ID)
		if not id is String or not old.base.has(id) or live.has(id) or old.deleted.has(id):
			return {"error": "Unknown or duplicate managed ID: " + str(id)}
		if node.get_parent() != root or node.owner != root or node.scene_file_path or node.get_script() != null:
			return {"error": "Expected a local, unscripted child of the scene root: " + id}
		if node.get_class() != old.base[id].type:
			return {"error": "Incompatible node type: " + id}
		live[id] = node

	var offsets := {}
	var ops := []
	var merge := Merge.new()
	merge.pins = old.pins.duplicate(true)
	merge.choices = choices
	var deleted: Dictionary = old.deleted.duplicate()
	var references := {}
	if old.base.keys().any(func(id): return live.has(id) and not incoming.has(id)):
		references = Nodes.references(root)
	for id in old.base:
		if not live.has(id):
			deleted[id] = true
		if incoming.has(id):
			continue
		var protected := _clear_pins(merge.pins, id)
		if not live.has(id):
			continue
		var node: Node3D = live[id]
		if not protected and not remembered.has(id) and not references.has("uncertain") and not references.has(node) and Nodes.clean(node, old.base[id]):
			ops.append({"action": "remove", "node": node})
			merge.record([id], "remove", id, node.name, null)
		else:
			ops.append(_change("meta", node, Nodes.ID, id, null))
			merge.record([id], "detach", id, node.name, null)

	for id in incoming:
		var spec: Dictionary = incoming[id]
		if not live.has(id):
			if deleted.has(id) and choices.get(Merge.token([id])) != "generated":
				merge.record([id], "deleted", id, null, id)
				continue
			if names.has(id):
				return {"error": "A local node already uses the name " + id}
			deleted.erase(id)
			_clear_pins(merge.pins, id)
			ops.append({"action": "add", "id": id, "spec": spec})
			merge.record([id], "add", null, null, id)
			continue
		var node: Node3D = live[id]
		var current := Nodes.fields(node, spec)
		if current.has("scale") and current.scale[current.scale.min_axis_index()] <= 0.0:
			return {"error": "Reset negative or zero scale on " + id}
		var merged: Dictionary
		if spec.has("anchor"):
			merged = Anchor.fields(old.base[id], spec, current, remembered.get(id, Vector3.ZERO), offsets, merge)
		else:
			merged = merge.value([id], old.base[id].fields, current, spec.fields)
		for field in merged:
			if not Merge.same(merged[field], current[field]):
				ops.append(_change("set", node, field, current[field], merged[field]))
	if not merge.error.is_empty():
		return {"error": merge.error}
	var state := {"version": 1, "provider": provider, "base": incoming,
		"pins": merge.pins, "deleted": deleted}
	# Preserve the original storage format for projects that do not use anchors.
	if incoming.values().any(func(item): return item.has("anchor")):
		state.version = SCHEMA
		state.offsets = offsets
	if initial or not Merge.same(old, state):
		ops.append(_change("meta", root, Nodes.STATE, null if initial else old, state))
	return {"rows": merge.rows, "ops": ops}

static func _same_keys(a: Dictionary, b: Dictionary) -> bool:
	return a.size() == b.size() and b.has_all(a.keys())

static func _clear_pins(pins: Dictionary, id: String) -> bool:
	var found := false
	for key in pins.keys():
		var segments = JSON.parse_string(key)
		if segments is Array and not segments.is_empty() and segments[0] == id:
			pins.erase(key)
			found = true
	return found

static func _change(action: String, node: Node, field: StringName, before: Variant, after: Variant) -> Dictionary:
	return {"action": action, "node": node, "field": field, "before": before, "after": after}
