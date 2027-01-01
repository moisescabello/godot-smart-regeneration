extends SceneTree

const API = preload("../addons/smart_regeneration/scene/regeneration.gd")
const Nodes = API.Nodes
const Merge = API.Merge
const Street = preload("../examples/street.gd")
const Posts = preload("../examples/posts.gd")
class RejectingNode extends Node3D:
	var bounded := 0:
		set(value):
			bounded = clampi(value, 0, 10)

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL  ", label)
		failures += 1

func _init() -> void:
	run.call_deferred()

func run() -> void:
	core()
	scene_cycle()
	anchors()
	anchor_retirement()
	safety()
	retirement()
	protection()
	inherited()
	bench(100)
	bench(1000)
	print("TESTS ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)

func core() -> void:
	for c in preload("core.gd").cases():
		var result = Merge.new().value(["item"], c[0], c[1], c[2])
		check(result == c[3], "merge case " + str(c))
	var m := Merge.new()
	check(m.value(["a.b"], 100, 150, 150) == 150, "convergence")
	check(m.value(["a.b"], 150, 150, 200) == 150, "pin")
	check(m.value(["a", "b"], 150, 150, 200) == 200, "path escaping")
	m.choices[Merge.token(["a.b"])] = "generated"
	check(m.value(["a.b"], 150, 150, 200) == 200 and m.pins.is_empty(), "release")
	check(m.value(["a"], {"b":null}, {}, {"b":false}) == {}, "absent vs null")
	m.value([], [{"id":"a"},{"id":"a"}], [], [])
	check(m.error != "", "duplicate list identity")

func reopen(scene: Node3D) -> Node3D:
	var packed := PackedScene.new()
	check(packed.pack(scene) == OK, "pack")
	var path := "user://cycle.tscn"
	check(ResourceSaver.save(packed, path) == OK, "save")
	scene.free()
	return ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE).instantiate()

func scene_cycle() -> void:
	var a := Street.new().propose("Street A")
	var b := Street.new().propose("Street B")
	var scene: Node3D = load("res://examples/street.tscn").instantiate()
	check(API.plan(scene, a).ops.is_empty(), "clean checkout")
	var house := scene.get_node("house_07") as Node3D
	house.scale.y = 142
	house.name = "Renamed"
	scene.get_node("lamp_00").free()
	var bench_node := Node3D.new()
	bench_node.name = "Bench"
	scene.add_child(bench_node)
	bench_node.owner = scene
	scene = reopen(scene)
	var before := Nodes.fingerprint(scene)
	var p := API.plan(scene, b)
	check(API.plan(scene, b).rows == p.rows and Nodes.fingerprint(scene) == before, "pure planning")
	var key := Merge.token(["house_07","scale","y"])
	check(p.rows.any(func(row): return row.key == key and row.kind == "conflict"), "height conflict")
	check(API.apply(p, {}, null, true) != "" and Nodes.fingerprint(scene) == before, "strict reject")
	check(API.apply(p, {key:"manual"}, null, true) == "", "apply B")
	scene = reopen(scene)
	check(scene.get_node("Renamed").scale == Vector3(24,142,38), "height retained, depth changed")
	check(scene.has_node("Bench") and not scene.has_node("lamp_00"), "manual nodes")
	p = API.plan(scene, b)
	check(p.ops.is_empty(), "idempotence")
	check(API.apply(p, {key:"generated"}) == "", "restore field")
	check(scene.get_node("Renamed").scale.y == 120, "release height")
	var absent := b.duplicate(true)
	absent.items.remove_at(12)
	check(API.apply(API.plan(scene, absent)) == "", "generator drops tombstone")
	check(API.apply(API.plan(scene, b)) == "" and not scene.has_node("lamp_00"), "remember deletion")
	check(API.apply(API.plan(scene, b), {Merge.token(["lamp_00"]):"generated"}) == "" and scene.has_node("lamp_00"), "recover")
	scene.free()
	scene = load("res://examples/posts.tscn").instantiate()
	check(API.apply(API.plan(scene, Posts.new().propose("Wave"))) == "" and scene.get_node("post_00").scale.y == 2.5, "second provider")
	scene.free()

