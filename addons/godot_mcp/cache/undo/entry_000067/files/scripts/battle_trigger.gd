extends Area2D
## จุดเริ่มต่อสู้ เมื่อผู้เล่นเดินเข้าโซนนี้ จะขึ้นกล่องข้อความก่อน (ถ้าใส่ Prompt Text)
## กด E แล้วการต่อสู้ถึงจะเริ่ม เกิดครั้งเดียว
## ตั้งค่า: Encounter Id = ชื่อการต่อสู้ใน data/battle.json
##        Done Flag    = flag ที่ตั้งไว้เมื่อชนะ (ชนะแล้วจะไม่เกิดซ้ำ)
##        Prompt Text  = ข้อความที่ขึ้นก่อนเริ่มสู้ (ว่าง = เริ่มทันที)
## ลากวงกลมในหน้า 2D เพื่อปรับตำแหน่งและขนาดโซนได้

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"

@export var encounter_id := ""
@export var done_flag := ""
@export_multiline var prompt_text := ""

var _started := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if _started or body.name != "Player":
		return
	if done_flag != "" and GameState.has_flag(done_flag):
		return
	_started = true
	if prompt_text != "":
		DialogueBox.start("", [prompt_text])
		await DialogueBox.finished
	var battle := (load(BATTLE_SCENE) as PackedScene).instantiate()
	get_tree().current_scene.add_child(battle)
	battle.start(encounter_id)
