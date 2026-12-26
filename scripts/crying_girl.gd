extends Area2D
## เด็กสาวที่นั่งร้องไห้ข้างตู้รองเท้า (โถงทางเข้าโรงเรียน ประตูทิศตะวันออก) ผู้ยื่นมีดพับให้อลิซ
## ลำดับเหตุการณ์ (flag ใน GameState เก็บลงเซฟ):
##   school_girl_seen           เข้าโถงครั้งแรก: กล้องเลื่อนไปที่เธอ แล้วขึ้นคำบรรยาย
##   school_girl_talked         กด E ครั้งแรก: อลิซถาม เธอไม่ตอบ ("...")
##   school_girl_cheshire_done  สักพักเชสเชียร์โผล่มาพูด เด็กสาวยื่นมีดให้ (ค้างท่าถือมีด)
##   school_knife_taken         กด E รับมีด (ได้ไอเท็ม knife) เชสเชียร์หายตัว เด็กสาวกลับไปนั่งร้องไห้
##   หลังจากนั้นกด E ได้แค่ "..." ไม่ได้อะไรเพิ่ม
## บทพูดอยู่ใน data/dialogues.json: school_girl_first, school_girl_talk, school_girl_silent,
##   school_girl_cheshire (blocks + เอฟเฟกต์), school_girl_take
## เอฟเฟกต์ใน school_girl_cheshire: cheshire_appear, cheshire_ask, cheshire_taunt, cheshire_idle, girl_give
## โหนดลูกที่ต้องมี: Sprite (AnimatedSprite2D: cry, give, hold), CryVoice (AudioStreamPlayer2D)

const ALICE_BASE_SCALE := 2.2222222
const FRAME_HEIGHT := 64.0
const CHESHIRE_DELAY := 2.0  # วินาทีหลังคุยครั้งแรก ก่อนเชสเชียร์โผล่
const CHESHIRE_NEAR := 144.0  # เชสเชียร์โผล่เมื่ออลิซอยู่ใกล้เด็กสาวไม่เกินนี้ (ระยะกด E ราว 108)
const VOICE_DUCK_DB := -10.0  # เสียงร้องไห้เบาลงระหว่างบทพูด
## จุดที่อลิซเดินไปยืนก่อนคุย (ขวาหน้าเด็กสาว) ไม่ให้ตัวอลิซบังท่ายื่นมีด
const TALK_SPOT := Vector2(100, 34)
## ถ้าอลิซอยู่ทางซ้าย ให้เดินอ้อมหน้าเด็กสาวผ่านจุดนี้ก่อน ไม่ตัดผ่านตัวเธอ
const FRONT_SPOT := Vector2(0, 66)

@export var player_path := NodePath("../Player")
@export var cheshire_path := NodePath("../Cheshire")

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var cry_voice: AudioStreamPlayer2D = $CryVoice

var _player: CharacterBody2D
var _cheshire: Node2D
var _busy := false
var _waiting_for_cheshire := false
var _camera_tween: Tween
var _frozen: Array[Node] = []
var _voice_db := 0.0
var _room_hud_off := false
var _player_was_live := true

func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody2D
	_cheshire = get_node_or_null(cheshire_path) as Node2D
	_match_player_look()
	if _knife_taken():
		sprite.play("cry")
		if _cheshire:
			_cheshire.hide()
	elif GameState.has_flag("school_girl_cheshire_done"):
		sprite.play("hold")
		if _cheshire and _cheshire.has_method("idle"):
			_cheshire.call_deferred("idle")
	else:
		sprite.play("cry")
	_voice_db = cry_voice.volume_db
	cry_voice.finished.connect(_on_cry_finished)
	cry_voice.play()
	if not GameState.has_flag("school_girl_seen"):
		_first_sight.call_deferred()

## ขนาดและสีให้เข้ากับอลิซในห้องนี้ (ภาพ 61x64 ละเอียดเท่าเชสเชียร์ คือครึ่งหนึ่งของอลิซ)
func _match_player_look() -> void:
	if _player == null:
		return
	var alice := _player.get_node_or_null("Sprite") as Node2D
	if alice == null:
		return
	var k := absf(alice.scale.y) * absf(_player.scale.y) / ALICE_BASE_SCALE
	sprite.scale = Vector2.ONE * k
	sprite.position = Vector2(0.0, -FRAME_HEIGHT * 0.5 * k)
	sprite.modulate = alice.modulate

func _knife_taken() -> bool:
	return GameState.has_flag("school_knife_taken") or GameState.has_item("knife")

func get_prompt() -> String:
	if not _knife_taken() and GameState.has_flag("school_girl_cheshire_done"):
		return "รับมีด"
	return "คุยกับเด็กสาว"

