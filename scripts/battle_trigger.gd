extends Area2D
## จุดเริ่มต่อสู้ เมื่อผู้เล่นเดินเข้าโซนนี้ จะขึ้นบทพูดก่อนเสมอ แล้วการต่อสู้ถึงจะเริ่ม เกิดครั้งเดียว
## ตั้งค่า: Encounter Id     = ชื่อการต่อสู้ใน data/battle.json
##        Done Flag        = flag ที่ตั้งไว้เมื่อชนะ (ชนะแล้วจะไม่เกิดซ้ำ)
##        Intro Dialogue   = ชื่อบทพูดก่อนสู้ใน data/dialogues.json (แบบ "blocks" ผู้พูดสลับกันได้)
##                           เล่นเต็มครั้งแรกครั้งเดียว ถ้าแพ้แล้วลองใหม่จะขึ้นแค่ Prompt Text
##        Prompt Text      = ข้อความสั้นก่อนสู้ (ใช้เมื่อไม่มี Intro Dialogue หรือเคยดูแล้ว)
##        After Dialogue   = บทพูดหลังชนะ ใส่ {"effect": "vanish"} ตรงจุดที่อยากให้ Vanish Target จางหาย
##        Vanish Target    = โหนดที่จะจางหายหลังชนะ (เช่น เงาพ่อแม่)
## ลากวงกลมในหน้า 2D เพื่อปรับตำแหน่งและขนาดโซนได้

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"

@export var encounter_id := ""
@export var done_flag := ""
@export var intro_dialogue := ""
@export_multiline var prompt_text := "พ่อกับแม่ขวางทางคุณอยู่..."
@export var after_dialogue := ""
@export var vanish_target := NodePath()

var _started := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if _started or body.name != "Player":
		return
	if done_flag != "" and GameState.has_flag(done_flag):
		return
	_started = true
	var seen_key := "seen_" + intro_dialogue
	if intro_dialogue != "" and not GameState.has_flag(seen_key):
		await DialogueBox.play_blocks(DialogueBox.get_entry(intro_dialogue).get("blocks", []))
		GameState.set_flag(seen_key)
	elif prompt_text != "":
		DialogueBox.start("", [prompt_text])
		await DialogueBox.finished
	var battle := (load(BATTLE_SCENE) as PackedScene).instantiate()
	get_tree().current_scene.add_child(battle)
	battle.start(encounter_id)
	var won: bool = await battle.finished
	if won and after_dialogue != "":
		await DialogueBox.play_blocks(DialogueBox.get_entry(after_dialogue).get("blocks", []), _on_effect)

func _on_effect(effect: String, _data: Dictionary) -> void:
	if effect != "vanish":
		return
	AudioManager.play_sfx("vanish")
	var target := get_node_or_null(vanish_target)
	if target == null:
		return
	if target.has_method("vanish"):
		await target.vanish()
	else:
		var tw := create_tween()
		tw.tween_property(target, "modulate:a", 0.0, 1.2)
		await tw.finished
		target.queue_free()
