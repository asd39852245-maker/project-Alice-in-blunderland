extends Control
## ศัตรู 1 ตัวในฉากต่อสู้ ข้อมูลมาจาก data/battle.json
## ใช้ sprite เป็นภาพ fallback และ SpriteFrames สำหรับภาพเคลื่อนไหว

var display_name := ""
var attack := 5
var hp := 1
var max_hp := 1
var alive := true

var _frames: SpriteFrames = null
var _anim := "idle"
var _idle_animation := "idle"
var _low_hp_animation := ""
var _low_hp_ratio := 0.5
var _low_phase_started := false
var _hurt_return_animation := "idle"
var _frame := 0
var _frame_time := 0.0
var _hurt_time_remaining := 0.0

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
	alive = true
	_idle_animation = str(data.get("animation", "idle"))
	_low_hp_animation = str(data.get("low_hp_animation", ""))
	_low_hp_ratio = clampf(float(data.get("low_hp_ratio", 0.5)), 0.0, 1.0)
	_low_phase_started = false
	_hurt_return_animation = _idle_animation
	_anim = _idle_animation
	_frame = 0
	_frame_time = 0.0
	_hurt_time_remaining = 0.0
	body.color = Color(str(data.get("color", "#888888")))
	sprite.modulate = Color(str(data.get("modulate", "#ffffff")))
	var frames_path := str(data.get("frames", ""))
	var sprite_path := str(data.get("sprite", ""))
	_frames = null
	if frames_path != "" and ResourceLoader.exists(frames_path):
		_frames = load(frames_path) as SpriteFrames
		if _frames and _frames.has_animation(_anim) and _frames.get_frame_count(_anim) > 0:
			sprite.texture = _frames.get_frame_texture(_anim, 0)
			_warm_figure_cache()
			_apply_sprite_fit()
			sprite.show()
			body.hide()
		else:
			_frames = null
	if _frames == null and sprite_path != "" and ResourceLoader.exists(sprite_path):
		sprite.texture = load(sprite_path)
		sprite.scale = Vector2.ONE
		sprite.pivot_offset = sprite.size * 0.5
		sprite.show()
		body.hide()
	name_label.text = display_name
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_text.text = "%d/%d" % [hp, max_hp]
	arrow.hide()
	_start_idle_motion()

func _start_idle_motion() -> void:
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
	if _anim == "hurt":
		_hurt_time_remaining = maxf(0.0, _hurt_time_remaining - delta)
		_advance_animation(delta)
		if _hurt_time_remaining <= 0.0:
			_set_animation(_hurt_return_animation)
		return
	_advance_animation(delta)

func _advance_animation(delta: float) -> void:
	var fps := _frames.get_animation_speed(_anim)
	var frame_count := _frames.get_frame_count(_anim)
	if fps <= 0.0 or frame_count <= 0:
		return
	_frame_time += delta
	var frame_duration := 1.0 / fps
	while _frame_time >= frame_duration:
		_frame_time -= frame_duration
		if _anim == "hurt":
			_frame = mini(_frame + 1, frame_count - 1)
		else:
			_frame = (_frame + 1) % frame_count
		sprite.texture = _frames.get_frame_texture(_anim, _frame)

func _set_animation(animation: String) -> void:
	if _frames == null or not _frames.has_animation(animation) or _frames.get_frame_count(animation) <= 0:
		return
	_anim = animation
	_frame = 0
	_frame_time = 0.0
	sprite.texture = _frames.get_frame_texture(_anim, _frame)
	_apply_sprite_fit()

## ภาพแต่ละชุดวาดบนผืนภาพคนละขนาด จึงปรับตาม "ตัวละครจริง" (ส่วนที่ไม่โปร่งใส)
## ให้ความสูงและตำแหน่งเท้าตรงกับท่ายืนปกติ ใช้เฉพาะศัตรูที่มีท่าเลือดต่ำ
var _figure_cache := {}

## อ่านขนาดตัวละครของทุกท่าไว้ตั้งแต่เริ่มฉาก ถ้าไปอ่านตอนโดนตีครั้งแรก
## เกมจะสะดุด และเวลาท่าโดนตีจะสั้นลงเพราะเฟรมถัดไปมี delta ยาว
func _warm_figure_cache() -> void:
	_figure_cache.clear()
	if _low_hp_animation == "" or _frames == null:
		return
	for animation in [_idle_animation, "hurt", _low_hp_animation]:
		_figure_metrics(animation)