func interact(_by: Node) -> void:
	if _busy:
		return
	if _knife_taken():
		await _say("school_girl_silent")
	elif GameState.has_flag("school_girl_cheshire_done"):
		await _take_knife()
	elif GameState.has_flag("school_girl_talked"):
		await _say("school_girl_silent")
		_cheshire_after_delay()
	else:
		await _first_talk()

# ---------------------------------------------------------------- ฉาก

func _first_sight() -> void:
	await _wait_until_free()
	if not is_inside_tree() or _busy or GameState.has_flag("school_girl_seen"):
		return
	_begin_scene()
	await get_tree().create_timer(0.4).timeout
	await _pan_to(global_position + Vector2(0, -30), 1.1)
	await get_tree().create_timer(0.5).timeout
	await _say("school_girl_first")
	GameState.set_flag("school_girl_seen")
	await _pan_to(Vector2.INF, 0.8)
	_end_scene()

func _first_talk() -> void:
	_begin_scene()
	await _step_beside()
	var entry := DialogueBox.get_entry("school_girl_talk")
	await DialogueBox.play_blocks(entry.get("blocks", []))
	GameState.set_flag("school_girl_talked")
	_end_scene()
	_cheshire_after_delay()

## รอสักพักให้ผู้เล่นได้กด E ซ้ำ (ได้แค่ "...") แล้วเชสเชียร์โผล่มาเอง
func _cheshire_after_delay() -> void:
	if _waiting_for_cheshire or GameState.has_flag("school_girl_cheshire_done"):
		return
	_waiting_for_cheshire = true
	await get_tree().create_timer(CHESHIRE_DELAY).timeout
	# If Alice walked off, wait until she comes back (no long drag across the room).
	while true:
		await _wait_until_free()
		if not is_inside_tree() or GameState.has_flag("school_girl_cheshire_done"):
			_waiting_for_cheshire = false
			return
		if not _busy and _alice_near():
			break
	_waiting_for_cheshire = false
	await _cheshire_scene()

func _alice_near() -> bool:
	return _player == null or _player.global_position.distance_to(global_position) <= CHESHIRE_NEAR

func _cheshire_scene() -> void:
	_begin_scene()
	await _step_beside()
	var focus := global_position + Vector2(0, -30)
	if _cheshire:
		focus = (global_position + _cheshire.global_position) * 0.5 + Vector2(0, -30)
	await _pan_to(focus, 0.9)
	var entry := DialogueBox.get_entry("school_girl_cheshire")
	await DialogueBox.play_blocks(entry.get("blocks", []), _on_effect)
	if sprite.animation != &"hold":
		sprite.play("hold")
	if _cheshire and _cheshire.has_method("idle") and not _cheshire.visible:
		_cheshire.idle()
	GameState.set_flag("school_girl_cheshire_done")
	await _pan_to(Vector2.INF, 0.8)
	_end_scene()

func _take_knife() -> void:
	_begin_scene()
	await _step_beside()
	GameState.add_item("knife")
	GameState.set_flag("school_knife_taken")
	sprite.play("cry")
	await _say("school_girl_take")
	if _cheshire and _cheshire.visible:
		AudioManager.play_sfx("vanish", -6.0)
		await _cheshire.vanish()
	_end_scene()

func _on_effect(effect: String, block: Dictionary) -> void:
	match effect:
		"cheshire_appear":
			if _cheshire:
				AudioManager.play_sfx("vanish", -8.0)
				await _cheshire.appear()
		"cheshire_ask":
			var who := str(block.get("speaker", ""))
			var pick: int = await DialogueBox.ask(who, str(block.get("question", "")), block.get("options", ["ใช่"]))
			var replies: Array = block.get("replies", [])  # คำตอบของเชสเชียร์ตามข้อที่เลือก
			if pick >= 0 and pick < replies.size() and is_inside_tree():
				DialogueBox.start(who, replies[pick], "")
				await DialogueBox.finished
		"cheshire_taunt":
			if _cheshire:
				_cheshire.taunt(float(block.get("seconds", 2.0)))
		"cheshire_idle":
			if _cheshire:
				_cheshire.idle()
		"girl_give":
			sprite.play("give")
			await sprite.animation_finished
			sprite.play("hold")
			await get_tree().create_timer(0.3).timeout

# ---------------------------------------------------------------- ตัวช่วย

func _say(entry_id: String) -> void:
	var entry := DialogueBox.get_entry(entry_id)
	if entry.is_empty() or not is_inside_tree():
		return
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished

## อลิซเดินไปยืนข้างขวาของเด็กสาวแล้วหันหน้าหาเธอ (ผู้เล่นถูกล็อกอยู่ ใช้ tween แทนการเดินเอง)
func _step_beside() -> void:
	if _player == null:
		return
	var alice := _player.get_node_or_null("Sprite") as AnimatedSprite2D
	if _player.global_position.x < global_position.x + FRONT_SPOT.x:
		await _walk_player_to(global_position + FRONT_SPOT, alice)
	await _walk_player_to(global_position + TALK_SPOT, alice)
	if alice:
		alice.flip_h = true
		alice.play("stand_side")
	if "facing" in _player:
		_player.set("facing", "side")

func _walk_player_to(target: Vector2, alice: AnimatedSprite2D) -> void:
	var d := target - _player.global_position
	if d.length() <= 4.0:
		return
	var speed := maxf(float(_player.get("speed")) if _player.get("speed") != null else 140.0, 60.0)
	var squash := maxf(float(_player.get("iso_squash")) if _player.get("iso_squash") != null else 1.0, 0.1)
	if alice:
		if absf(d.x) >= absf(d.y):
			alice.flip_h = d.x < 0.0
			alice.play("walk_side")
		else:
			alice.flip_h = false
			alice.play("walk_down" if d.y > 0.0 else "walk_up")
	var tween := create_tween()
	tween.tween_property(_player, "global_position", target, Vector2(d.x, d.y / squash).length() / speed)
	await tween.finished

## รอจนไม่มีบทพูด การต่อสู้ เกมหยุด หรือฉากอื่นที่ล็อกผู้เล่นอยู่ (ตรวจหลังรอเฟรมเสมอ ไม่ให้ชนกับการกด E)
func _wait_until_free() -> void:
	var quiet := 0
	while quiet < 10:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		quiet = 0 if _is_blocked() else quiet + 1

func _is_blocked() -> bool:
	if DialogueBox.active or get_tree().paused or _busy:
		return true
	var scene := get_tree().current_scene
	if scene != null and scene.get_node_or_null("Battle") != null:
		return true
	return _player != null and not _player.is_physics_processing()

## ล็อกผู้เล่น หยุดเงาตรวจการ ปิด HUD/เมนู/เซฟ และลดเสียงร้องไห้ระหว่างฉาก
func _begin_scene() -> void:
	_busy = true
	add_to_group(SaveManager.NO_AUTOSAVE_GROUP)
	# "no_hud" on the room closes the HUD, menus and saving, so nobody loads a save mid-scene
	# (play_blocks would keep talking in the loaded room). The police scene uses it the same way.
	var room := get_tree().current_scene
	if room and not room.is_in_group("no_hud"):
		room.add_to_group("no_hud")
		_room_hud_off = true
	if _player:
		_player_was_live = _player.is_physics_processing()
		_player.velocity = Vector2.ZERO
		_player.set_physics_process(false)
		_player.set_process_unhandled_input(false)
		if _player.has_method("_update_animation"):
			_player.call("_update_animation", Vector2.ZERO)
		var prompt := _player.get_node_or_null("PromptLabel") as CanvasItem
		if prompt:
			prompt.hide()
	for shadow in get_tree().get_nodes_in_group("school_shadow"):
		if shadow.is_physics_processing():
			shadow.set_physics_process(false)
			_frozen.append(shadow)
	cry_voice.volume_db = _voice_db + VOICE_DUCK_DB

func _end_scene() -> void:
	if not is_inside_tree():
		return
	for shadow in _frozen:
		if is_instance_valid(shadow):
			shadow.set_physics_process(true)
	_frozen.clear()
	if _player and _player_was_live:
		_player.set_physics_process(true)
		_player.set_process_unhandled_input(true)
	cry_voice.volume_db = _voice_db
	var room := get_tree().current_scene
	if _room_hud_off and room:
		room.remove_from_group("no_hud")
	_room_hud_off = false
	remove_from_group(SaveManager.NO_AUTOSAVE_GROUP)
	_busy = false

## เลื่อนกล้องไปที่จุด target (Vector2.INF = กลับมาที่อลิซ)
func _pan_to(target: Vector2, seconds: float) -> void:
	if _player == null:
		return
	var cam := _player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	var offset := Vector2.ZERO if target == Vector2.INF else target - _player.global_position
	if _camera_tween and _camera_tween.is_valid():
		_camera_tween.kill()
	_camera_tween = create_tween()
	_camera_tween.tween_property(cam, "offset", offset, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _camera_tween.finished

## เสียงสะอื้นวนซ้ำ เว้นช่วงสั้น ๆ แบบสุ่มและเปลี่ยนระดับเสียงนิดหน่อย ไม่ให้ฟังเป็นลูปเดิม
func _on_cry_finished() -> void:
	await get_tree().create_timer(randf_range(0.5, 2.0), false).timeout
	if is_inside_tree():
		cry_voice.pitch_scale = randf_range(0.96, 1.04)
		cry_voice.play()
