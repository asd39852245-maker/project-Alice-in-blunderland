extends Area2D
## รอยยิ้มหนึ่งอันในเกมหารอยยิ้ม (สร้างจาก alley_grins.gd)

signal chosen(index: int)

const TEXTURE := preload("res://assets/characters/cheshire/cheshire_vanish_10.png")
const GOLD := Color(1.0, 0.84, 0.4)

var index := 0
var _sprite: Sprite2D
var _bell: Label
var _clock := 0.0

func setup(number: int) -> void:
	index = number
	name = "Grin%d" % number
	set_meta("prompt_at", Vector2(0, -128.8))
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 46.0
	shape.shape = circle
	add_child(shape)
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.texture = TEXTURE
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(3.36, 3.36)
	_sprite.position = Vector2(0, -86.8)
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_sprite.material = bright
	add_child(_sprite)
	_bell = Label.new()
	_bell.name = "Bell"
	_bell.text = "กริ๊ง"
	_bell.size = Vector2(120, 34)
	_bell.position = Vector2(-60, -40)  # ใต้รอยยิ้ม ข้างบนโดนกล่องเป้าหมายบัง
	_bell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bell.add_theme_font_size_override("font_size", 24)
	_bell.add_theme_color_override("font_color", GOLD)
	_bell.add_theme_color_override("font_outline_color", Color.BLACK)
	_bell.add_theme_constant_override("outline_size", 7)
	_bell.material = bright
	_bell.hide()
	add_child(_bell)
	modulate.a = 0.0

func _process(delta: float) -> void:
	_clock += delta
	_sprite.position.y = -62.0 + 4.0 * sin(_clock * 2.4 + index * 1.7)

func set_open(on: bool) -> void:
	if on:  # ใช้กลุ่ม ไม่ใช้ monitorable: อลิซอาจยืนอยู่ตรงนี้พอดีตอนเปิด
		add_to_group("interactable")
	else:
		remove_from_group("interactable")

func appear() -> void:
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)

func leave() -> void:
	create_tween().tween_property(self, "modulate:a", 0.0, 0.5)

func ring() -> void:
	AudioManager.play_sfx("music_box_chime", 2.0)
	_bell.show()
	var tween := create_tween()
	tween.tween_property(_sprite, "self_modulate", GOLD, 0.12)
	tween.tween_property(_sprite, "self_modulate", Color.WHITE, 0.5)
	tween.tween_interval(0.15)
	await tween.finished
	_bell.hide()

func get_prompt() -> String:
	return "จับรอยยิ้ม"

func interact(_player: Node) -> void:
	chosen.emit(index)
