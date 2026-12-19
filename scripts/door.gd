extends Area2D
## ประตู (กด E)
## กติกา: กุญแจมี 1 ดอก ใช้เปิดประตูได้แค่ 1 บานจากทั้งหมด
##  - ยังไม่มีกุญแจ        -> ประตูล็อกอยู่
##  - มีกุญแจ ยังไม่เลือก  -> ถามยืนยัน ถ้าตกลง กุญแจจะหายและประตูบานนี้เปิดออก
##  - เลือกบานนี้ไปแล้ว     -> เข้าประตูได้
##  - เลือกบานอื่นไปแล้ว    -> บานนี้ล็อกตลอดไป
##  - ยังไม่มีฉากหลังประตู  -> บอกว่ายังไม่ได้ทำ ไม่ถามและไม่ใช้กุญแจ
## ข้อความทั้งหมดอยู่ใน res://data/dialogues.json (ชื่อขึ้นต้นด้วย door_)

@export var door_id := ""            ## ชื่อประตู เช่น north / south / east / west
@export var door_name := "ประตู"     ## ชื่อที่แสดงในข้อความ
@export_file("*.tscn") var destination := ""  ## ฉากที่จะไปเมื่อเข้าประตู (ว่าง = ยังไม่ทำ)

func _chosen() -> String:
	return str(GameState.get_value("chosen_door", ""))

func _opened_doors() -> Array:
	var value: Variant = GameState.get_value("opened_doors", [])
	return value if value is Array else []

func _migrate_opened_doors() -> Array:
	var opened := _opened_doors().duplicate()
	var chosen := _chosen()
	if chosen != "" and chosen not in opened:
		opened.append(chosen)
	# An arc that is finished frees the key slot (south_arc_cleared, east_arc_cleared, ...).
	if chosen != "" and GameState.has_flag(chosen + "_arc_cleared"):
		GameState.set_value("chosen_door", "")
	GameState.set_value("opened_doors", opened)
	return opened

func _ready() -> void:
	_migrate_opened_doors()
	_return_wasted_key()

## ประตูนี้มีฉากให้ไปต่อแล้วหรือยัง
func _is_ready_to_enter() -> bool:
	return destination != "" and ResourceLoader.exists(destination)

## เซฟเก่าที่เคยใช้กุญแจกับประตูที่ยังไม่มีฉาก จะเปิดบานอื่นต่อไม่ได้ ให้คืนกุญแจและปิดบานนี้ตามเดิม
func _return_wasted_key() -> void:
	if _is_ready_to_enter() or door_id == "" or door_id not in _opened_doors():
		return
	var opened := _opened_doors().duplicate()
	opened.erase(door_id)
	GameState.set_value("opened_doors", opened)
	if _chosen() == door_id:
		GameState.set_value("chosen_door", "")
		GameState.add_item("key")

func get_prompt() -> String:
	if door_id in _opened_doors():
		return "เข้า" + door_name
	return "ตรวจ" + door_name

func _say(entry_id: String) -> void:
	var entry := DialogueBox.get_entry(entry_id)
	var lines: Array = []
	for line in entry.get("lines", []):
		lines.append(str(line).replace("{door}", door_name))
	DialogueBox.start(str(entry.get("speaker", "")), lines)
	await DialogueBox.finished

func interact(_player: Node) -> void:
	var chosen := _chosen()
	var opened := _migrate_opened_doors()
	chosen = _chosen()
	if door_id in opened:
		await _enter()
	elif chosen != "":
		AudioManager.play_sfx("door_locked")
		await _say("door_locked_forever")
	elif GameState.has_item("key") and not _is_ready_to_enter():
		AudioManager.play_sfx("door_locked")
		await _say("door_not_ready")
	elif GameState.has_item("key"):
		var entry := DialogueBox.get_entry("door_confirm")
		var question := str(entry.get("question", "")).replace("{door}", door_name)
		var choice: int = await DialogueBox.ask(str(entry.get("speaker", "")), question, entry.get("options", ["ใช่", "ไม่"]))
		if choice == 0:
			GameState.remove_item("key")
			GameState.set_value("chosen_door", door_id)
			opened.append(door_id)
			GameState.set_value("opened_doors", opened)
			AudioManager.play_sfx("door_unlock")
			await _say("door_unlocked")
			await _enter()
	else:
		AudioManager.play_sfx("door_locked")
		await _say("door_no_key")

func _enter() -> void:
	if not _is_ready_to_enter():
		await _say("door_not_ready")
		return
	AudioManager.play_sfx("door_open")
	get_tree().change_scene_to_file(destination)
