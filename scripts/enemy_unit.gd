extends Control
## ศัตรู 1 ตัวในฉากต่อสู้ ข้อมูลมาจาก data/battle.json
## ใช้ sprite เป็นภาพ fallback และ SpriteFrames สำหรับภาพเคลื่อนไหว

var display_name := ""
var attack := 5
var _low_hp_attack := 0  # แรงตีหลังเลือดต่ำกว่าครึ่ง 0 = เท่าเดิม
var hp := 1
var max_hp := 1
var alive := true

var _frames: SpriteFrames = null
var _anim := "idle"
var _idle_animation := "idle"
var _low_hp_animation := ""
var _low_hp_ratio := 0.5
## ท่าเปลี่ยนร่างตอนเลือดต่ำกว่าครึ่ง เล่นครั้งเดียวก่อนเข้าท่ายืนใหม่ ("" = เปลี่ยนทันที)
var _low_start_animation := ""
var _low_phase_started := false
var _hurt_return_animation := "idle"
## true ขณะเล่นท่าครั้งเดียว (hurt / attack และ *_low) ค้างเฟรมสุดท้ายแล้วกลับท่ายืน
var _oneshot := false
## false = ทุกท่าวาดบนกรอบภาพเดียวกัน เท้าตรงกันอยู่แล้ว ไม่ต้องย่อ/เลื่อนให้ตรงท่ายืน
var _align_frames := true
## true = ภาพท่าโจมตีวาดบนผืนกว้างกว่าท่ายืน (เผื่อที่ให้เหวี่ยงแขน) ต้องปรับให้ตัวเท่าเดิม
var _wide_attack := false
## ขนาดตัวในฉากต่อสู้จาก battle.json (battle_scale) 1 = เท่ากรอบปกติ ขยายจากพื้นขึ้นไป เท้าอยู่ที่เดิม
var _battle_scale := 1.0
## เอฟเฟกต์เสริมจาก battle.json (ภาพอยู่ใน battle_fx.gd): attack_fx "scream" = คลื่นเสียงหัวเราะ, "slash" = รอยฟาดหมึกแดง, "snip" = กรรไกรงับ, "slam" / "plates" / "photo" / "cane" / "grin" ดู battle_fx.gd
## hit_fx "red" = แฟลชแดงตอนโดนตี
var _attack_fx := ""
var _hit_fx := ""
const BATTLE_FX := preload("res://scripts/battle_fx.gd")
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
@onready var shadow: Panel = $Shadow

func setup(data: Dictionary) -> void:
	display_name = str(data.get("name", "???"))
	attack = int(data.get("attack", 5))
	_low_hp_attack = int(data.get("low_hp_attack", 0))
	max_hp = int(data.get("hp", 10))
	hp = max_hp
	alive = true
	_idle_animation = str(data.get("animation", "idle"))
	_low_hp_animation = str(data.get("low_hp_animation", ""))
	_low_hp_ratio = clampf(float(data.get("low_hp_ratio", 0.5)), 0.0, 1.0)
	_low_phase_started = false
	_align_frames = bool(data.get("align_frames", true))
	_battle_scale = maxf(0.1, float(data.get("battle_scale", 1.0)))
	shadow.pivot_offset = shadow.size * 0.5
	shadow.scale = Vector2.ONE * _battle_scale
	shadow.visible = bool(data.get("shadow", true))  # false = เงาวาดอยู่ในภาพแล้ว
	_low_start_animation = str(data.get("low_hp_start", ""))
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
			_wide_attack = _has_wide_attack()
			_warm_figure_cache()
			_apply_sprite_fit()
			sprite.show()
			body.hide()
		else:
			_frames = null
	if _frames == null and sprite_path != "" and ResourceLoader.exists(sprite_path):
		sprite.texture = load(sprite_path)
		sprite.pivot_offset = _floor_pivot()
		sprite.scale = Vector2.ONE * _battle_scale
		sprite.show()
		body.hide()
	name_label.text = display_name
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_text.text = "%d/%d" % [hp, max_hp]
	arrow.move_to_front()  # ตัวที่ขยายใหญ่สูงถึงแถบข้อความ ลูกศรจึงต้องทับอยู่บนผม ไม่อยู่หลังตัว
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
	if _frames == null or not _needs_fit():
		return
	for animation in [_idle_animation, "hurt", _low_hp_animation, "attack", "attack_low"]:
		_figure_metrics(animation)

func _needs_fit() -> bool:
	return _align_frames and (_low_hp_animation != "" or _wide_attack)

func _has_wide_attack() -> bool:
	if not _frames.has_animation("attack") or _frames.get_frame_count("attack") <= 0:
		return false
	return _frames.get_frame_texture("attack", 0).get_size() != _frames.get_frame_texture(_idle_animation, 0).get_size()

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

## จุดกลางของพื้นกรอบภาพ ใช้เป็นจุดหมุนตอนขยาย
func _floor_pivot() -> Vector2:
	return Vector2(sprite.size.x * 0.5, sprite.size.y)

