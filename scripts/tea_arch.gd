extends Area2D
## ซุ้มด้านข้างในห้องหมากรุก = ด่านท้าทาย (ดวลน้ำชา)
## เปิดเมื่อเคยไขประตูบานใดบานหนึ่งแล้ว ไม่ใช้กุญแจ เล่นซ้ำได้
## ชนะครั้งแรกได้นาฬิกาพก (tea_duel.gd) เซฟเก่าที่เคยชนะตอนด่านนี้ยังอยู่หลังประตูเหนือ ได้นาฬิกาตรงนี้เลย

const DUEL_SCENE := "res://scenes/minigame/tea_duel.tscn"
const WATCH := "pocket_watch"
const GIVEN_FLAG := "tea_watch_given"
const WINS: Array[String] = ["win", "overkill", "secret"]

@onready var _light: CanvasItem = $Light
@onready var _cup: CanvasItem = $Cup

func _ready() -> void:
	if str(GameState.get_value("tea_duel_ending", "")) in WINS and not GameState.has_flag(GIVEN_FLAG):
		GameState.set_flag(GIVEN_FLAG)
		if not GameState.has_item(WATCH):
			GameState.add_item(WATCH)
	_light.visible = _is_open()
	_cup.visible = _is_open()
	if _is_open():
		var tween := create_tween().set_loops()
		tween.tween_property(_light, "modulate:a", 0.55, 1.3).set_trans(Tween.TRANS_SINE)
		tween.tween_property(_light, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)

func _is_open() -> bool:
	var opened: Variant = GameState.get_value("opened_doors", [])
	return (opened is Array and not (opened as Array).is_empty()) or str(GameState.get_value("chosen_door", "")) != ""

func get_prompt() -> String:
	return "เข้างานเลี้ยงน้ำชา" if _is_open() else "มองเข้าไปในซุ้ม"

func interact(_player: Node) -> void:
	if not _is_open():
		await _say("tea_arch_closed")
		return
	var entry := DialogueBox.get_entry("tea_arch_again" if GameState.has_flag(GIVEN_FLAG) else "tea_arch_ask")
	var pick: int = await DialogueBox.ask(str(entry.get("speaker", "")), str(entry.get("question", "")), entry.get("options", []))
	if pick != 0 or not is_inside_tree():
		return
	AudioManager.play_sfx("door_open")
	get_tree().change_scene_to_file(DUEL_SCENE)

func _say(entry_id: String) -> void:
	var entry := DialogueBox.get_entry(entry_id)
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished
