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
## true ขณะเล่นท่าครั้งเดียว (hurt / attack และ *_low) ค้างเฟรมสุดท้ายแล้วกลับท่ายืน
var _oneshot := false
## false = ทุกท่าวาดบนกรอบภาพเดียวกัน เท้าตรงกันอยู่แล้ว ไม่ต้องย่อ/เลื่อนให้ตรงท่ายืน
var _align_frames := true
## เอฟเฟกต์เสริมจาก battle.json: attack_fx "scream" = วงคลื่นเสียงแดงตอนโจมตี, hit_fx "red" = แฟลชแดงตอนโดนตี
var _attack_fx := ""
var _hit_fx := ""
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
	_align_frames = bool(data.get("align_frames", true))
	_attack_fx = str(data.get("attack_fx", ""))
	_hit_fx = str(data.get("hit_fx", ""))
	sprite.self_modulate = Color.WHITE
	_oneshot = false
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
	if _oneshot:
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
		if _oneshot:
			_frame = mini(_frame + 1, frame_count - 1)
		else:
			_frame = (_frame + 1) % frame_count
		sprite.texture = _frames.get_frame_texture(_anim, _frame)

func _set_animation(animation: String, oneshot := false) -> void:
	if _frames == null or not _frames.has_animation(animation) or _frames.get_frame_count(animation) <= 0:
		return
	_oneshot = oneshot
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
	if _low_hp_animation == "" or _frames == null or not _align_frames:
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
	if not _align_frames:
		sprite.scale = Vector2.ONE
		sprite.position = Vector2.ZERO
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
	if not _oneshot:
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

## ชื่อท่าตามเฟส: ช่วงเลือดต่ำใช้ "<ชื่อ>_low" ถ้ามี (เช่น attack_low / hurt_low) ไม่มีก็ใช้ท่าปกติ
func _phase_animation(base: String) -> String:
	if _frames == null:
		return ""
	var low := base + "_low"
	if _low_phase_started and _frames.has_animation(low) and _frames.get_frame_count(low) > 0:
		return low
	if _frames.has_animation(base) and _frames.get_frame_count(base) > 0:
		return base
	return ""

func _is_hurting() -> bool:
	return _oneshot and _anim.begins_with("hurt")

func _play_hurt_animation() -> void:
	if not alive:
		return
	var animation := _phase_animation("hurt")
	if animation == "":
		return
	_hurt_return_animation = _low_hp_animation if _low_phase_started else _idle_animation
	_set_animation(animation, true)
	_hurt_time_remaining = 0.58

## ท่าโจมตี (ถ้ามี) เล่นครั้งเดียวแล้วกลับท่ายืน คืนค่าความยาวท่าเป็นวินาที (0 = ไม่มีท่า)
func _play_attack_animation() -> float:
	if not alive:
		return 0.0
	var animation := _phase_animation("attack")
	if animation == "":
		return 0.0
	var fps := _frames.get_animation_speed(animation)
	if fps <= 0.0:
		return 0.0
	_hurt_return_animation = _low_hp_animation if _low_phase_started else _idle_animation
	_set_animation(animation, true)
	_hurt_time_remaining = _frames.get_frame_count(animation) / fps
	return _hurt_time_remaining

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
		if not _is_hurting():
			_play_hurt_animation()

func hit_flash() -> void:
	_play_hurt_animation()
	var flash := Color(3, 3, 3, 1)
	if _hit_fx == "red":
		flash = Color(2.2, 0.6, 0.6, 1)
		_pulse_red(Color(1.4, 0.5, 0.55), 0.5)
	var tween := create_tween()
	tween.tween_property(visual, "modulate", flash, 0.05)
	tween.tween_property(visual, "position:x", 12.0, 0.04)
	tween.tween_property(visual, "position:x", -12.0, 0.04)
	tween.tween_property(visual, "position:x", 0.0, 0.04)
	tween.tween_property(visual, "modulate", Color.WHITE, 0.08)
	await tween.finished

func lunge() -> void:
	var attack_time := _play_attack_animation()
	var tween := create_tween()
	if attack_time > 0.0:
		# มีท่าโจมตี: ง้างก่อนแล้วค่อยพุ่งตอนฟัน (ช่วงท้ายของท่า)
		tween.tween_interval(maxf(0.0, attack_time - 0.3))
	if _attack_fx == "scream":
		tween.tween_callback(_play_scream_fx)
	tween.tween_property(visual, "position:y", 52.0, 0.12)
	tween.tween_property(visual, "position:y", 28.0, 0.12)
	await tween.finished

## สีแดงที่ตัวภาพเอง (self_modulate) แล้วจางกลับสีปกติ
func _pulse_red(color: Color, fade: float) -> void:
	sprite.self_modulate = color
	var tween := create_tween()
	tween.tween_property(sprite, "self_modulate", Color.WHITE, fade).set_trans(Tween.TRANS_SINE)

## คลื่นเสียงกรีดร้อง: วงแหวนแดง 3 วงขยายออกจากกลางตัวแล้วจางหาย
func _play_scream_fx() -> void:
	if not alive:
		return
	_pulse_red(Color(2.0, 0.5, 0.55), 0.35)
	var center := Vector2(size.x * 0.5 if size.x > 0.0 else 95.0, visual.position.y + visual.size.y * 0.48)
	for i in 3:
		var ring := Panel.new()
		ring.name = "ScreamRing%d" % i
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_border_width_all(4 - i)
		style.border_color = Color(1.0, 0.12 + 0.06 * i, 0.14, 0.95)
		style.set_corner_radius_all(512)
		style.anti_aliasing = false
		ring.add_theme_stylebox_override("panel", style)
		add_child(ring)
		move_child(ring, visual.get_index() + 1)  # ทับตัวศัตรูแต่อยู่ใต้ชื่อ/หลอดเลือด
		var grow := func(r: float) -> void:
			ring.size = Vector2(r * 2.0, r * 1.5)
			ring.position = center - ring.size * 0.5
		grow.call(18.0)
		ring.modulate.a = 0.0
		var tween := ring.create_tween()
		tween.tween_interval(0.09 * i)
		tween.tween_property(ring, "modulate:a", 1.0, 0.03)
		tween.tween_method(grow, 18.0, 125.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(ring, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
		tween.tween_callback(ring.queue_free)