func _apply_sprite_fit() -> void:
	sprite.pivot_offset = _floor_pivot()
	sprite.scale = Vector2.ONE * _battle_scale
	sprite.position = Vector2.ZERO
	if not _needs_fit():
		return
	if _frames == null or not _frames.has_animation(_idle_animation):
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
	sprite.scale = Vector2.ONE * k * _battle_scale
	sprite.position = Vector2(ref["center_x"] - cur["center_x"], ref["feet"] - cur["feet"])

func _check_low_hp_phase() -> void:
	if _low_phase_started or not alive or _low_hp_animation == "" or max_hp <= 0:
		return
	if hp >= float(max_hp) * _low_hp_ratio:
		return
	if _frames == null or not _frames.has_animation(_low_hp_animation) or _frames.get_frame_count(_low_hp_animation) <= 0:
		return
	_low_phase_started = true
	if _low_hp_attack > 0:
		attack = _low_hp_attack
	_hurt_return_animation = _low_hp_animation
	if play_once(_low_start_animation) <= 0.0 and not _oneshot:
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

## เล่นท่าครั้งเดียว (เช่น คำราม) แล้วกลับท่ายืน คืนความยาวเป็นวินาที 0 = ไม่มีท่านี้
func play_once(base: String) -> float:
	var animation := "" if base == "" or not alive else _phase_animation(base)
	if animation == "" or _frames.get_animation_speed(animation) <= 0.0:
		return 0.0
	_hurt_return_animation = _low_hp_animation if _low_phase_started else _idle_animation
	_set_animation(animation, true)
	_hurt_time_remaining = _frames.get_frame_count(animation) / _frames.get_animation_speed(animation)
	return _hurt_time_remaining

## กำลังเปลี่ยนร่างอยู่ ฉากต่อสู้รอให้จบก่อนถึงตาถัดไป
func is_changing() -> bool:
	return _oneshot and _low_start_animation != "" and _anim == _low_start_animation

func change_time_left() -> float:
	return _hurt_time_remaining if is_changing() else 0.0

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
		if not _is_hurting() and not is_changing():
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

## เวลาตั้งแต่เริ่ม lunge() จนถึงตอนโดนตัว (วงจังหวะใช้คำนวณว่าต้องปิดตอนไหน)
func lunge_duration() -> float:
	var animation := _phase_animation("attack")
	var attack_time := 0.0
	if animation != "" and _frames.get_animation_speed(animation) > 0.0:
		attack_time = _frames.get_frame_count(animation) / _frames.get_animation_speed(animation)
	return maxf(0.0, attack_time - 0.3) + 0.24

func is_low_phase() -> bool:
	return _low_phase_started

func lunge() -> void:
	var attack_time := _play_attack_animation()
	_play_attack_fx(maxf(0.0, attack_time - 0.3))
	var tween := create_tween()
	if attack_time > 0.0:
		# มีท่าโจมตี: ง้างก่อนแล้วค่อยพุ่งตอนฟัน (ช่วงท้ายของท่า)
		tween.tween_interval(maxf(0.0, attack_time - 0.3))
	tween.tween_property(visual, "position:y", 52.0, 0.12)
	tween.tween_property(visual, "position:y", 28.0, 0.12)
	await tween.finished

## สีแดงที่ตัวภาพเอง (self_modulate) แล้วจางกลับสีปกติ
func _pulse_red(color: Color, fade: float) -> void:
	sprite.self_modulate = color
	var tween := create_tween()
	tween.tween_property(sprite, "self_modulate", Color.WHITE, fade).set_trans(Tween.TRANS_SINE)

## จำนวนวินาทีที่รอยฟาดช่วงเลือดต่ำ (ฟาดสองครั้งไขว้กัน) เริ่มก่อนจังหวะพุ่ง
const SLASH_LOW_LEAD := 0.2

## เอฟเฟกต์ตอนโจมตี เริ่มหลัง delay วินาที (จังหวะเดียวกับที่ตัวเริ่มพุ่ง)
func _play_attack_fx(delay: float) -> void:
	if not alive or _attack_fx == "":
		return
	var kind := _attack_fx
	if kind == "slash" and _low_phase_started:
		kind = "slash_low"
		delay = maxf(0.0, delay - SLASH_LOW_LEAD)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(_spawn_attack_fx.bind(kind))

func _spawn_attack_fx(kind: String) -> void:
	if not alive:
		return
	var fx := BATTLE_FX.new()
	fx.name = "AttackFx"
	visual.add_child(fx)  # อยู่ใน Visual จึงพุ่งไปพร้อมตัว และอยู่ใต้ชื่อ/หลอดเลือด
	if kind == "scream":
		_pulse_red(Color(1.7, 0.7, 1.1), 0.45)
		fx.position = Vector2(visual.size.x * 0.5, visual.size.y * 0.48)
	else:
		fx.position = Vector2(visual.size.x * 0.5, visual.size.y * 0.5)
	fx.play(kind)

## ชื่อเอฟเฟกต์ที่ขึ้นบนตัวอลิซตอนโดนตี ("" = ไม่มี)
func impact_fx() -> String:
	return "" if _attack_fx == "" else _attack_fx + "_hit"
