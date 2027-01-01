@tool
extends RefCounted

## A rigid frame maps generator coordinates into the edited root's space.
## Only position follows the frame. Orientation and scale remain independent.
const Merge = preload("merge.gd")
const AXES := ["x", "y", "z"]

static func valid(item: Dictionary) -> bool:
	if not item.get("anchor") is Transform3D or not item.fields.has("position"):
		return false
	var frame: Transform3D = item.anchor
	return frame.is_finite() and (frame.basis.transposed() * frame.basis).is_equal_approx(Basis.IDENTITY) \
		and is_equal_approx(frame.basis.determinant(), 1.0) and placed(item).is_finite()

static func placed(item: Dictionary, offset := Vector3.ZERO) -> Vector3:
	return item.anchor * (item.fields.position + offset)

static func resolve(previous: Dictionary, incoming: Dictionary, actual: Vector3,
		remembered: Vector3, offsets: Dictionary, merge: Merge) -> Vector3:
	var id: String = incoming.id
	var offset := remembered
	# Reuse the exact local edit until the artist moves the node. Reprojecting
	# the same point on every pass introduces drift on rotating frames.
	if not Merge.same(placed(previous, remembered), actual):
		var frame: Transform3D = previous.anchor
		offset = frame.basis.transposed() * (actual - placed(previous))
	for i in 3:
		var path := [id, "offset", AXES[i]]
		if absf(offset[i]) < 0.00001 or merge.choices.get(Merge.token(path)) == "generated":
			offset[i] = 0.0
		elif offset[i] != 0.0:
			merge.record(path, "offset", remembered[i], offset[i], 0.0)
	var result := placed(incoming, offset)
	if not result.is_finite() or not offset.is_finite():
		merge.error = "Invalid anchored position on " + id
		return actual
	if offset != Vector3.ZERO:
		offsets[id] = offset
	if not Merge.same(actual, result) or offset != Vector3.ZERO or not Merge.same(previous.anchor, incoming.anchor):
		merge.record([id, "position"], "follow", placed(previous), actual, result)
	return result

static func fields(previous: Dictionary, incoming: Dictionary, current: Dictionary,
		remembered: Vector3, offsets: Dictionary, merge: Merge) -> Dictionary:
	var before: Dictionary = previous.fields.duplicate()
	var after: Dictionary = incoming.fields.duplicate()
	var live := current.duplicate()
	for values in [before, live, after]:
		values.erase("position")
	var result: Dictionary = merge.value([incoming.id], before, live, after)
	result.position = resolve(previous, incoming, current.position, remembered, offsets, merge)
	return result
