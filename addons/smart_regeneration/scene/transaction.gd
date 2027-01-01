@tool
extends RefCounted

const Merge = preload("../core/merge.gd")

# Record the inverse before each write. Commit the editor action only after
# verifying the live nodes. Undo uses native Node methods so it survives unload.
static func execute(root: Node, operations: Array, history: Variant) -> String:
	var done := []
	var error := ""
	for op in operations:
		var node: Node = op.node
		match op.action:
			"add":
				root.add_child(node)
				if node.get_parent() != root:
					error = "Could not parent " + op.id
					break
				node.owner = root
				done.append(op)
				if str(node.name) != op.id or node.owner != root:
					error = "Cannot create " + op.id
					break
			"remove":
				op.index = node.get_index()
				root.remove_child(node)
				done.append(op)
			"meta":
				node.set_meta(op.field, op.after)
				done.append(op)
			"set":
				node.set(op.field, op.after)
				done.append(op)
				if not Merge.same(node.get(op.field), op.after):
					error = "Godot rejected %s on %s" % [op.field, node.name]
					break
	if not error.is_empty():
		for i in range(done.size() - 1, -1, -1):
			_reverse(root, done[i])
		for op in operations:
			if op.action == "add":
				op.node.free()
		return error
	if history == null:
		for op in done:
			if op.action == "remove":
				op.node.free()
		return ""
	history.create_action("Regenerate scene", UndoRedo.MERGE_DISABLE, root)
	for op in done:
		match op.action:
			"add":
				history.add_do_method(root, "add_child", op.node)
				history.add_do_method(op.node, "set_owner", root)
				history.add_do_reference(op.node)
			"remove":
				history.add_do_method(root, "remove_child", op.node)
				history.add_undo_reference(op.node)
			"set":
				history.add_do_property(op.node, op.field, op.after)
			"meta":
				history.add_do_method(op.node, "set_meta", op.field, op.after)
	for i in range(done.size() - 1, -1, -1):
		_reverse(root, done[i], history)
	history.commit_action(false)
	return ""

static func _reverse(root: Node, op: Dictionary, history: Variant = null) -> void:
	var node: Node = op.node
	match op.action:
		"add":
			if history:
				history.add_undo_method(root, "remove_child", node)
			else:
				root.remove_child(node)
		"remove":
			if history:
				history.add_undo_method(root, "add_child", node)
				history.add_undo_method(node, "set_owner", root)
				history.add_undo_method(root, "move_child", node, op.index)
			else:
				root.add_child(node)
				node.owner = root
				root.move_child(node, op.index)
		"set":
			if history:
				history.add_undo_property(node, op.field, op.before)
			else:
				node.set(op.field, op.before)
		"meta":
			if history:
				history.add_undo_method(node, "set_meta", op.field, op.before)
			else:
				node.set_meta(op.field, op.before)
