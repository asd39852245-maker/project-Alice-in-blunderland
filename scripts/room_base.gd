extends Node2D
## สคริปต์กลางของห้องทั่วไป (ห้องว่าง ห้องครัว ฯลฯ)
## - วางตัวละครที่จุดเกิดใน Spawns/ ตามชื่อที่ทางออกก่อนหน้าส่งมา
##   ถ้าไม่มีชื่อ จะใช้จุด default_spawn (Spawn_Default)
## - ตั้งขอบเขตกล้องตามขนาดภาพพื้นหลังอัตโนมัติ
## โครงที่ต้องมีในฉาก: Background (Sprite2D), Spawns (Node2D ที่มี Marker2D), Player

@export var default_spawn := "Spawn_Default"

func _ready() -> void:
	var player := $Player as CharacterBody2D
	var spawn_name := str(GameState.get_value("spawn", ""))
	var marker: Node2D = null
	if spawn_name != "":
		marker = get_node_or_null("Spawns/" + spawn_name) as Node2D
	if marker == null:
		marker = get_node_or_null("Spawns/" + default_spawn) as Node2D
	if marker:
		player.global_position = marker.global_position
	GameState.set_value("spawn", "")

	var cam := player.get_node("Camera2D") as Camera2D
	var bg := $Background as Sprite2D
	if bg.texture:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = bg.texture.get_width()
		cam.limit_bottom = bg.texture.get_height()
	cam.reset_smoothing()
