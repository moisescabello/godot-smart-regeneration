@tool
extends VBoxContainer

const EngineAPI = preload("../scene/regeneration.gd")
const ACCENT := Color("71dcc1")
const WARN := Color("ffc47a")
const LABELS := {"add": "Add", "update": "Update", "remove": "Remove", "manual": "Manual",
	"conflict": "Conflict", "deleted": "Deleted", "detach": "Keep as local", "offset": "Offset", "follow": "Follow"}
var source: LineEdit
var presets: OptionButton
var review: Tree
var status: Label
var apply_button: Button
var strict: CheckBox
var picker: EditorFileDialog
var provider: Variant
var preview := {}
var choices := {}

func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var scale_factor := EditorInterface.get_editor_scale()
	var bar := HBoxContainer.new()
	add_child(bar)
	var title := Label.new()
	title.text = "  GENERATOR  "
	title.add_theme_color_override("font_color", ACCENT)
	bar.add_child(title)
	source = LineEdit.new()
	source.placeholder_text = "Choose a provider script…"
	source.editable = false
	source.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(source)
	picker = EditorFileDialog.new()
	picker.access = EditorFileDialog.ACCESS_RESOURCES
	picker.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	picker.add_filter("*.gd", "Provider script")
	picker.file_selected.connect(load_provider)
	add_child(picker)
	_button(bar, "Browse", func(): picker.popup_centered_ratio(0.55))
	presets = OptionButton.new()
	presets.custom_minimum_size.x = 110 * scale_factor
	presets.item_selected.connect(func(_i): clear("Preset changed. Preview to review it."))
	bar.add_child(presets)
	_button(bar, "Preview changes", show_plan)
	review = Tree.new()
	review.custom_minimum_size.y = 126 * scale_factor
	review.size_flags_vertical = SIZE_EXPAND_FILL
	review.hide_root = true
	review.select_mode = Tree.SELECT_ROW
	review.columns = 6
	review.column_titles_visible = true
	var headers := ["Node / property", "Action", "Previous", "In scene", "Proposed", "Decision"]
	for i in headers.size():
		review.set_column_title(i, headers[i])
		review.set_column_expand_ratio(i, [5, 2, 2, 2, 2, 3][i])
	review.item_edited.connect(_choice)
	add_child(review)
	var footer := HBoxContainer.new()
	add_child(footer)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(status)
	strict = CheckBox.new()
	strict.text = "Strict"
	strict.tooltip_text = "Require an explicit decision for each conflict."
	footer.add_child(strict)
	_button(footer, "Cancel", func(): clear("Preview discarded."))
	apply_button = _button(footer, "Apply", apply_plan)
	apply_button.disabled = true

func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func bind_scene(root: Node) -> void:
	if not is_inside_tree() or root != EditorInterface.get_edited_scene_root():
		return
	var path := ""
	if root and root.has_meta("smart_provider"):
		path = str(root.get_meta("smart_provider"))
	load_provider(path)

func clear(message: String, warning := false) -> void:
	preview = {}
	choices = {}
	review.clear()
	apply_button.disabled = true
	status.text = message
	status.add_theme_color_override("font_color", WARN if warning else get_theme_color("font_color", "Label"))

func load_provider(path: String) -> void:
	clear("Open a 3D scene and choose a trusted generator.")
	provider = null
	presets.clear()
	source.text = path
	if path.is_empty():
		return
	if not path.begins_with("res://") or not path.ends_with(".gd") or not ResourceLoader.exists(path):
		clear("Choose a local GDScript provider.", true)
		return
	var script := load(path) as GDScript
	if not script or not script.is_tool() or script.get_instance_base_type() != &"RefCounted" or not script.can_instantiate():
		clear("Expected an @tool script extending RefCounted.", true)
		return
	var candidate = script.new()
	if not candidate or not candidate.has_method("presets") or not candidate.has_method("propose"):
		clear("The provider needs presets() and propose(preset).", true)
		return
	var options = candidate.presets()
	if not (options is Array or options is PackedStringArray) or options.is_empty():
		clear("Provide at least one preset.", true)
		return
	for option in options:
		presets.add_item(str(option))
	provider = candidate
	clear("Choose a preset and preview changes. The scene stays editable.")

func _proposal() -> Dictionary:
	var data = provider.propose(presets.get_item_text(presets.selected))
	return data if data is Dictionary else {}

