extends Area2D
## ทางออกของห้อง (กด E เพื่อไปห้องถัดไป) ใช้กับประตูที่ไม่ต้องมีกุญแจ
## ใช้งาน: Area2D ที่อยู่ในกลุ่ม "interactable" แล้วตั้งค่า 3 ช่อง
##   Destination  ไฟล์ฉากปลายทาง
##   Spawn Name   ชื่อจุดเกิดในห้องปลายทาง (Marker2D ใน Spawns/) เว้นว่าง = จุดเริ่มต้นของห้อง
##   Exit Name    ชื่อห้องที่แสดงในป้าย เช่น "ห้องครัว"

const FarRooms := preload("res://scripts/far_rooms.gd")

@export_file("*.tscn") var destination := ""
@export var spawn_name := ""
@export var exit_name := "ห้องถัดไป"
@export var required_flag := ""
@export var locked_dialogue_id := ""
@export var hide_until_unlocked := false
@export var dialogue_id := ""

func _ready() -> void:
	if required_flag != "":
		GameState.flag_changed.connect(_on_flag_changed)
	_refresh_gate()

func _unlocked() -> bool:
	return required_flag == "" or GameState.has_flag(required_flag)

func _refresh_gate() -> void:
	if hide_until_unlocked:
		visible = _unlocked()
		if visible:  # ใช้กลุ่ม ไม่ใช้ monitorable: อลิซอาจยืนอยู่ตรงนั้นพอดีตอนเปิด
			add_to_group("interactable")
		else:
			remove_from_group("interactable")

func _on_flag_changed(flag: String, _value: bool) -> void:
	if flag == required_flag:
		_refresh_gate()

func get_prompt() -> String:
	return "ไป" + exit_name

func interact(_player: Node) -> void:
	var far := get_tree().get_first_node_in_group("far_rooms")
	if far and far.is_arriving():  # จอยังมืดอยู่ตอนเพิ่งเข้าห้อง อย่าเพิ่งเด้งกลับ
		return
	if not _unlocked():
		if locked_dialogue_id != "":
			await _play_dialogue(locked_dialogue_id)
		return
	if destination == "" or not ResourceLoader.exists(destination):
		DialogueBox.start("", ["ทางนี้ยังไปไม่ได้"])
		await DialogueBox.finished
		return
	if dialogue_id != "":
		await _play_dialogue(dialogue_id)
	if far:
		await far.leave(destination)
	else:
		FarRooms.leaving(get_tree().current_scene)
	GameState.set_value("spawn", spawn_name)
	get_tree().change_scene_to_file(destination)

func _play_dialogue(entry_id: String) -> void:
	var entry := DialogueBox.get_entry(entry_id)
	if entry.has("blocks"):
		await DialogueBox.play_blocks(entry["blocks"])
	elif not entry.get("lines", []).is_empty():
		DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
		await DialogueBox.finished
