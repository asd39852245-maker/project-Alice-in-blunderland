extends Control
## ศัตรู 1 ตัวในฉากต่อสู้ ข้อมูลมาจาก data/battle.json
## ถ้าใส่ "sprite": "res://..." ในข้อมูลศัตรู จะแสดงรูปแทนสี่เหลี่ยม

var display_name := ""
var attack := 5
var hp := 1
var max_hp := 1
var alive := true

@onready var visual: Control = $Visual
@onready var body: ColorRect = $Visual/Body
@onready var sprite: TextureRect = $Visual/Sprite
@onready var name_label: Label = $NameLabel
@onready var hp_bar: ProgressBar = $HpBar
@onready var arrow: Label = $Arrow

func setup(data: Dictionary) -> void:
	display_name = str(data.get("name", "???"))
	attack = int(data.get("attack", 5))
	max_hp = int(data.get("hp", 10))
	hp = max_hp
	body.color = Color(str(data.get("color", "#888888")))
	var sprite_path := str(data.get("sprite", ""))
	if sprite_path != "" and ResourceLoader.exists(sprite_path):
		sprite.texture = load(sprite_path)
		sprite.show()
		body.hide()
	name_label.text = display_name
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	arrow.hide()

func set_arrow(on: bool) -> void:
	arrow.visible = on and alive

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	hp_bar.value = hp
	if hp <= 0:
		alive = false
		arrow.hide()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)

func hit_flash() -> void:
	var tw := create_tween()
	tw.tween_property(visual, "modulate", Color(3, 3, 3, 1), 0.05)
	tw.tween_property(visual, "position:x", 12.0, 0.04)
	tw.tween_property(visual, "position:x", -12.0, 0.04)
	tw.tween_property(visual, "position:x", 0.0, 0.04)
	tw.tween_property(visual, "modulate", Color.WHITE, 0.08)
	await tw.finished

func lunge() -> void:
	var tw := create_tween()
	tw.tween_property(visual, "position:y", 52.0, 0.12)
	tw.tween_property(visual, "position:y", 28.0, 0.12)
	await tw.finished