func show_plan() -> void:
	clear("Choose a generator first.")
	if not provider:
		return
	preview = EngineAPI.plan(EditorInterface.get_edited_scene_root(), _proposal())
	if preview.has("error"):
		clear(preview.error, true)
		return
	var parent := review.create_item()
	var count := 0
	var manual := 0
	# Put decisions above mechanical changes in large previews.
	var edited := {}
	for row in preview.rows:
		if row.kind == "offset":
			edited[row.path[0]] = true
	for group in [["conflict"], ["offset", "adjusted", "manual", "deleted", "detach"], ["follow", "update", "add", "remove"]]:
		for row in preview.rows:
			var kind: String = "adjusted" if row.kind == "follow" and edited.has(row.path[0]) else row.kind
			if kind not in group:
				continue
			_render(parent, row)
			if row.kind == "conflict":
				count += 1
			elif row.kind in ["offset", "manual", "deleted", "detach"]:
				manual += 1
	status.text = "Conflicts %d   ·   Preserved %d   ·   Other changes %d" % [count, manual, preview.rows.size() - manual - count]
	if preview.ops.is_empty():
		status.text = "Up to date. Use Decision to reset individual edits." if manual else "Up to date."
	apply_button.disabled = preview.ops.is_empty()

func display_value(value: Variant) -> String:
	if value is Vector3:
		return "(%s, %s, %s)" % [String.num(value.x, 2), String.num(value.y, 2), String.num(value.z, 2)]
	if value is float:
		return String.num(value, 4)
	return "—" if value == null else str(value)

func _render(parent: TreeItem, row: Dictionary) -> void:
	var item := review.create_item(parent)
	item.set_metadata(0, row.key)
	item.set_metadata(1, row.kind)
	item.set_text(0, " / ".join(row.path))
	item.set_text(1, LABELS[row.kind])
	item.set_custom_color(1, WARN if row.kind in ["conflict", "remove"] else ACCENT)
	var values := [row.base, row.current, row.proposed]
	for i in values.size():
		var v = values[i]
		var label := display_value(v)
		item.set_text(i + 2, label)
		item.set_tooltip_text(i + 2, str(v) if v != null else label)
	if row.kind in ["offset", "manual", "deleted", "conflict"]:
		item.set_cell_mode(5, TreeItem.CELL_MODE_RANGE)
		item.set_text(5, "Keep offset,Reset axis" if row.kind == "offset" else "Keep by default,Keep manual,Generated")
		item.set_editable(5, true)
		item.set_range(5, 0)
		if row.kind == "offset":
			item.set_tooltip_text(5, "Offset in the anchor frame. Reset just this axis to zero.")
		else:
			item.set_tooltip_text(5, "Generated restores this property or deleted node.")
	else:
		item.set_text(5, "Automatic")

func _choice() -> void:
	var item := review.get_edited()
	if item and review.get_edited_column() == 5:
		var index := int(item.get_range(5))
		resolve(item, 2 if item.get_metadata(1) == "offset" and index == 1 else index)

func resolve(item: TreeItem, index: int) -> void:
	var key = item.get_metadata(0)
	if index == 0:
		choices.erase(key)
	else:
		choices[key] = "manual" if index == 1 else "generated"
	if item.get_metadata(1) == "offset":
		_refresh_positions()
	apply_button.disabled = preview.ops.is_empty() and not choices.values().has("generated")
	status.add_theme_color_override("font_color", ACCENT)
	status.text = "Decisions %d   ·   Review changes before applying." % choices.size()

func _refresh_positions() -> void:
	var offsets := {}
	for row in preview.rows:
		if row.kind == "offset" and choices.get(row.key) != "generated":
			var id: String = row.path[0]
			var delta: Vector3 = offsets.get(id, Vector3.ZERO)
			delta[EngineAPI.Anchor.AXES.find(row.path[2])] = row.current
			offsets[id] = delta
	var items := {}
	for spec in preview.proposal.items:
		items[spec.id] = spec
	var item := review.get_root().get_first_child()
	while item:
		if item.get_metadata(1) == "follow":
			var id: String = JSON.parse_string(item.get_metadata(0))[0]
			var target := EngineAPI.Anchor.placed(items[id], offsets.get(id, Vector3.ZERO))
			item.set_text(4, display_value(target))
			item.set_tooltip_text(4, str(target))
		item = item.get_next()

func apply_plan() -> void:
	if preview.is_empty() or preview.root != EditorInterface.get_edited_scene_root():
		clear("Scene changed. Preview again.", true)
		return
	var error := EngineAPI.apply(preview, choices, EditorInterface.get_editor_undo_redo(), strict.button_pressed, _proposal())
	if error.is_empty():
		clear("Applied. Undo in one step or save the scene.")
	else:
		status.text = error
		status.add_theme_color_override("font_color", WARN)
