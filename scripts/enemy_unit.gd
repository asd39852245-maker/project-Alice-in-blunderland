extends Control
## ศัตรู 1 ตัวในฉากต่อสู้ ข้อมูลมาจาก data/battle.json
## ถ้าใส่ "sprite": "res://...png" จะแสดงรูปนิ่งแทนสี่เหลี่ยม
## ถ้าใส่ "frames": "res://...tres" (SpriteFrames) จะเล่นอนิเมชันวนซ้ำแทน
##   ชื่ออนิเมชันตั้งด้วย "animation" (ค่าเริ่มต้น "idle")
## - ตัวหายใจขึ้นลงช้า ๆ มีเงาใต้เท้า หลอด HP กรอบทองพร้อมตัวเลข

var display_name := ""
var attack := 5
var hp := 1
var max_hp := 1
var alive := true

var _frames: SpriteFrames = null
var _anim := "idle"
var _frame := 0
var _frame_time := 0.0

@onready var visual: Control = $Visual
@onready var body: ColorRect = $Visual/Body
@onready var sprite: TextureRect = $Visual/Sprite
@onready var name_label: Label = $NameLabel
@onready var hp_bar: ProgressBar = $HpBar
@onready var arrow: Label = $Arrow
@onready var hp_text: Label = $HpText

func setup(data: Dictionary) -> void:
	display_name = str(data.get("name", "???"))
	attack = int(data.get("attack", 5))
	max_hp = int(data.get("hp", 10))
	hp = max_hp
	body.color = Color(str(data.get("color", "#888888")))
	var frames_path := str(data.get("frames", ""))
	var sprite_path := str(data.get("sprite", ""))
	if frames_path != "" and ResourceLoader.exists(frames_path):
		_frames = load(frames_path) as SpriteFrames
		_anim = str(data.get("animation", "idle"))
		if _frames and _frames.has_animation(_anim) and _frames.get_frame_count(_anim) > 0:
			sprite.texture = _frames.get_frame_texture(_anim, 0)
			sprite.show()
			body.hide()
		else:
			_frames = null
	elif sprite_path != "" and ResourceLoader.exists(sprite_path):
		sprite.texture = load(sprite_path)
		sprite.show()
		body.hide()
	name_label.text = display_name
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_text.text = "%d/%d" % [hp, max_hp]
	arrow.hide()
	_start_idle_motion()

func _start_idle_motion() -> void:
	# หายใจ: ยืดตัวขึ้นนิดหน่อยจากเท้า (แต่ละตัวจังหวะไม่ตรงกัน)
	var breathe := create_tween().set_loops()
	breathe.tween_interval(randf_range(0.0, 0.6))
	breathe.tween_property(visual, "scale", Vector2(0.985, 1.03), 1.3).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(visual, "scale", Vector2.ONE, 1.3).set_trans(Tween.TRANS_SINE)
	var bob := create_tween().set_loops()
	bob.tween_property(arrow, "position:y", 6.0, 0.4).set_trans(Tween.TRANS_SINE)
	bob.tween_property(arrow, "position:y", 0.0, 0.4).set_trans(Tween.TRANS_SINE)

func _process(delta: float) -> void:
	if _frames == null or not alive:
		return
	var fps := _frames.get_animation_speed(_anim)
	if fps <= 0.0:
		return
	_frame_time += delta
	if _frame_time >= 1.0 / fps:
		_frame_time = 0.0
		_frame = (_frame + 1) % _frames.get_frame_count(_anim)
		sprite.texture = _frames.get_frame_texture(_anim, _frame)

func set_arrow(on: bool) -> void:
	arrow.visible = on and alive

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	hp_text.text = "%d/%d" % [hp, max_hp]
	create_tween().tween_property(hp_bar, "value", float(hp), 0.35).set_trans(Tween.TRANS_SINE)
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
