extends Node
## สถานะเกมกลาง (Autoload ชื่อ GameState)
## เก็บ flag ว่าทำอะไรไปแล้ว ไอเท็มที่ผู้เล่นมี และค่าทั่วไป ใช้ได้จากทุกฉาก
## ตัวอย่าง: GameState.has_item("key"), GameState.has_flag("read_note"),
##          GameState.get_value("chosen_door", "")
## ระบบเซฟใช้ to_dict() / from_dict() และเริ่มเกมใหม่ใช้ reset()

signal item_added(item_id: String)
signal item_removed(item_id: String)
signal flag_changed(flag: String, value: bool)
signal value_changed(key: String, value: Variant)
signal state_loaded

var flags: Dictionary = {}
var values: Dictionary = {}
var items: Array[String] = []

func set_flag(flag: String, value: bool = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)

func has_flag(flag: String) -> bool:
	return flags.get(flag, false)

func set_value(key: String, value: Variant) -> void:
	values[key] = value
	value_changed.emit(key, value)

func get_value(key: String, default: Variant = null) -> Variant:
	return values.get(key, default)

func add_item(item_id: String) -> void:
	if item_id in items:
		return
	items.append(item_id)
	item_added.emit(item_id)

func remove_item(item_id: String) -> void:
	if item_id in items:
		items.erase(item_id)
		item_removed.emit(item_id)

func has_item(item_id: String) -> bool:
	return item_id in items

# ---------------------------------------------------------------- เซฟ / เริ่มใหม่

func reset() -> void:
	flags = {}
	values = {}
	items = []
	state_loaded.emit()

func to_dict() -> Dictionary:
	return {
		"flags": flags.duplicate(true),
		"values": values.duplicate(true),
		"items": Array(items),
	}

func from_dict(data: Dictionary) -> void:
	flags = data.get("flags", {})
	values = {}
	# JSON อ่านตัวเลขกลับมาเป็นทศนิยม แปลงเลขจำนวนเต็มกลับเป็น int
	for key in data.get("values", {}):
		var v = data["values"][key]
		if v is float and v == floorf(v):
			v = int(v)
		values[key] = v
	items = []
	for id in data.get("items", []):
		items.append(str(id))
	state_loaded.emit()