func anchors() -> void:
	var road := preload("../examples/road.gd").new()
	var straight := road.propose("Straight")
	var bend := road.propose("Bend")
	var scene: Node3D = load("res://examples/road.tscn").instantiate()
	check(API.plan(scene, straight).ops.is_empty(), "anchor demo starts clean")
	var lamp := scene.get_node("lamp_05") as Node3D
	lamp.position += Vector3(0, 1, 2)
	lamp.name = "HandEdited"
	var before := Nodes.fingerprint(scene)
	var plan := API.plan(scene, bend)
	check(plan.rows.filter(func(r): return r.kind == "offset").size() == 2, "independent offset axes")
	check(Nodes.fingerprint(scene) == before, "preview leaves offsets untouched")
	check(API.apply(plan, {}, null, true) == "", "strict accepts relative edits")
	var frame: Transform3D = bend.items.filter(func(i): return i.id == "lamp_05")[0].anchor
	check(lamp.position.is_equal_approx(frame * Vector3(0, 1, 8)), "offset turns with road")
	scene = reopen(scene)
	lamp = scene.get_node("HandEdited")
	check(API.plan(scene, bend).ops.is_empty(), "same preset after reload")
	var stable := true
	for i in 40:
		var proposal := straight if i % 2 == 0 else bend
		stable = stable and API.apply(API.plan(scene, proposal)) == ""
	check(stable and lamp.position.is_equal_approx(frame * Vector3(0, 1, 8)), "no drift after 40 switches")
	lamp.position += frame.basis.x * 2
	var reset := {Merge.token(["lamp_05","offset","z"]):"generated"}
	check(API.apply(API.plan(scene, straight), reset) == "", "release one local axis")
	check(lamp.position.is_equal_approx(Vector3(2, 1, 6)), "unreleased axes survive")
	check(API.plan(scene, straight).ops.is_empty(), "axis reset stable")
	var modified := straight.duplicate(true)
	var spec: Dictionary = modified.items.filter(func(i): return i.id == "lamp_05")[0]
	spec.anchor.origin = Vector3(10, 4, -7)
	spec.fields.position.z += 3
	spec.fields.scale.y += 1
	lamp.scale.y += 2
	plan = API.plan(scene, modified)
	check(API.apply(plan, {}, null, true) != "", "ordinary conflicts still strict")
	check(API.apply(plan) == "" and lamp.position.is_equal_approx(Vector3(12, 5, 2)), "translate and regenerate local target")
	check(is_equal_approx(lamp.scale.y, 2.8), "scale remains manual")
	var saved_frame: Transform3D = spec.anchor
	before = Nodes.fingerprint(scene)
	for bad in [null, 25, Transform3D(Basis.FLIP_X, Vector3.ZERO),
			Transform3D(Basis.IDENTITY.scaled(Vector3(0, 1, 1)), Vector3.ZERO),
			Transform3D(Basis.IDENTITY, Vector3.INF)]:
		spec.anchor = bad
		check(API.plan(scene, modified).has("error"), "invalid frame")
	spec.erase("anchor")
	check(API.plan(scene, modified).has("error"), "reject ambiguous space change")
	spec.anchor = saved_frame
	spec.fields.erase("position")
	check(API.plan(scene, modified).has("error"), "missing anchor position")
	check(Nodes.fingerprint(scene) == before, "invalid frames leave history intact")
	lamp.free()
	check(API.apply(API.plan(scene, bend)) == "" and not scene.has_node("lamp_05"), "deleted lamp stays gone")
	check(API.apply(API.plan(scene, bend), {Merge.token(["lamp_05"]):"generated"}) == "", "restore deleted lamp")
	check(scene.get_node("lamp_05").position.is_equal_approx(frame * Vector3(0,0,6)), "restored lamp starts clean")
	scene.free()

func anchor_retirement() -> void:
	var scene := Node3D.new()
	var proposal := sample(3)
	check(API.apply(API.plan(scene, proposal)) == "", "legacy baseline")
	check(scene.get_meta(Nodes.STATE).version == 1, "preserve v1 metadata")
	for i in 2:
		proposal.items.append({"id": "extra_%d" % i, "type": "Node3D",
			"anchor": Transform3D(Basis.IDENTITY, Vector3(3, 0, 7)),
			"fields": {"position": Vector3.RIGHT}})
	check(API.apply(API.plan(scene, proposal)) == "", "add anchors to legacy scene")
	var edited := scene.get_node("extra_0") as Node3D
	edited.position.x += 3
	check(API.apply(API.plan(scene, proposal)) == "", "remember stationary edit")
	check(scene.get_meta(Nodes.STATE).offsets.extra_0 == Vector3(3,0,0), "stored independently")
	check(API.apply(API.plan(scene, sample(3))) == "", "retire both anchors")
	check(not scene.has_node("extra_1") and edited.position == Vector3(7,0,7) and not edited.has_meta(Nodes.ID), "detach modified only")
	check(scene.get_meta(Nodes.STATE).version == 1 and not scene.get_meta(Nodes.STATE).has("offsets"), "drop unused anchor metadata")
	scene.free()

