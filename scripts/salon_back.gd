extends "res://scripts/room_base.gd"
## หลังร้านตัดผม: ห้องของช่างตัดผม (การต่อสู้จะเริ่มที่เก้าอี้ เมื่อทำบอสเสร็จ)

func _ready() -> void:
	super._ready()
	if GameState.has_flag("salon_back_entered"):
		return
	var entry := DialogueBox.get_entry("salon_back_enter")
	if entry.is_empty():
		return
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished
	if is_inside_tree():
		GameState.set_flag("salon_back_entered")
