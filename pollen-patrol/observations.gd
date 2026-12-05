extends Control

signal back_pressed
signal edit_requested(id: int)

const FONT := 30
const KEYS := [
	["unknown_bee", "unknown bee"],
	["bumble_bee", "bumble bee"],
	["honey_bee", "honey bee"],
	["carpenter_bee", "carpenter bee"],
	["other_bee", "other bee"],
	["bird", "bird"],
	["butterfly", "butterfly"],
]

var list_box: VBoxContainer
var filter_check: CheckBox
var summary_label: Label
var confirm: ConfirmationDialog
var pending_delete_id := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := Theme.new()
	t.default_font_size = FONT
	theme = t
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 60)
	scroll.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	var back := Button.new()
	back.text = "< Back"
	back.custom_minimum_size = Vector2(0, 90)
	back.pressed.connect(func(): back_pressed.emit())
	box.add_child(back)

	var title := Label.new()
	title.text = "My Observations"
	title.add_theme_font_size_override("font_size", 48)
	box.add_child(title)

	summary_label = _label("")
	box.add_child(summary_label)

	filter_check = CheckBox.new()
	filter_check.text = "Show only not yet uploaded"
	filter_check.toggled.connect(func(_p): _refresh())
	box.add_child(filter_check)

	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 16)
	box.add_child(list_box)

	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Delete this observation? This can't be undone."
	confirm.confirmed.connect(_do_delete)
	add_child(confirm)


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _refresh() -> void:
	for c in list_box.get_children():
		c.queue_free()

	var pending := 0
	for rec in Store.records:
		if rec["uploaded"] == 0:
			pending += 1
	summary_label.text = "%d saved, %d not yet uploaded" % [Store.records.size(), pending]

	var shown := 0
	var i := Store.records.size() - 1
	while i >= 0:
		var rec: Dictionary = Store.records[i]
		i -= 1
		if filter_check.button_pressed and rec["uploaded"] == 1:
			continue
		list_box.add_child(_make_card(rec))
		shown += 1

	if shown == 0:
		list_box.add_child(_label("Nothing to show yet."))


func _make_card(r: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	card.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)

	var id := int(r["id"])
	v.add_child(_label("%s   %s to %s   (%s min)" % [r["date"], r["start_time"], r["end_time"], str(r["minutes"])]))
	v.add_child(_label("%s - %s" % [r["location"], r["plant_type"]]))
	v.add_child(_label("Flowers: %d" % r["count_number"]))
	v.add_child(_label(_tally_text(r)))

	var notes: String = r["notes"]
	if notes != "":
		v.add_child(_label("Notes: " + notes))

	var cb := CheckBox.new()
	cb.text = "Uploaded to Great Sunflower Project"
	cb.button_pressed = (r["uploaded"] == 1)
	cb.toggled.connect(_on_uploaded.bind(id))
	v.add_child(cb)
	
	var edit := Button.new()
	edit.text = "Edit"
	edit.custom_minimum_size = Vector2(0, 80)
	edit.pressed.connect(func(): edit_requested.emit(id))
	v.add_child(edit)
	var del := Button.new()
	del.text = "Delete"
	del.custom_minimum_size = Vector2(0, 80)
	del.pressed.connect(_ask_delete.bind(id))
	v.add_child(del)
	return card


func _tally_text(r: Dictionary) -> String:
	if r["no_pollinators"] == 1:
		return "No pollinators seen"
	var parts: Array[String] = []
	for k in KEYS:
		if r[k[0]] > 0:
			parts.append("%d %s" % [r[k[0]], k[1]])
	for n in [1, 2, 3]:
		var count: int = r["custom%d" % n]
		if count > 0:
			var nm: String = r["custom%d_name" % n]
			if nm == "":
				nm = "other"
			parts.append("%d %s" % [count, nm])
	if parts.is_empty():
		return "Nothing tallied"
	return ", ".join(PackedStringArray(parts))


func _on_uploaded(pressed: bool, id: int) -> void:
	Store.set_uploaded(id, pressed)
	# Update the counts at the top, and the list if the filter is on
	_refresh()


func _ask_delete(id: int) -> void:
	pending_delete_id = id
	confirm.popup_centered()


func _do_delete() -> void:
	Store.delete_record(pending_delete_id)
	_refresh()
