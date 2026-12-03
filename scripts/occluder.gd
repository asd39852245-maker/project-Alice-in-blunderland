extends Sprite2D
## ของในฉากที่ "บัง" ตัวละครเมื่อเดินไปอยู่ข้างหลัง (เช่น โต๊ะ เก้าอี้ ราว)
## ใช้ภาพที่ตัดเฉพาะตัวของ (พื้นหลังโปร่งใส) วางทับตำแหน่งเดิมในภาพห้องพอดี
## - ตัวละครอยู่ข้างหน้า: วาดภาพนี้ใต้ตัวละคร (ตัวละครทับของ)
## - ตัวละครอยู่ข้างหลัง (เท้าอยู่เหนือ Front Line): วาดภาพนี้ทับตัวละคร
## Front Line = ขอบหน้าของฐานของบนพื้น จุดเรียงจากซ้ายไปขวา (พิกัดเดียวกับภาพห้อง)
## ถ้ายังไม่ได้ใส่ texture ในช่อง Texture จะลองโหลดจาก Texture File ให้อัตโนมัติ

@export_file("*.png") var texture_file := ""
@export var front_line := PackedVector2Array()
@export var player_path := NodePath("../Player")

var _player: Node2D

func _ready() -> void:
	if texture == null and texture_file != "" and ResourceLoader.exists(texture_file):
		texture = load(texture_file)
	if texture == null:
		push_warning("Occluder %s: ยังไม่มีภาพ (%s)" % [name, texture_file])
	_player = get_node_or_null(player_path) as Node2D
	z_index = -9

func _process(_delta: float) -> void:
	if _player == null or front_line.size() < 2:
		return
	z_index = 1 if _is_behind(_player.global_position) else -9

func _is_behind(p: Vector2) -> bool:
	if p.x < front_line[0].x or p.x > front_line[front_line.size() - 1].x:
		return false
	for i in front_line.size() - 1:
		var a := front_line[i]
		var b := front_line[i + 1]
		if p.x >= a.x and p.x <= b.x:
			var t := 0.0 if b.x == a.x else (p.x - a.x) / (b.x - a.x)
			return p.y < lerpf(a.y, b.y, t)
	return false
