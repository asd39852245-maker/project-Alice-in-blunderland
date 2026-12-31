extends "res://scripts/room_base.gd"
## โครงกลางของทุกฉากในบทที่ 4 "The House" (แทนบทตรอกเดิม)
## GameState "house_stage" เก็บว่าถึงตอนไหน โหลดเซฟหรือแพ้แล้วเริ่มต่อจากตอนนั้น
## "" เขาวงกต > "front" พบเกรซหน้าบ้าน > "living" โซฟา > "bed" ห้องนอนรหัส (เล่นเป็นเกรซ)
## > "day" > "night" สนามเด็กเล่น > "front2" ส่งเด็กที่บ้าน > "mother" > "red" > "after" ห้องสีแดง
## > "mother_end" > "end" หน้าบ้านตอนจบ   ระหว่างทางมีห้องสีขาว 3 ครั้ง (house_white.gd)

const STAGE := "house_stage"
const ROOMS := "res://scenes/rooms/"
const WHITE := "res://scenes/cutscenes/house_white.tscn"
const WHITE_KEY := "house_white"
## เหตุการณ์ในตอนนี้ที่เล่นจบแล้ว (ล้างเมื่อเปลี่ยนตอน) โหลดเซฟแล้วจะได้ไม่ต้องเล่นซ้ำ
const SEEN := "house_seen"
## เขาวงกตเดินมาถึงไหน [ก้าวที่ถูก, หลงกี่ครั้ง] ล้างเมื่อเปลี่ยนตอนเช่นกัน
const PROGRESS := "house_maze"
const Still := preload("res://scripts/house_still.gd")
const GRACE_FRAMES := preload("res://assets/characters/house/grace_frames.tres")
## ตอนที่ยังเล่นเป็นอลิซ หลังจากนี้เป็นเกรซทั้งหมด
const ALICE_STAGES := ["", "front", "living"]

var stage := ""
var _busy := false  # CheshireVisits อ่านค่านี้ ระหว่างเหตุการณ์จะไม่โผล่

@onready var player := get_node(player_path) as CharacterBody2D
@onready var hero: AnimatedSprite2D = player.get_node("Sprite")
@onready var camera: Camera2D = player.get_node("Camera2D")
@onready var black: ColorRect = $Curtain/Black
@onready var flash: ColorRect = $Curtain/Flash

func _ready() -> void:
	stage = str(GameState.get_value(STAGE, ""))
	super._ready()
	if not stage in ALICE_STAGES:
		hero.sprite_frames = GRACE_FRAMES
		hero.material = null
		hero.play("stand_down")
	_start()

## แต่ละห้องเขียนทับ: จัดฉากตาม stage แล้วเปิดม่าน
func _start() -> void:
	_fade(0.0, 0.8)

# ---------------------------------------------------------------- เปลี่ยนตอน

func _goto(next_stage: String, room: String, spawn := "Spawn_Default", seconds := 0.7) -> void:
	_busy = true
	_freeze(true)
	await _fade(1.0, seconds)
	if not is_inside_tree():
		return
	_enter_stage(next_stage, spawn)
	get_tree().change_scene_to_file(ROOMS + room + ".tscn")

func _enter_stage(next_stage: String, spawn: String) -> void:
	GameState.set_value(STAGE, next_stage)
	GameState.set_value("spawn", spawn)
	GameState.set_value(SEEN, [])
	GameState.set_value(PROGRESS, [0, 0])

## จำว่าเหตุการณ์นี้ของตอนปัจจุบันเล่นจบแล้ว
func _mark(what: String) -> void:
	if not _seen(what):
		GameState.set_value(SEEN, GameState.get_value(SEEN, []) + [what])

func _seen(what: String) -> bool:
	return what in GameState.get_value(SEEN, [])

## ห้องสีขาว เล่นจบแล้วไปต่อที่ห้อง room
func _goto_white(part: String, next_stage: String, room: String, spawn := "Spawn_Default") -> void:
	_busy = true
	_freeze(true)
	await _fade(1.0, 1.0)
	if not is_inside_tree():
		return
	_enter_stage(next_stage, spawn)
	GameState.set_value(WHITE_KEY, part)
	GameState.set_value("house_white_next", ROOMS + room + ".tscn")
	get_tree().change_scene_to_file(WHITE)

# ---------------------------------------------------------------- ตัวช่วย

## พิกัดห้อง (มองจากด้านบน) เป็นพิกัดในภาพแมพ
func iso(x: float, y: float) -> Vector2:
	return Vector2(702.0 + 2.0 * (x - y), 476.0 + 0.96 * (x + y))

