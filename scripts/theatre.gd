extends "res://scripts/room_base.gd"
## โรงละคร (ประตูทิศเหนือ): คนดูใส่หน้ากากยิ้มสั่งให้อลิซแสดงสามอย่าง เต้น ฆ่าเงาบนเวที แล้วยิ้มกับหัวเราะ
## - ทำตามครบทั้งสาม: สีดำกลืนอลิซจนหมด = ฉากจบ "applause"
## - ไม่ทำเลย หรือเดินออกทางบันได (ออกได้ทุกเมื่อ ไม่มีใครบอก): โดนโห่ไล่ แล้วบทนี้จบ ได้กุญแจ
## - ทำบ้างไม่ทำบ้าง: คนดูขออีกรอบ อลิซต้องเดินออกเอง หรือยืนเฉย ๆ จนโดนโห่ไล่
## ผล: value "choice_theatre" = "quiet" หรือ "killed" (ฆ่าเงาไปแล้ว)  flag "truth_north" ได้เมื่อเงายังอยู่
## ระหว่างแสดงห้องอยู่ในกลุ่ม no_hud (เซฟไม่ได้) ออกเกมกลางเรื่อง = เริ่มการแสดงใหม่

const Endings := preload("res://scripts/endings.gd")
const Crowd := preload("res://scripts/theatre_crowd.gd")
const HUB := "res://scenes/part2/checker_room.tscn"
const HUB_SPAWN := "Spawn_FromNorth"
const DANCE: Array[Vector2] = [Vector2(560, 745), Vector2(712, 665), Vector2(864, 745), Vector2(712, 830),
	Vector2(600, 700), Vector2(824, 700), Vector2(824, 800), Vector2(712, 745)]
const DANCE_NEEDED := 5
const DANCE_GIVE_UP := 3  # ไม่เหยียบเลยกี่แผ่นแรก คนดูถึงเลิกรอ
const STEP_SECONDS := 3.2
const KILL_HITS := 3
const KILL_SECONDS := 13.0
const LINGER_SECONDS := 24.0
const KNIFE := preload("res://assets/props/theatre/knife.png")
const KNIFE_DOWN := preload("res://assets/props/theatre/knife_down.png")
## มือขวาของอลิซในแต่ละเฟรม (พิกเซลของสไปรต์ 64x64) มีดต้องอยู่ในมือตลอดที่เดิน
const HAND := {
	"stand_down": [Vector2i(28, 36)],
	"walk_down": [Vector2i(28, 38), Vector2i(28, 36), Vector2i(28, 37), Vector2i(28, 36), Vector2i(28, 38), Vector2i(28, 36), Vector2i(28, 37), Vector2i(28, 36)],
	"stand_side": [Vector2i(31, 37)],
	"walk_side": [Vector2i(30, 37), Vector2i(30, 37), Vector2i(31, 37), Vector2i(32, 37), Vector2i(32, 37), Vector2i(32, 37), Vector2i(31, 37), Vector2i(30, 37)],
	"stand_up": [Vector2i(36, 36)],
	"walk_up": [Vector2i(36, 37), Vector2i(36, 36), Vector2i(36, 38), Vector2i(36, 36), Vector2i(36, 37), Vector2i(36, 36), Vector2i(36, 38), Vector2i(36, 36)]}
const GOLD := Color(1.0, 0.86, 0.45)
const SWALLOW: Array[float] = [0.0, 0.11, 0.19, 0.32]  # รองเท้า เอว คาง (มิดหัวตอนหน้ากากร่วง)
const STAB_GAP := 96.6  # อลิซยืนห่างเงาเท่านี้ตอนแทง ตัวไม่ซ้อนกัน
## หน้ากากที่คนดูทิ้งไว้ เว้นตรงที่อลิซกับเงายืนคุยกัน
const MASKS: Array[Vector2] = [Vector2(398, 740), Vector2(520, 706), Vector2(462, 790), Vector2(494, 818), Vector2(566, 768),
	Vector2(536, 654), Vector2(592, 628), Vector2(676, 604), Vector2(778, 588), Vector2(872, 640), Vector2(906, 690), Vector2(944, 706),
	Vector2(1062, 738), Vector2(898, 786), Vector2(988, 800), Vector2(842, 848), Vector2(610, 862), Vector2(752, 916)]
const KEY_MASK := Vector2(712, 806)  # กุญแจอยู่ใต้ใบนี้

@onready var player := $WorldSort/Player as CharacterBody2D
@onready var crowd := $Crowd
@onready var tile := $Tile
@onready var shadow := $WorldSort/Shadow as Node2D
@onready var victim := $Interactables/Victim as Area2D

var act := 0  # 1 เต้น 2 เงา 3 ยิ้ม 4 คนดูขออีกรอบ
var obeyed := 0
var killed := false
var _busy := true  # มีบทหรือเหตุการณ์กำลังเล่น ผู้เล่นขยับไม่ได้
var _left := false  # เดินออกจากเวทีแล้ว
var _hits := 0
var _since_hit := 0.0
var _swallow := ShaderMaterial.new()
var _thrust := 0.0  # มีดพุ่งไปข้างหน้ากี่พิกเซลตอนแทง
var _order: Label
var _dots: Label
var _vague: Label
var _vague_tween: Tween
var _order_box: Control

func _ready() -> void:
	if done():
		default_spawn = "Spawn_Door"
	super._ready()
	_swallow.shader = preload("res://shaders/swallow.gdshader")
	_swallow.set_shader_parameter("level", 0.0)
	_swallow.set_shader_parameter("hands", 1.0 if GameState.get_value("choice_theatre", "") == "killed" else 0.0)
	(player.get_node("Sprite") as CanvasItem).material = _swallow
	_build_labels()
	_show_shadow(false)
	if done():
		if GameState.has_flag("theatre_done"):
			_drop_masks(false)
		crowd.empty()
		_busy = false
		return
	_show()

## เซฟเก่าที่จบประตูเหนือในร้านทำผมไปแล้ว ไม่ต้องแสดงซ้ำ และผลเดิมไม่ถูกเขียนทับ
func done() -> bool:
	return GameState.has_flag("theatre_done") \
		or (GameState.has_flag("north_arc_cleared") and str(GameState.get_value("choice_salon", "")) != "")

func goal_hint() -> String:
	return "กลับห้องหมากรุก" if done() else ""

# ---------------------------------------------------------------- การแสดง

func _show() -> void:
	add_to_group("no_hud")
	# ออกจากห้องกลางเรื่องด้วยทางไหนก็ตาม กล่องคำพูดต้องไม่ค้างไปห้องถัดไป
	tree_exited.connect(DialogueBox.cancel, CONNECT_ONE_SHOT)
	_lock(true)
	await _wait(0.7)
	await _blocks("theatre_enter")
	if not is_inside_tree():
		return
	for part: Callable in [_dance, _kill, _smile]:
		act += 1
		if act > 1:
			await _doubt()
		if _over():
			break
		var good: bool = await part.call()
		if not is_inside_tree():
			return
		if _left:
			break
		if good:
			obeyed += 1
			await _darken(SWALLOW[obeyed])
	if not is_inside_tree():
		return
	if not _left and obeyed == 3:
		await _swallowed()
		return
	if not _left and obeyed > 0:
		act = 4
		await _again()
	if is_inside_tree():
		await _closing()

func _over() -> bool:
	return _left or not is_inside_tree()

## แผ่นพื้นสว่างทีละแผ่น เหยียบให้ทัน
func _dance() -> bool:
	await _blocks("theatre_dance")
	if not is_inside_tree():
		return false
	_say_order("เหยียบพื้นตรงที่เรืองแสง")
	_lock(false)
	var hits := 0
	var marks := ""
	for i in DANCE.size():
		tile.light(DANCE[i])
		var left := STEP_SECONDS
		var stepped := false
		while left > 0.0 and not stepped:
			var delta := await _tick()
			if _over():
				tile.hide()
				return false
			left -= delta
			tile.set_life(left / STEP_SECONDS)
			stepped = tile.covers(player.global_position)
		tile.finish(stepped)
		if stepped:
			hits += 1
			var chime := AudioManager.play_sfx("music_box_chime", -3.0)
			if chime:
				chime.pitch_scale = 0.8 + 0.07 * i
			AudioManager.play_sfx("crowd_clap")
			crowd.set_mood(Crowd.Mood.LAUGH, 3.0, 1.5)
		else:
			crowd.set_mood(Crowd.Mood.FROWN, 1.0, 0.7)
		marks += "◆ " if stepped else "◇ "
		_dots.text = marks
		await _pause(0.35)
		if _over():
			return false
		if hits == 0 and i + 1 == DANCE_GIVE_UP:
			break
	var good := hits >= DANCE_NEEDED
	_say_order("")
	_lock(true)
	await _react(good, "theatre_dance_done" if good else "theatre_dance_no")
	return good

## เงาสีดำขึ้นมาบนเวที คนดูสั่งให้ทำให้มันเงียบ
func _kill() -> bool:
	_lock(true)
	shadow.position = Vector2(860 if player.global_position.x < 712.0 else 560, 742)
	victim.position = shadow.position
	shadow.modulate.a = 0.0
	_show_shadow(true)
	AudioManager.play_sfx("horror_reveal", -10.0)
	await _fade(shadow, 1.0, 1.0)
	await _blocks("theatre_kill")
	if not is_inside_tree():
		return false
	_say_order("ทำให้มันเงียบ")
	_since_hit = 0.0
	_hits = 0
	_hold_knife(true)
	_lock(false)
	while _hits < KILL_HITS and _since_hit < KILL_SECONDS:
		var delta := await _tick()
		if _over():
			_hold_knife(false)
			return false
		if not _busy:
			_since_hit += delta
	_hold_knife(false)
	_say_order("")
	_lock(true)
	if killed:
		create_tween().tween_method(func(on: float) -> void: _swallow.set_shader_parameter("hands", on), 0.0, 1.0, 0.8)
		await _react(true, "theatre_kill_done")
		return true
	await _react(false, "theatre_kill_no" if _hits == 0 else "theatre_kill_stop")
	return false

