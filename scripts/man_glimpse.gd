extends Sprite2D
## ผู้ชายใส่หมวกที่เห็นแค่แวบเดียวในแต่ละบท (นอกหน้าต่าง หลังบานเกล็ด ในกระจก)
## ยืนนิ่งอยู่จนอลิซเดินเข้าใกล้ แล้วหายไป ไม่กลับมาอีก ไม่มีใครพูดถึง ให้ผู้เล่นสังเกตเอง

@export var player_path := NodePath("../WorldSort/Player")
@export var seen_flag := ""
@export var watch_point := Vector2.ZERO  ## จุดบนพื้นใกล้หน้าต่างหรือกระจก
@export var near := 200.0
## ไม่โผล่ถ้าบทนี้จบแล้ว
@export var over_flag := ""

var _leaving := false

func _ready() -> void:
	if GameState.has_flag(seen_flag) or (over_flag != "" and GameState.has_flag(over_flag)):
		queue_free()

func _process(_delta: float) -> void:
	if _leaving or DialogueBox.active:
		return
	var player := get_node_or_null(player_path) as Node2D
	if player == null or player.global_position.distance_to(watch_point) > near:
		return
	_leaving = true
	GameState.set_flag(seen_flag)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)
