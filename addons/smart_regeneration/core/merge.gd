@tool
extends RefCounted

## One instance per pass. Paths are arrays, including for keys containing dots.
## Missing dictionary entries have distinct semantics from explicit nulls.
var rows: Array[Dictionary] = []
var pins: Dictionary = {}
var choices: Dictionary = {}
var error := ""

static func same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return typeof(a) in [TYPE_FLOAT, TYPE_INT] and typeof(b) in [TYPE_FLOAT, TYPE_INT] and absf(a - b) < 0.000001
	match typeof(a):
		TYPE_FLOAT:
			return absf(a - b) < maxf(0.0000005, absf(a) * 0.00000012)
		TYPE_VECTOR2, TYPE_VECTOR3:
			return a.distance_squared_to(b) < 0.00000004
		TYPE_COLOR:
			return a.is_equal_approx(b)
		TYPE_BASIS:
			return same(a.x, b.x) and same(a.y, b.y) and same(a.z, b.z)
		TYPE_TRANSFORM3D:
			return same(a.basis, b.basis) and same(a.origin, b.origin)
		TYPE_DICTIONARY:
			if a.size() != b.size():
				return false
			for key in a:
				if not b.has(key) or not same(a[key], b[key]):
					return false
			return true
		TYPE_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			if a.size() != b.size():
				return false
			for i in a.size():
				if not same(a[i], b[i]):
					return false
			return true
	return a == b

static func token(path: Array) -> String:
	return JSON.stringify(path)

func record(path: Array, kind: String, base: Variant, current: Variant, proposed: Variant) -> void:
	rows.append({"path": path, "key": token(path), "kind": kind,
		"base": base, "current": current, "proposed": proposed})

func _choose(path: Array, base: Variant, current: Variant, proposed: Variant) -> Variant:
	var key := token(path)
	if choices.get(key) == "generated":
		pins.erase(key)
		return proposed
	if not pins.has(key) and same(base, current):
		if not same(current, proposed):
			record(path, "update", base, current, proposed)
		return proposed
	if same(current, proposed):
		pins[key] = true
	var conflict := not same(base, proposed) and not same(current, proposed)
	record(path, "conflict" if conflict else "manual", base, current, proposed)
	return current

func value(path: Array, base: Variant, current: Variant, proposed: Variant) -> Variant:
	if base is Dictionary and current is Dictionary and proposed is Dictionary:
		return _fields(path, base, current, proposed)
	if base is Array and current is Array and proposed is Array:
		if _keyed(base) and _keyed(current) and _keyed(proposed):
			return _by_id(path, base, current, proposed)
		if base.size() == current.size() and base.size() == proposed.size():
			var items: Array = current.duplicate(true)
			for i in items.size():
				items[i] = value(path + [i], base[i], current[i], proposed[i])
			return items
	if base is Transform3D and current is Transform3D and proposed is Transform3D:
		return Transform3D(value(path + ["basis"], base.basis, current.basis, proposed.basis),
			value(path + ["origin"], base.origin, current.origin, proposed.origin))
	if base is Vector3 and current is Vector3 and proposed is Vector3:
		var result: Vector3 = current
		for i in 3:
			result[i] = _choose(path + [["x", "y", "z"][i]], base[i], current[i], proposed[i])
		return result
	return _choose(path, base, current, proposed)

func _fields(path: Array, base: Dictionary, current: Dictionary, proposed: Dictionary) -> Dictionary:
	var result := current.duplicate(true)
	var union := base.duplicate()
	union.merge(proposed)
	for key in union:
		var sub := path + [key]
		if not proposed.has(key):
			if current.has(key):
				if same(current[key], base[key]) and not pins.has(token(sub)):
					result.erase(key)
					record(sub, "remove", base[key], current[key], null)
				else:
					record(sub, "conflict", base[key], current[key], null)
					if choices.get(token(sub)) == "generated":
						result.erase(key)
		elif not current.has(key):
			if not base.has(key) or choices.get(token(sub)) == "generated":
				result[key] = proposed[key]
				record(sub, "add", null, null, proposed[key])
			else:
				record(sub, "manual" if same(base[key], proposed[key]) else "conflict",
					base[key], null, proposed[key])
		elif not base.has(key):
			result[key] = _choose(sub, null, current[key], proposed[key])
		else:
			result[key] = value(sub, base[key], current[key], proposed[key])
	return result

func _keyed(items: Array) -> bool:
	var seen := {}
	for item in items:
		if not item is Dictionary or not item.get("id") is String:
			return false
		if seen.has(item.id):
			error = "Repeated list ID: " + item.id
			return false
		seen[item.id] = true
	return true

static func _index(items: Array) -> Dictionary:
	var result := {}
	for item in items:
		result[item.id] = item
	return result

func _by_id(path: Array, base: Array, current: Array, proposed: Array) -> Array:
	var a := _index(base)
	var b := _index(current)
	var c := _index(proposed)
	var merged := _fields(path, a, b, c)
	var order := c.keys()
	var extras := b.keys()
	if a.keys().filter(func(k): return b.has(k)) != b.keys().filter(func(k): return a.has(k)):
		var key := path + [null]
		record(key, "conflict" if a.keys() != c.keys() else "manual", a.keys(), b.keys(), c.keys())
		if choices.get(token(key)) != "generated":
			order = b.keys()
			extras = c.keys()
	# Keep insertions adjacent to their predecessor when the other list was reordered.
	var previous = null
	for id in extras:
		if not merged.has(id):
			continue
		if not order.has(id):
			order.insert(order.find(previous) + 1, id)
		previous = id
	var result := current.duplicate()
	result.clear()
	for id in order:
		if merged.has(id):
			result.append(merged[id])
	return result
