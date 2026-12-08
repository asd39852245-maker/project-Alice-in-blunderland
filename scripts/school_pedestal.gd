extends "res://scripts/interactable.gd"
## แท่นบนเวทีหอประชุม
## - ยังไม่ชนะบอส: เล่น lines ของ dialogue_id (แท่นว่างเปล่า)
## - ชนะบอสแล้ว: เล่น school_doll_assemble แล้วจบบทที่ 2 (east_arc_cleared, ได้กุญแจดอกใหม่)
##   จากนั้นไปฉากจบ แล้วกลับห้องหมากรุกที่ Spawn_FromEast
## - จบบทแล้ว: เล่น lines_after

const ASSEMBLE_ENTRY := "school_doll_assemble"
const ENDING_SCENE := "res://scenes/cutscenes/school_ending.tscn"
const RETURN_SPAWN := "Spawn_FromEast"

var _busy := false

func get_prompt() -> String:
	if GameState.has_flag("east_arc_cleared"):
		return "ดูแท่นบนเวที"
	if GameState.has_flag("school_boss_done"):
		return "ประกอบตุ๊กตากระต่าย"
	return "ตรวจแท่นบนเวที"

func interact(_player: Node) -> void:
	if _busy:
		return
	_busy = true
	var entry := _entry()
	if GameState.has_flag("east_arc_cleared"):
		await _say(entry.get("lines_after", []), entry)
	elif not GameState.has_flag("school_boss_done"):
		await _say(entry.get("lines", []), entry)
	else:
		await DialogueBox.play_blocks(DialogueBox.get_entry(ASSEMBLE_ENTRY).get("blocks", []))
		complete_east_arc()
		GameState.set_value("spawn", RETURN_SPAWN)
		if ResourceLoader.exists(ENDING_SCENE):
			get_tree().change_scene_to_file(ENDING_SCENE)
		else:
			get_tree().change_scene_to_file("res://scenes/part2/checker_room.tscn")
	_busy = false

func _say(lines: Array, entry: Dictionary) -> void:
	if lines.is_empty():
		return
	DialogueBox.start(str(entry.get("speaker", "")), lines, str(entry.get("portrait", "")))
	await DialogueBox.finished

## Same hub rules as the South Arc: keep "east" opened, free the key slot, give one new key.
static func complete_east_arc() -> void:
	var saved: Variant = GameState.get_value("opened_doors", [])
	var opened: Array = saved.duplicate() if saved is Array else []
	var chosen := str(GameState.get_value("chosen_door", ""))
	if chosen != "" and chosen not in opened:
		opened.append(chosen)
	if "east" not in opened:
		opened.append("east")
	GameState.set_value("opened_doors", opened)
	GameState.set_value("chosen_door", "")
	GameState.set_flag("school_doll_assembled")
	GameState.set_flag("east_arc_cleared")
	if not GameState.has_flag("east_reward_granted"):
		GameState.add_item("key")
		GameState.set_flag("east_reward_granted")
