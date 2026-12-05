extends Control
# Root node: Control. Builds its whole UI in code.

signal back_pressed

const FONT := 32
const MIN_SECONDS := 300

const TALLY_ROWS := [
	["unknown_bee", "Unknown bee"],
	["bumble_bee", "Bumble bee"],
	["honey_bee", "Honey bee"],
	["carpenter_bee", "Carpenter bee"],
	["other_bee", "Other type of bee (see notes)"],
	["bird", "Bird"],
	["butterfly", "Butterfly"],
]

var fields := {}         # header LineEdits, by column name
var tallies := {}        # column name -> int
var tally_labels := {}   # column name -> Label
var custom_names: Array[LineEdit] = []

var start_edit: LineEdit
var end_edit: LineEdit
var timer_label: Label
var minutes_label: Label
var no_poll_check: CheckBox
var notes_edit: TextEdit
var count_spin: SpinBox
var status_label: Label
var confirm: ConfirmationDialog

var running := false
var start_ms := 0

var edit_id := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := Theme.new()
	t.default_font_size = FONT
	theme = t
	for row in TALLY_ROWS:
		tallies[row[0]] = 0
	for k in ["custom1", "custom2", "custom3"]:
		tallies[k] = 0
	_build_ui()
	if edit_id >= 0:
		_load_record(Store.get_record(edit_id))
	else:
		_prefill()


func _process(_delta: float) -> void:
	if not running:
		return
	var secs := (Time.get_ticks_msec() - start_ms) / 1000
	timer_label.text = "%d:%02d" % [secs / 60, secs % 60]
	var col := Color("006b1b") if secs >= MIN_SECONDS else Color("a33b00")
	timer_label.add_theme_color_override("font_color", col)


# ---------- UI building ----------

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

	box.add_child(_button("< Back", func(): back_pressed.emit()))

	var title := Label.new()
	title.text = "Edit Count" if edit_id >= 0 else "New Count"
	title.add_theme_font_size_override("font_size", 48)
	box.add_child(title)

	# Header fields
	for f in [
		["name", "Your name"],
		["location", "Location name"],
		["address", "Address"],
		["city_state_zip", "City, State and Zip"],
		["date", "Date (MM/DD/YYYY)"],
		["plant_type", "My plant type (such as Lemon Queen Sunflower)"],
	]:
		box.add_child(_label(f[1]))
		var le := LineEdit.new()
		fields[f[0]] = le
		box.add_child(le)

	count_spin = SpinBox.new()
	count_spin.min_value = 1
	count_spin.max_value = 99
	count_spin.value = 1
	box.add_child(_label("Count number"))
	box.add_child(count_spin)

	box.add_child(HSeparator.new())

	# Stopwatch
	timer_label = Label.new()
	timer_label.text = "0:00"
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 90)
	box.add_child(timer_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	var start_btn := _button("Start count", _on_start)
	var end_btn := _button("End count", _on_end)
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(start_btn)
	btn_row.add_child(end_btn)
	box.add_child(btn_row)

	box.add_child(_label("Start time (HH:MM:SS, editable)"))
	start_edit = LineEdit.new()
	start_edit.text_changed.connect(func(_t): _update_minutes())
	box.add_child(start_edit)

	box.add_child(_label("End time (HH:MM:SS, editable)"))
	end_edit = LineEdit.new()
	end_edit.text_changed.connect(func(_t): _update_minutes())
	box.add_child(end_edit)

	minutes_label = _label("Minutes: -")
	box.add_child(minutes_label)

	box.add_child(HSeparator.new())
	box.add_child(_label("Type of pollinator"))

	# Tally rows
	for row in TALLY_ROWS:
		box.add_child(_tally_row(row[0], _label(row[1])))

	# Three custom rows
	var n := 1
	for k in ["custom1", "custom2", "custom3"]:
		var name_edit := LineEdit.new()
		name_edit.placeholder_text = "Other (name it) %d" % n
		custom_names.append(name_edit)
		box.add_child(_tally_row(k, name_edit))
		n += 1

	no_poll_check = CheckBox.new()
	no_poll_check.text = "No pollinators seen"
	box.add_child(no_poll_check)

	box.add_child(_label("Notes"))
	notes_edit = TextEdit.new()
	notes_edit.custom_minimum_size = Vector2(0, 220)
	notes_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.add_child(notes_edit)

	box.add_child(_button("Save count", _on_save))

	status_label = _label("")
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status_label)

	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Under 5 minutes. Save this count anyway?"
	confirm.confirmed.connect(_finish_count)
	add_child(confirm)


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 90)
	b.pressed.connect(cb)
	return b