func _can_use(spot: Node, on: bool) -> void:
	if on:
		spot.add_to_group("interactable")
	else:
		spot.remove_from_group("interactable")

func _freeze(on: bool) -> void:
	player.velocity = Vector2.ZERO
	player.set_physics_process(not on)
	player.set_process_unhandled_input(not on)
	if on:
		player.prompt_label.hide()
		if str(hero.animation).begins_with("walk_"):
			hero.play(str(hero.animation).replace("walk_", "stand_"))

func _fade(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(black, "color:a", alpha, seconds)
	await tween.finished

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout

func _blink(color: Color, alpha := 0.75, seconds := 0.35) -> void:
	flash.color = Color(color, alpha)
	create_tween().tween_property(flash, "color:a", 0.0, seconds)

func _shake(strength: float, seconds: float) -> void:
	var tween := create_tween()
	var rest := camera.offset
	for i in int(seconds / 0.04):
		tween.tween_property(camera, "offset", rest + Vector2(randf_range(-strength, strength), randf_range(-strength, strength)), 0.04)
	tween.tween_property(camera, "offset", rest, 0.05)

func _zoom(to: float, seconds: float, offset := Vector2.ZERO) -> void:
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "zoom", Vector2(to, to), seconds)
	tween.tween_property(camera, "offset", offset, seconds)
	await tween.finished

func _solid(actor: Node2D, on: bool) -> void:
	var shape := actor.get_node_or_null("Body/Shape") as CollisionShape2D
	if shape:
		shape.set_deferred("disabled", not on)

func _show(actor: Node2D, on: bool) -> void:
	actor.visible = on
	_solid(actor, on)

## เดินไปตามจุดทีละจุด ใช้ได้ทั้งผู้เล่นและตัวละครอื่น
func _walk(actor: Node2D, path: Array, pace := 165.0, last := "stand_side") -> void:
	var sprite: AnimatedSprite2D = actor.get_node("Sprite")
	for to: Vector2 in path:
		var way := to - actor.global_position
		if way.length() < 4.0:
			continue
		var anim := "walk_side"
		if absf(way.x) < absf(way.y) * 0.6:
			anim = "walk_down" if way.y > 0.0 else "walk_up"
		# เร็วเกินเดินปกติ ใช้ท่าวิ่งถ้าตัวนั้นมี
		var run := anim.replace("walk", "run")
		if pace >= 250.0 and sprite.sprite_frames.has_animation(run):
			anim = run
		if not sprite.sprite_frames.has_animation(anim):
			anim = "walk"
		sprite.flip_h = way.x < 0.0
		sprite.play(anim)
		var tween := create_tween()
		tween.tween_property(actor, "global_position", to, way.length() / pace)
		await tween.finished
		if not is_inside_tree():
			return
	if sprite.sprite_frames.has_animation(last):
		sprite.play(last)

func _face(actor: Node2D, target: Vector2, anim := "stand_side") -> void:
	var sprite: AnimatedSprite2D = actor.get_node("Sprite")
	sprite.flip_h = target.x < actor.global_position.x
	if sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)

func _say(id: String) -> void:
	while DialogueBox.active or DialogueBox.playing_blocks:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await DialogueBox.play_blocks(DialogueBox.get_entry(id).get("blocks", []), _effect)

## เอฟเฟกต์กลางบทพูด ห้องที่มีของตัวเองเขียนทับ
func _effect(_effect_name: String, _block: Dictionary) -> void:
	pass

## ภาพคัตซีนเต็มจอ ปิดเองด้วย close()
func _picture(picture: String, from: Vector3, to: Vector3, seconds: float) -> Still:
	var still := Still.new()
	add_child(still)
	await still.open(picture, from, to, seconds)
	return still

## ชื่อบทกลางจอดำ
func _title(big: String, small: String, seconds := 2.6) -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.modulate.a = 0.0
	for i in 2:
		var label := Label.new()
		label.text = [big, small][i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", [34, 16][i])
		label.add_theme_color_override("font_color", [Color(0.95, 0.88, 0.86), Color(0.72, 0.55, 0.66)][i])
		box.add_child(label)
	$Curtain.add_child(box)
	var tween := create_tween()
	tween.tween_property(box, "modulate:a", 1.0, 0.9)
	tween.tween_interval(seconds)
	tween.tween_property(box, "modulate:a", 0.0, 0.8)
	await tween.finished
	box.queue_free()

func spot_prompt(_spot: String) -> String:
	return ""

func use_spot(_spot: String) -> void:
	pass