func _figure_metrics(animation: String) -> Dictionary:
	if _figure_cache.has(animation):
		return _figure_cache[animation]
	var result := {}
	var tex := _frames.get_frame_texture(animation, 0) if _frames and _frames.has_animation(animation) else null
	if tex:
		var img := tex.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			var used := img.get_used_rect()
			if used.size.y > 0:
				result = {"used": used, "size": Vector2(img.get_width(), img.get_height())}
	_figure_cache[animation] = result
	return result

func _figure_on_screen(m: Dictionary) -> Dictionary:
	# TextureRect stretch_mode 5 = keep aspect, centred in sprite.size
	var tex_size: Vector2 = m["size"]
	var used: Rect2i = m["used"]
	var fit := minf(sprite.size.x / tex_size.x, sprite.size.y / tex_size.y)
	var origin := (sprite.size - tex_size * fit) * 0.5
	return {
		"height": used.size.y * fit,
		"feet": origin.y + used.end.y * fit,
		"center_x": origin.x + (used.position.x + used.size.x * 0.5) * fit,
	}

func _apply_sprite_fit() -> void:
	if _low_hp_animation == "" or _frames == null or not _frames.has_animation(_idle_animation):
		return
	if sprite.size.x <= 0.0 or sprite.size.y <= 0.0:
		return
	var ref_m := _figure_metrics(_idle_animation)
	var cur_m := _figure_metrics(_anim)
	if ref_m.is_empty() or cur_m.is_empty():
		return
	var ref := _figure_on_screen(ref_m)
	var cur := _figure_on_screen(cur_m)
	if cur["height"] <= 0.0:
		return
	var k: float = ref["height"] / cur["height"]
	sprite.pivot_offset = Vector2(cur["center_x"], cur["feet"])
	sprite.scale = Vector2.ONE * k
	sprite.position = Vector2(ref["center_x"] - cur["center_x"], ref["feet"] - cur["feet"])

func _check_low_hp_phase() -> void:
	if _low_phase_started or not alive or _low_hp_animation == "" or max_hp <= 0:
		return
	if hp >= float(max_hp) * _low_hp_ratio:
		return
	if _frames == null or not _frames.has_animation(_low_hp_animation) or _frames.get_frame_count(_low_hp_animation) <= 0:
		return
	_low_phase_started = true
	_hurt_return_animation = _low_hp_animation
	if _anim != "hurt":
		_set_animation(_low_hp_animation)
	AudioManager.play_sfx("horror_reveal")
	_play_low_phase_transition()

func _play_low_phase_transition() -> void:
	# แฟลชม่วงที่ตัวบอสเอง (self_modulate เพื่อไม่ทับสี modulate ของร่างร้าว)
	sprite.self_modulate = Color.WHITE
	var tween := create_tween()
	tween.tween_property(sprite, "self_modulate", Color(1.8, 1.0, 2.2), 0.08)
	tween.parallel().tween_property(visual, "position:x", 5.0, 0.04)
	tween.tween_property(visual, "position:x", -5.0, 0.04)
	tween.tween_property(visual, "position:x", 0.0, 0.05)
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.34)

func _play_hurt_animation() -> void:
	if not alive or _frames == null or not _frames.has_animation("hurt"):
		return
	if _frames.get_frame_count("hurt") <= 0:
		return
	_hurt_return_animation = _low_hp_animation if _low_phase_started else _idle_animation
	_set_animation("hurt")
	_hurt_time_remaining = 0.58

func set_arrow(on: bool) -> void:
	arrow.visible = on and alive

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	hp_text.text = "%d/%d" % [hp, max_hp]
	create_tween().tween_property(hp_bar, "value", float(hp), 0.35).set_trans(Tween.TRANS_SINE)
	if hp <= 0:
		alive = false
		_hurt_time_remaining = 0.0
		arrow.hide()
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.4)
	else:
		_check_low_hp_phase()
		if _anim != "hurt":
			_play_hurt_animation()

func hit_flash() -> void:
	_play_hurt_animation()
	var tween := create_tween()
	tween.tween_property(visual, "modulate", Color(3, 3, 3, 1), 0.05)
	tween.tween_property(visual, "position:x", 12.0, 0.04)
	tween.tween_property(visual, "position:x", -12.0, 0.04)
	tween.tween_property(visual, "position:x", 0.0, 0.04)
	tween.tween_property(visual, "modulate", Color.WHITE, 0.08)
	await tween.finished

func lunge() -> void:
	var tween := create_tween()
	tween.tween_property(visual, "position:y", 52.0, 0.12)
	tween.tween_property(visual, "position:y", 28.0, 0.12)
	await tween.finished