func _tally_row(key: String, title_node: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	title_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_node)

	var minus := _button("-", _bump.bind(key, -1))
	minus.custom_minimum_size = Vector2(100, 100)
	row.add_child(minus)

	var val := Label.new()
	val.text = "0"
	val.custom_minimum_size = Vector2(70, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tally_labels[key] = val
	row.add_child(val)

	var plus := _button("+", _bump.bind(key, 1))
	plus.custom_minimum_size = Vector2(100, 100)
	row.add_child(plus)
	return row


# ---------- Behavior ----------

func _prefill() -> void:
	var last := Store.last_header()
	for k in last:
		fields[k].text = last[k]
	var d := Time.get_date_dict_from_system()
	var today := "%02d/%02d/%04d" % [d.month, d.day, d.year]
	fields["date"].text = today
	# Guess the next count number for today at the same location
	var n := 0
	for r in Store.records:
		if r["date"] == today and r["location"] == fields["location"].text:
			n += 1
	count_spin.value = n + 1


func _total() -> int:
	var total := 0
	for k in tallies:
		total += tallies[k]
	return total


func _bump(key: String, delta: int) -> void:
	tallies[key] = maxi(0, tallies[key] + delta)
	tally_labels[key].text = str(tallies[key])
	if _total() > 0:
		no_poll_check.button_pressed = false


func _on_start() -> void:
	running = true
	start_ms = Time.get_ticks_msec()
	start_edit.text = Store.now_12h()
	end_edit.text = ""
	minutes_label.text = "Minutes: -"
	DisplayServer.screen_set_keep_on(true)


func _on_end() -> void:
	if not running:
		return
	var secs := (Time.get_ticks_msec() - start_ms) / 1000
	if secs < MIN_SECONDS:
		confirm.popup_centered()
	else:
		_finish_count()


func _finish_count() -> void:
	running = false
	end_edit.text = Store.now_12h()
	DisplayServer.screen_set_keep_on(false)
	_update_minutes()


func _update_minutes() -> void:
	if start_edit.text.strip_edges() == "" or end_edit.text.strip_edges() == "":
		minutes_label.text = "Minutes: -"
		return
	var m := Store.minutes_between(start_edit.text, end_edit.text)
	minutes_label.text = "Minutes: %s" % str(m)


func _on_save() -> void:
	if running:
		status_label.text = "Tap End count first."
		return
	var st := start_edit.text.strip_edges()
	var en := end_edit.text.strip_edges()
	if st == "" or en == "":
		status_label.text = "Start and end times are needed."
		return
	var no_poll := no_poll_check.button_pressed
	if no_poll and _total() > 0:
		status_label.text = "Uncheck 'No pollinators seen' or clear the tallies."
		return

	var r := Store.blank_record()
	for k in fields:
		r[k] = fields[k].text.strip_edges()
	r["count_number"] = int(count_spin.value)
	r["start_time"] = st
	r["end_time"] = en
	r["minutes"] = Store.minutes_between(st, en)
	for k in tallies:
		r[k] = tallies[k]
	for i in 3:
		r["custom%d_name" % (i + 1)] = custom_names[i].text.strip_edges()
	r["no_pollinators"] = 1 if no_poll else 0
	r["notes"] = notes_edit.text.replace("\n", " | ")

	if edit_id >= 0:
		var old := Store.get_record(edit_id)
		r["uploaded"] = old["uploaded"]
		if Store.update_record(edit_id, r):
			back_pressed.emit()
		else:
			status_label.text = "Could not save. Try again."
		return

	if Store.add_record(r):
		status_label.text = "Saved!"
		_reset_for_next()
	else:
		status_label.text = "Could not save. Try again."


func _reset_for_next() -> void:
	running = false
	for k in tallies:
		tallies[k] = 0
		tally_labels[k].text = "0"
	for le in custom_names:
		le.text = ""
	start_edit.text = ""
	end_edit.text = ""
	minutes_label.text = "Minutes: -"
	timer_label.text = "0:00"
	timer_label.remove_theme_color_override("font_color")
	notes_edit.text = ""
	no_poll_check.button_pressed = false
	count_spin.value = count_spin.value + 1
	
func _load_record(r: Dictionary) -> void:
	if r.is_empty():
		return
	for k in fields:
		fields[k].text = str(r[k])
	count_spin.value = r["count_number"]
	start_edit.text = r["start_time"]
	end_edit.text = r["end_time"]
	for k in tallies:
		tallies[k] = r[k]
		tally_labels[k].text = str(r[k])
	for i in 3:
		custom_names[i].text = r["custom%d_name" % (i + 1)]
	no_poll_check.button_pressed = (r["no_pollinators"] == 1)
	notes_edit.text = r["notes"]
	_update_minutes()
