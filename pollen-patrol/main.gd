extends Control

const NewCount := preload("res://new_count.gd")
const Observations := preload("res://observations.gd")

var current: Control
var count_label: Label
var status_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var t := Theme.new()
	t.default_font_size = 34
	theme = t
	_show_home()


func _show(screen: Control) -> void:
	DisplayServer.screen_set_keep_on(false)
	if current:
		current.queue_free()
	current = screen
	add_child(screen)


func _show_home() -> void:
	var home := Control.new()
	home.set_anchors_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	home.add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(700, 0)
	box.add_theme_constant_override("separation", 20)
	center.add_child(box)

	var title := Label.new()
	title.text = "Pollen Patrol"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "An unofficial pollinator count helper"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var pending := 0
	for r in Store.records:
		if r["uploaded"] == 0:
			pending += 1
	count_label = Label.new()
	count_label.text = "%d counts saved, %d not yet uploaded" % [Store.records.size(), pending]
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(count_label)

	box.add_child(_big_button("New Count", _open_new_count))
	box.add_child(_big_button("My Observations", _open_observations))
	box.add_child(_big_button("Export CSV backup", _export))

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	_show(home)


func _big_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 120)
	b.pressed.connect(cb)
	return b


func _open_new_count() -> void:
	var s := NewCount.new()
	s.back_pressed.connect(_show_home)
	_show(s)


func _open_observations() -> void:
	var s := Observations.new()
	s.back_pressed.connect(_show_home)
	s.edit_requested.connect(_open_edit)
	_show(s)


func _export() -> void:
	var path := Store.export_csv()
	if path == "":
		status_label.text = "Export failed. Check storage permission."
	else:
		status_label.text = "Backup copy saved to:\n" + path
		
func _open_edit(id: int) -> void:
	var s := NewCount.new()
	s.edit_id = id
	s.back_pressed.connect(_open_observations)
	_show(s)