func sample(count: int) -> Dictionary:
	var items := []
	for i in count:
		items.append({"id":"item_%d" % i,"type":"Node3D","fields":{"position":Vector3(i,0,0)}})
	return {"provider":"test","items":items}

func safety() -> void:
	var scene := Node3D.new()
	var a := sample(2)
	var bad := sample(2)
	bad.items[1].id = "item_0"
	check(API.plan(scene, bad).has("error"), "duplicate ID")
	bad = sample(2)
	bad.items[1].fields.position = INF
	check(API.plan(scene, bad).has("error"), "invalid field")
	var p := API.plan(scene, a)
	check(API.apply(p, {}, null, false, sample(3)) != "", "stale proposal")
	var extra := Node3D.new()
	extra.name = "item_1"
	scene.add_child(extra)
	check(API.apply(p) != "" and scene.get_child_count() == 1, "stale scene")
	check(API.plan(scene, a).has("error"), "manual name collision")
	extra.free()
	check(API.apply(API.plan(scene, a)) == "", "first generation")
	var dup := scene.get_child(0).duplicate()
	scene.add_child(dup)
	dup.owner = scene
	check(API.plan(scene, a).has("error"), "duplicate managed ID")
	dup.free()
	var initial := Nodes.fingerprint(scene)
	var node := RejectingNode.new()
	var ops := [API._change("set",node,"position",node.position,Vector3.UP),
		API._change("set",node,"bounded",0,15)]
	check(API.Transaction.execute(scene, ops, null) != "", "reject clamped value")
	check(Nodes.fingerprint(scene) == initial and node.position == Vector3.ZERO and node.bounded == 0, "rollback")
	node.free()
	scene.get_meta(Nodes.STATE).version = 999
	check(API.plan(scene, a).has("error"), "schema mismatch")
	scene.free()

func retirement() -> void:
	var scene := Node3D.new()
	check(API.apply(API.plan(scene, sample(6))) == "", "seed removals")
	scene.get_child(1).add_to_group("keep", true)
	scene.get_child(2).set_meta("note", "keep")
	scene.get_child(3).add_child(Node3D.new())
	scene.get_child(4).position.y = 4
	scene.get_child(5).connect("ready", scene.get_child(5).hide, CONNECT_PERSIST)
	var result := API.plan(scene, sample(0))
	check(API.apply(result) == "", "retire")
	check(not scene.has_node("item_0") and scene.get_child_count() == 5, "remove only clean")
	for n in scene.get_children():
		check(not n.has_meta(Nodes.ID), "detach " + str(n.name))
	scene.free()

func protection() -> void:
	var scene := Node3D.new()
	var original := sample(3)
	check(API.apply(API.plan(scene, original)) == "", "seed protected edits")
	var node := scene.get_node("item_0") as Node3D
	node.position.y = 150
	var changed := sample(3)
	changed.items[0].fields.position.y = 150
	check(API.apply(API.plan(scene, changed)) == "", "remember matching edit")
	scene = reopen(scene)
	changed.items[0].fields.position.y = 200
	var preview := API.plan(scene, changed)
	check(preview.rows.any(func(row): return row.kind == "conflict"), "pin after reopen")
	var other := RemoteTransform3D.new()
	scene.add_child(other)
	other.remote_path = NodePath("../item_1")
	check(API.apply(API.plan(scene, sample(0))) == "", "retire protected")
	check(scene.has_node("item_0") and scene.has_node("item_1") and not scene.has_node("item_2"),
		"preserve pin and NodePath")
	scene.free()

func inherited() -> void:
	var file := FileAccess.open("user://inherited.tscn", FileAccess.WRITE)
	file.store_string("""[gd_scene format=3]

[ext_resource type="PackedScene" path="res://examples/posts.tscn" id="1"]

[node name="Inherited" instance=ExtResource("1")]
""")
	file.close()
	var scene = load("user://inherited.tscn").instantiate()
	check(API.plan(scene, Posts.new().propose("Wave")).get("error", "").contains("Inherited"), "reject inheritance")
	scene.free()

func bench(count: int) -> void:
	var scene := Node3D.new()
	var data := sample(count)
	var t0 := Time.get_ticks_usec()
	var preview := API.plan(scene, data)
	var t1 := Time.get_ticks_usec()
	check(API.apply(preview) == "", "benchmark creation")
	var t2 := Time.get_ticks_usec()
	check(API.plan(scene, data).ops.is_empty(), "benchmark repeat")
	print("BENCH %d nodes, %.2f ms plan, %.2f ms apply, %d bytes history" % [
		count, (t1-t0)/1000.0, (t2-t1)/1000.0, var_to_bytes(scene.get_meta(Nodes.STATE)).size()])
	scene.free()
