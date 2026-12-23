extends "res://scripts/interactable.gd"
## โต๊ะครูปกครอง (เดิมคือแท่นบนเวทีหอประชุม ชื่อไฟล์คงไว้เพื่อให้เซฟเก่าใช้ได้)
## - ยังไม่ชนะบอส: เล่น lines ของ dialogue_id (โต๊ะว่างเปล่า)
## - ชนะบอสแล้ว: เล่น school_doll_assemble แล้วจบบทที่ 2 (east_arc_cleared, ได้กุญแจดอกใหม่)
##   แล้วกลับห้องหมากรุกที่ Spawn_FromEast (ฉากตำรวจเล่นที่นั่นเมื่อผ่านครบสามประตู ดู checker_room_spawn.gd)
## - จบบทแล้ว: เล่น lines_after

const ASSEMBLE_ENTRY := "school_doll_assemble"
const RETURN_SCENE := "res://scenes/part2/checker_room.tscn"
const RETURN_SPAWN := "Spawn_FromEast"

var _busy := false

func get_prompt() -> String:
	if GameState.has_flag("east_arc_cleared"):
		return "ดูโต๊ะครูปกครอง"
	if GameState.has_flag("school_boss_done"):
		return "ประกอบตุ๊กตากระต่าย"
	return "ตรวจโต๊ะครูปกครอง"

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
		await _assemble()
		if not is_inside_tree():
			return
		complete_east_arc()
		GameState.set_value("spawn", RETURN_SPAWN)
		get_tree().change_scene_to_file(RETURN_SCENE)
	_busy = false

## ต่อตุ๊กตา แล้วเลือกว่าจะให้เห็นรอยหรือซ่อนไว้ (มีผลกับฉากจบ ดู endings.gd)
func _assemble() -> void:
	var blocks: Array = DialogueBox.get_entry(ASSEMBLE_ENTRY).get("blocks", [])
	await DialogueBox.play_blocks(blocks.slice(0, 1))
	var ask := DialogueBox.get_entry("east_choice")
	var pick := -1
	while pick < 0 and is_inside_tree():
		pick = await DialogueBox.ask(str(ask.get("speaker", "")), str(ask.get("question", "")), ask.get("options", []))
	if not is_inside_tree():
		return
	GameState.set_value("choice_east", "keep" if pick == 0 else "forget")
	GameState.set_flag("truth_east_lost", pick != 0)
	if pick != 0:
		await DialogueBox.play_blocks(DialogueBox.get_entry("east_choice_forget").get("blocks", []))
	# บทเดิมช่วงกลางคือคำว่า "หนูไม่ได้ทำอะไรผิด" พูดเฉพาะเมื่อเลือกให้เห็นรอย
	await DialogueBox.play_blocks(blocks.slice(1) if pick == 0 else blocks.slice(blocks.size() - 1))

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
