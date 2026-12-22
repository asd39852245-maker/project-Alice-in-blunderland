extends "res://scripts/room_base.gd"
## ห้องพยาบาล (ห้องปลอดภัย): ไม่มีผู้คุม ไม่มีระฆัง
## ประตูห้องปกครองเปิดเมื่อเก็บชิ้นส่วนตุ๊กตากระต่ายชิ้นที่ 1–3 ครบ (ตั้ง flag school_auditorium_open)

const PIECE_FLAGS := ["rabbit_piece_1", "rabbit_piece_2", "rabbit_piece_3"]

func _ready() -> void:
	super._ready()
	_update_gate()
	if not GameState.has_flag("school_infirmary_entered"):
		GameState.set_flag("school_infirmary_entered")
		var entry := DialogueBox.get_entry("school_infirmary_enter")
		if not entry.is_empty():
			DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))

func _update_gate() -> void:
	for f in PIECE_FLAGS:
		if not GameState.has_flag(f):
			return
	if not GameState.has_flag("school_auditorium_open"):
		GameState.set_flag("school_auditorium_open")