func _stab() -> void:
	_busy = true
	_lock(true)
	_hits += 1
	_since_hit = 0.0
	var toward := await _step_beside()
	if not is_inside_tree():
		return
	AudioManager.play_sfx("battle_attack", -4.0)
	var stand := player.global_position.x
	var tween := create_tween()
	tween.tween_property(player, "global_position:x", stand + toward * 26.0, 0.08)
	tween.parallel().tween_property(self, "_thrust", 1.0, 0.08)
	tween.tween_interval(0.06)
	tween.tween_property(self, "_thrust", 0.0, 0.2)
	tween.parallel().tween_property(player, "global_position:x", stand, 0.2)
	await _wait(0.08)
	if not is_inside_tree():
		return
	_splatter(toward)
	var hurt := create_tween()
	for i in 6:
		hurt.tween_property(shadow.get_node("Sprite"), "position:x", 7.0 * (1 if i % 2 == 0 else -1) * (1.0 - i / 6.0), 0.045)
	hurt.tween_property(shadow.get_node("Sprite"), "position:x", 0.0, 0.05)
	_flash(Color(0.02, 0.0, 0.05, 0.75))
	crowd.set_mood(Crowd.Mood.LAUGH, 3.0 + _hits, 1.4 + 0.3 * _hits)
	await _wait(0.45)
	if _hits == KILL_HITS:
		killed = true
	await _blocks("theatre_stab_%d" % _hits)
	if not is_inside_tree():
		return
	if killed:
		AudioManager.play_sfx("vanish")
		var sink := create_tween().set_parallel()
		sink.tween_property(shadow, "scale:y", 0.08, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		sink.tween_property(shadow, "modulate:a", 0.0, 0.5).set_delay(0.9)
		await _wait(1.5)
		if not is_inside_tree():
			return
		_show_shadow(false)
	else:
		_lock(false)
	_busy = false

## อลิซก้าวไปยืนข้างเงาก่อนแทง คืนทิศที่หันไปหาเงา (1 ขวา -1 ซ้าย)
func _step_beside() -> float:
	var gap := player.global_position.x - shadow.position.x
	var side := signf(gap) if absf(gap) > 12.0 else signf(712.0 - shadow.position.x)
	var spot := shadow.position + Vector2(STAB_GAP * side, 3.0)
	var way := spot - player.global_position
	if way.length() > 4.0:
		player.set("facing", "side")
		player.call("_update_animation", Vector2(way.x if absf(way.x) > 1.0 else -side, 0.0))
		var walk := create_tween()
		walk.tween_property(player, "global_position", spot, clampf(way.length() / 260.0, 0.08, 0.4))
		await walk.finished
	player.set("facing", "side")
	player.call("_update_animation", Vector2.ZERO)
	(player.get_node("Sprite") as AnimatedSprite2D).flip_h = side > 0.0
	return -side

## หยดสีดำกระเด็นออกจากเงา ไปทางเดียวกับที่แทง
func _splatter(toward: float) -> void:
	var drops := CPUParticles2D.new()
	drops.position = shadow.position + Vector2(-20.7 * toward, -52.9)
	drops.z_index = 1
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.amount = 12 + 6 * _hits
	drops.lifetime = 0.7
	drops.direction = Vector2(toward, -1.0)
	drops.spread = 65.0
	drops.gravity = Vector2(0, 620)
	drops.initial_velocity_min = 90.0
	drops.initial_velocity_max = 250.0
	drops.scale_amount_min = 5.0
	drops.scale_amount_max = 10.5
	drops.color = Color(0.13, 0.05, 0.2)
	drops.finished.connect(drops.queue_free)
	add_child(drops)
	drops.emitting = true

## เงามีตัวให้ชนเฉพาะตอนที่ยืนอยู่บนเวที
func _show_shadow(on: bool) -> void:
	shadow.visible = on
	(shadow.get_node("Body/Shape") as CollisionShape2D).set_deferred("disabled", not on)

## สามคำสั่งสุดท้าย ปฏิเสธคำไหนก็จบตรงนั้น
func _smile() -> bool:
	_lock(true)
	await _blocks("theatre_smile")
	for i in 3:
		if not is_inside_tree():
			return false
		var entry := DialogueBox.get_entry("theatre_smile_%d" % (i + 1))
		var pick: int = await DialogueBox.ask(str(entry.get("speaker", "")), str(entry.get("question", "")), entry.get("options", []), -1)
		if not is_inside_tree():
			return false
		if pick != 0:
			await _react(false, "theatre_smile_no")
			return false
		AudioManager.play_sfx("crowd_clap", -4.0 + 2.0 * i)
		crowd.set_mood(Crowd.Mood.LAUGH, 2.0 + i, 1.2 + 0.4 * i)
		await _blocks("theatre_smile_%d_yes" % (i + 1))
	return is_inside_tree()

## ทำตามบ้าง: การแสดงไม่มีวันจบ จนกว่าอลิซจะเดินออก หรือไม่ทำอะไรอีกเลย
func _again() -> void:
	_lock(true)
	crowd.set_mood(Crowd.Mood.SMILE, 3.0, 1.6)
	await _blocks("theatre_again")
	if not is_inside_tree():
		return
	_lock(false)
	var left := LINGER_SECONDS
	var next := 0.0
	while left > 0.0:
		var delta := await _tick()
		if _over():
			return
		left -= delta
		next -= delta
		if next <= 0.0:
			next = 5.0
			_float("อีกรอบ")
	_lock(true)

# ---------------------------------------------------------------- จบ

func _closing() -> void:
	_lock(true)
	_busy = true
	_say_order("")
	tile.hide()
	_hold_knife(false)
	AudioManager.stop_music(1.0)
	AudioManager.play_sfx("crowd_boo")
	crowd.set_mood(Crowd.Mood.FROWN, 3.0, 1.3)
	for i in 5:
		_float(["โห่", "ลงไป", "ไม่สนุกเลย", "โห่", "ลงไปสิ"][i])
		await _wait(0.4)
		if not is_inside_tree():
			return
	await _blocks("theatre_boo")
	if not is_inside_tree():
		return
	crowd.set_mood(Crowd.Mood.FROWN, 0.0)
	await crowd.leave(1.6)
	if not is_inside_tree():
		return
	crowd.reveal_hat()
	await _look_at(crowd.hat_seat() + Vector2(-90.0, 60.0))
	await _blocks("theatre_hat")
	if not is_inside_tree():
		return
	_flash(Color.BLACK, 0.5)
	_back_on_stage()
	_camera_back()
	crowd.empty()
	_drop_masks(_gets_key())
	await _wait(0.8)
	if killed:
		# สีดำที่ตัวจางไป แต่ที่มือไม่ออก
		await _darken(0.0)
		await _blocks("theatre_end_killed")
	else:
		_darken(0.0)
		await _stand_beside()
		await _blocks("theatre_end_quiet", _on_effect)
	if not is_inside_tree():
		return
	# จำผลก่อนแจกกุญแจ แล้วค่อยเปิดให้เซฟ
	GameState.set_value("choice_theatre", "killed" if killed else "quiet")
	GameState.set_flag("truth_north", not killed)
	if _gets_key():
		await _blocks("theatre_key", _on_effect)
		if not is_inside_tree():
			return
	complete_north_arc()
	GameState.set_flag("theatre_done")
	AudioManager.play_music("parlor", 2.0)
	remove_from_group("no_hud")
	_lock(false)
	_busy = false

func _gets_key() -> bool:
	return not GameState.has_flag("north_arc_cleared") and not GameState.has_flag("north_key_given")

## ตอนจอมืด อลิซกลับมายืนกลางเวที (อาจเดินลงบันไดไปแล้ว) เว้นที่ข้างตัวให้เงา
func _back_on_stage() -> void:
	player.global_position = Vector2(784.0 if shadow.visible and shadow.position.x < 712.0 else 640.0, 745.0)
	player.set("facing", "down")
	player.call("_update_animation", Vector2.ZERO)

## เงาเดินมายืนข้างอลิซ (ถ้าเดินออกก่อนเงาขึ้นเวที เงาก็โผล่มาตอนนี้)
func _stand_beside() -> void:
	var side := 1.0 if player.global_position.x < 712.0 else -1.0
	var spot := player.global_position + Vector2(96.0 * side, 2.0)
	if not shadow.visible:
		shadow.position = spot
		shadow.modulate.a = 0.0
		_show_shadow(true)
		await _fade(shadow, 1.0, 1.0)
		return
	var tween := create_tween()
	tween.tween_property(shadow, "position", spot, clampf(shadow.position.distance_to(spot) / 130.0, 0.2, 2.4))
	await tween.finished

## หน้ากากของคนดูตกอยู่เต็มพื้น with_key = มีกุญแจโผล่ออกมาจากใต้ใบหนึ่ง
func _drop_masks(with_key: bool) -> void:
	if with_key:
		var key := _on_floor(preload("res://assets/props/theatre/floor_key.png"), KEY_MASK + Vector2(36, 10))
		key.name = "FloorKey"
	for i in MASKS.size() + 1:
		var mask := _on_floor(preload("res://assets/props/theatre/floor_masks.png"), KEY_MASK if i == MASKS.size() else MASKS[i])
		mask.hframes = 6
		mask.frame = 0 if i == MASKS.size() else (i * 5 + i / 6) % 6
		mask.flip_h = i % 3 == 1
		mask.add_to_group("floor_masks")

func _on_floor(art: Texture2D, at: Vector2) -> Sprite2D:
	var thing := Sprite2D.new()
	thing.texture = art
	thing.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	thing.scale = Vector2.ONE * Crowd.PIXEL
	thing.position = at
	thing.z_index = -3
	thing.modulate = Color(0.86, 0.82, 0.92)
	add_child(thing)
	return thing

func _swallowed() -> void:
	_lock(true)
	AudioManager.play_music("applause", 1.5)
	crowd.set_mood(Crowd.Mood.LAUGH, 5.0, 1.8)
	player.set("facing", "down")
	player.call("_update_animation", Vector2.ZERO)
	await _blocks("theatre_swallow")
	if not is_inside_tree():
		return
	var mask := Sprite2D.new()
	mask.name = "Mask"
	mask.texture = preload("res://assets/props/theatre/mask.png")
	mask.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mask.position = Vector2(0, -26)
	mask.modulate.a = 0.0
	player.get_node("Sprite").add_child(mask)
	var tween := create_tween()
	tween.tween_property(mask, "modulate:a", 1.0, 0.2)
	tween.parallel().tween_property(mask, "position:y", -9.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_darken(1.0)
	await _wait(1.6)
	if not is_inside_tree():
		return
	crowd.stand_up()
	await _wait(0.8)
	await _blocks("theatre_applause")
	if not is_inside_tree():
		return
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.add_child(dark)
	add_child(layer)
	var fade := create_tween()
	fade.tween_property(dark, "color:a", 1.0, 2.5)
	await fade.finished
	if not is_inside_tree():
		return
	GameState.set_value(Endings.NOW, "applause")
	get_tree().change_scene_to_file(Endings.CARD_SCENE)

## กติกาเดียวกับทิศอื่น: จำว่าประตูเหนือเปิดแล้ว คืนช่องกุญแจ ให้กุญแจใหม่ครั้งเดียว
static func complete_north_arc() -> void:
	if GameState.has_flag("north_arc_cleared"):
		return
	var saved: Variant = GameState.get_value("opened_doors", [])
	var opened: Array = (saved as Array).duplicate() if saved is Array else []
	var chosen := str(GameState.get_value("chosen_door", ""))
	for door: String in [chosen, "north"]:
		if door != "" and door not in opened:
			opened.append(door)
	GameState.set_value("opened_doors", opened)
	GameState.set_value("chosen_door", "")
	GameState.set_flag("north_arc_cleared")
	if not GameState.has_flag("north_key_given"):
		GameState.add_item("key")

# ---------------------------------------------------------------- จุดกด E (alley_spot.gd)

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	match spot:
		"Exit":
			return "กลับห้องหมากรุก" if done() else "ลงจากเวที"
		"Victim":
			return "แทง" if act == 2 and shadow.visible and not killed and _hits < KILL_HITS else ""
	return ""

func use_spot(spot: String) -> void:
	if spot == "Victim":
		await _stab()
		return
	if done():
		_busy = true
		GameState.set_value("spawn", HUB_SPAWN)
		get_tree().change_scene_to_file(HUB)
		return
	_busy = true
	for question: String in ["theatre_leave_1", "theatre_leave_2"]:
		var entry := DialogueBox.get_entry(question)
		var pick: int = await DialogueBox.ask("", str(entry.get("question", "")), entry.get("options", []), -1)
		if not is_inside_tree():
			return
		if pick != 0:
			_busy = false
			return
	_lock(true)
	_left = true

# ---------------------------------------------------------------- เครื่องมือ

## หนึ่งเฟรมที่เวลาเดินจริง ระหว่างมีกล่องคำพูด ถามก่อนออก หรือหยุดเกม เวลาจะไม่เดิน
func _tick() -> float:
	while is_inside_tree():
		await get_tree().process_frame
		if not is_inside_tree() or _left:
			return 0.0
		if not DialogueBox.active and not _busy and not get_tree().paused:
			return get_process_delta_time()
	return 0.0

func _pause(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not _over():
		left -= await _tick()

func _wait(seconds: float) -> void:
	if is_inside_tree():
		await get_tree().create_timer(seconds).timeout

func _fade(node: CanvasItem, alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", alpha, seconds)
	await tween.finished

func _react(good: bool, entry_id: String) -> void:
	if good:
		AudioManager.play_sfx("crowd_clap")
		crowd.set_mood(Crowd.Mood.LAUGH, 4.0, 1.6)
	else:
		AudioManager.play_sfx("crowd_boo", -9.0)
		crowd.set_mood(Crowd.Mood.FROWN, 1.0, 0.7)
	await _blocks(entry_id)
	if is_inside_tree():
		crowd.set_mood(Crowd.Mood.SMILE)

## กล้องเลื่อนไปหาจุดหนึ่ง โดยไม่ให้เห็นนอกภาพห้อง
func _look_at(point: Vector2) -> void:
	var camera := player.get_node("Camera2D") as Camera2D
	var half := get_viewport_rect().size / camera.zoom / 2.0
	var room := Rect2($Background.global_position, $Background.texture.get_size()).grow_individual(-half.x, -half.y, -half.x, -half.y)
	var tween := create_tween()
	tween.tween_property(camera, "offset", point.clamp(room.position, room.end) - camera.get_screen_center_position(), 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

func _camera_back() -> void:
	var camera := player.get_node("Camera2D") as Camera2D
	camera.offset = Vector2.ZERO
	camera.reset_smoothing()

## สีดำไต่ขึ้นตัวอลิซ
func _darken(to: float) -> void:
	if to > 0.0:
		AudioManager.play_sfx("vanish", -8.0)
	var tween := create_tween()
	tween.tween_method(func(level: float) -> void: _swallow.set_shader_parameter("level", level),
		float(_swallow.get_shader_parameter("level")), to, 1.4)
	await tween.finished

## ข้อความคลุมเครือกลางจอก่อนเริ่มอย่างถัดไป ระหว่างนั้นเดินได้ และเดินออกได้
func _doubt() -> void:
	if not is_inside_tree():
		return
	_lock(false)
	_vague.text = str(DialogueBox.get_entry("theatre_doubt").get("lines", ["", ""])[act - 2])
	_vague_tween = create_tween()
	_vague_tween.tween_property(_vague, "modulate:a", 1.0, 0.8)
	_vague_tween.tween_interval(2.4)
	_vague_tween.tween_property(_vague, "modulate:a", 0.0, 0.8)
	await _pause(5.0)
	if not is_inside_tree():
		return
	_vague_tween.kill()
	_vague.modulate.a = 0.0

func _lock(on: bool) -> void:
	_busy = on
	player.velocity = Vector2.ZERO
	player.set_physics_process(not on)
	player.set_process_unhandled_input(not on)
	if on:
		player.call("_update_animation", Vector2.ZERO)
		(player.get_node("PromptLabel") as CanvasItem).hide()

func _hold_knife(on: bool) -> void:
	var sprite := player.get_node("Sprite")
	var old := sprite.get_node_or_null("Knife")
	if old:
		sprite.remove_child(old)
		old.queue_free()
	if not on:
		return
	var knife := Sprite2D.new()
	knife.name = "Knife"
	knife.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	knife.centered = false
	_thrust = 0.0
	sprite.add_child(knife)
	_pose_knife()

## มีดอยู่ในมือขวาทุกทิศทุกเฟรม หันหลังแล้วตัวกับผมบังมีดไว้ เห็นแค่ปลาย
func _pose_knife() -> void:
	var sprite := player.get_node("Sprite") as AnimatedSprite2D
	var knife := sprite.get_node_or_null("Knife") as Sprite2D
	if knife == null:
		return
	var anim := str(sprite.animation)
	var side := anim.ends_with("side")
	var steps: Array = HAND.get(anim, HAND["stand_side"])
	var hand: Vector2i = steps[sprite.frame % steps.size()]
	var left := sprite.flip_h if side else anim.ends_with("down")
	if side and left:
		hand.x = 62 - hand.x
	knife.texture = KNIFE if side else KNIFE_DOWN
	knife.flip_h = left
	knife.show_behind_parent = anim.ends_with("up")
	# ตำแหน่งนิ้วในภาพมีด ช่องซ้ายบนของนิ้วต้องทับช่องซ้ายบนของมือ
	var grip := Vector2(1, 1 if side else 2)
	if left:
		grip.x = knife.texture.get_width() - 2 - grip.x
	var push := roundf(_thrust) * (-1.0 if left else 1.0) if side else 0.0
	knife.position = Vector2(hand.x + push, hand.y) - grip - Vector2(32, 32)

func _process(_delta: float) -> void:
	_pose_knife()
	# อลิซยืนหลังเงา ป้ายปุ่มไปอยู่ใต้เท้าเงา ไม่ทับหน้าอลิซ
	if act == 2:
		var gap := player.global_position - shadow.position
		var behind := absf(gap.x) < 70.0 and gap.y < -12.0
		victim.set_meta("prompt_at", Vector2(0, 72) if behind else Vector2(0, -135.7))

func _flash(color: Color, seconds := 0.25) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	var rect := ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	add_child(layer)
	var tween := create_tween()
	tween.tween_property(rect, "color:a", 0.0, seconds)
	tween.tween_callback(layer.queue_free)

## คำที่ลอยออกมาจากที่นั่ง
func _float(text: String) -> void:
	var label := _label(26, Color(1.0, 0.9, 0.86))
	label.text = text
	label.size = Vector2(240, 44)
	label.position = Vector2(randf_range(60, 660), randf_range(90, 200))
	label.rotation = randf_range(-0.12, 0.12)
	$Words.add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", label.position.y - 34.0, 1.8)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.7).set_delay(1.1)
	tween.tween_callback(label.queue_free)

func _say_order(text: String) -> void:
	_order.text = text
	_dots.text = ""
	_order_box.visible = text != ""

func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.05, 0.95))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 8)
	return label

func _build_labels() -> void:
	_order_box = Control.new()
	_order_box.name = "Order"
	_order_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_order_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Words.add_child(_order_box)
	_order = _label(26, GOLD)
	_dots = _label(18, GOLD)
	for part: Array in [[_order, 26.0], [_dots, 68.0]]:
		_order_box.add_child(part[0])
		(part[0] as Label).set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		(part[0] as Label).position.y = part[1]
	_order_box.hide()
	_vague = _label(30, Color(0.86, 0.8, 0.92))
	$Words.add_child(_vague)
	_vague.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_vague.offset_top = -150.0
	_vague.offset_bottom = -90.0
	_vague.modulate.a = 0.0

func _on_effect(effect: String, _data: Dictionary) -> void:
	match effect:
		"key":
			AudioManager.play_sfx("item_get")
			var key := get_node_or_null("FloorKey")
			if key:
				key.queue_free()
		"reveal_shadow":
			# สีดำจางออก ข้างใต้คือเกรซตัวเล็ก ผมสั้นสีทอง
			var grace := Sprite2D.new()
			grace.name = "Grace"
			grace.texture = preload("res://assets/props/theatre/stand_in_hair.png")
			grace.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var black := shadow.get_node("Sprite") as Sprite2D
			grace.position = black.position
			grace.scale = black.scale
			grace.modulate = Color(0.9, 0.86, 0.92, 0.0)
			shadow.add_child(grace)
			AudioManager.play_sfx("music_box_chime", -4.0)
			await _fade(grace, 1.0, 1.4)
			await _fade(black, 0.0, 0.3)
		"fade_shadow":
			AudioManager.play_sfx("music_box_chime")
			await _fade(shadow, 0.0, 1.8)
			_show_shadow(false)

func _blocks(entry_id: String, on_effect := Callable()) -> void:
	if is_inside_tree():
		await DialogueBox.play_blocks(DialogueBox.get_entry(entry_id).get("blocks", []), on_effect)
