extends Node
# Autoload this script with the name "Store"

const SAVE_PATH := "user://observations.csv"

const COLUMNS := [
	"id", "uploaded", "name", "location", "address", "city_state_zip",
	"date", "plant_type", "count_number", "start_time", "end_time", "minutes",
	"unknown_bee", "bumble_bee", "honey_bee", "carpenter_bee", "other_bee",
	"bird", "butterfly",
	"custom1_name", "custom1", "custom2_name", "custom2", "custom3_name", "custom3",
	"no_pollinators", "notes"
]

# These columns are stored as whole numbers (tallies and 0/1 flags)
const INT_COLUMNS := [
	"id", "uploaded", "count_number",
	"unknown_bee", "bumble_bee", "honey_bee", "carpenter_bee", "other_bee",
	"bird", "butterfly", "custom1", "custom2", "custom3", "no_pollinators"
]

# These are the header fields that get prefilled from your last entry
const HEADER_FIELDS := ["name", "location", "address", "city_state_zip", "plant_type"]

var records: Array[Dictionary] = []


func _ready() -> void:
	load_all()


func blank_record() -> Dictionary:
	var r := {}
	for c in COLUMNS:
		r[c] = 0 if INT_COLUMNS.has(c) else ""
	return r


func load_all() -> void:
	records.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var header := f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 2:
			continue
		var r := blank_record()
		for i in mini(header.size(), row.size()):
			var key := header[i]
			if COLUMNS.has(key):
				r[key] = int(row[i]) if INT_COLUMNS.has(key) else row[i]
		records.append(r)
	f.close()


func save_all() -> bool:
	# Write to a temp file first so a crash can't wipe your data
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_csv_line(PackedStringArray(COLUMNS))
	for r in records:
		var row := PackedStringArray()
		for c in COLUMNS:
			row.append(str(r[c]))
		f.store_csv_line(row)
	f.close()
	return DirAccess.rename_absolute(tmp, SAVE_PATH) == OK


func next_id() -> int:
	var highest := 0
	for r in records:
		highest = maxi(highest, int(r["id"]))
	return highest + 1


func add_record(r: Dictionary) -> bool:
	r["id"] = next_id()
	records.append(r)
	return save_all()


func update_record(id: int, r: Dictionary) -> bool:
	for i in records.size():
		if int(records[i]["id"]) == id:
			r["id"] = id
			records[i] = r
			return save_all()
	return false


func delete_record(id: int) -> bool:
	for i in records.size():
		if int(records[i]["id"]) == id:
			records.remove_at(i)
			return save_all()
	return false


func get_record(id: int) -> Dictionary:
	for r in records:
		if int(r["id"]) == id:
			return r
	return {}


func set_uploaded(id: int, value: bool) -> bool:
	for r in records:
		if int(r["id"]) == id:
			r["uploaded"] = 1 if value else 0
			return save_all()
	return false


# Name, location, plant etc. from your most recent entry, for prefilling
func last_header() -> Dictionary:
	var d := {}
	if records.is_empty():
		return d
	var last: Dictionary = records[records.size() - 1]
	for k in HEADER_FIELDS:
		d[k] = last[k]
	return d


# Times are stored as "HH:MM:SS". Returns minutes rounded to 0.1
func minutes_between(start: String, end: String) -> float:
	var a := _to_seconds(start)
	var b := _to_seconds(end)
	if a < 0 or b < 0:
		return 0.0
	if b < a:
		b += 86400
	return snappedf((b - a) / 60.0, 0.1)


func _to_seconds(t: String) -> int:
	var s := t.strip_edges().to_upper()
	var pm := s.ends_with("PM")
	var am := s.ends_with("AM")
	if pm or am:
		s = s.substr(0, s.length() - 2).strip_edges()
	var p := s.split(":")
	if p.size() < 2:
		return -1
	var h := int(p[0])
	if pm and h < 12:
		h += 12
	elif am and h == 12:
		h = 0
	var secs := h * 3600 + int(p[1]) * 60
	if p.size() > 2:
		secs += int(p[2])
	return secs


# Copies the CSV to the Downloads folder. Returns the path, or "" if it failed
func export_csv() -> String:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if dir == "" or not FileAccess.file_exists(SAVE_PATH):
		return ""
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var dest := dir.path_join("pollen_patrol_%s.csv" % stamp)
	return dest if DirAccess.copy_absolute(SAVE_PATH, dest) == OK else ""
	
func now_12h() -> String:
	var t := Time.get_time_dict_from_system()
	var h: int = t.hour
	var suffix := "AM" if h < 12 else "PM"
	h = h % 12
	if h == 0:
		h = 12
	return "%d:%02d:%02d %s" % [h, t.minute, t.second, suffix]
