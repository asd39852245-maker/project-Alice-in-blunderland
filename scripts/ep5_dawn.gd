extends "res://scripts/ep5_room.gd"
## ตรอกตอนรุ่งสาง: เล่นเป็นอลิซ วิลต์เชอร์ สำรวจตัวเองแล้วอ่านกระดาษในมือ

const CROWN := preload("res://assets/characters/ep5/wiltshire_crown_frames.tres")
const Look := preload("res://scripts/ep5_look.gd")
const Quote := preload("res://scripts/ep5_quote.gd")
const ART := "res://assets/props/ep5/ep5_look_%s.png"
const LOOKED := "ep5_dawn_looked"

@onready var roses: Sprite2D = $WorldSort/Player/Roses
@onready var myself: Area2D = $Interactables/Self

func _start() -> void:
	hero.sprite_frames = CROWN
	hero.material = null
	hero.play("stand_down")
	_open()

func _open() -> void:
	_busy = true
	_freeze(true)
	black.color.a = 0.0
	flash.color = Color.WHITE
	await create_tween().tween_property(flash, "color:a", 0.0, 2.4).finished
	if not is_inside_tree():
		return
	_freeze(false)
	_busy = false

func _physics_process(_delta: float) -> void:
	myself.global_position = player.global_position
	var up := str(hero.animation).ends_with("_up")
	var side := -1.0 if hero.flip_h else 1.0
	roses.show_behind_parent = up
	roses.flip_h = hero.flip_h
	roses.position = Vector2((24.0 if up else 32.0) * side, -46.0 if up else -40.0)

func spot_prompt(_spot: String) -> String:
	if _busy:
		return ""
	return "อ่านกระดาษ" if GameState.has_flag(LOOKED) else "สำรวจตัวเอง"

func use_spot(_spot: String) -> void:
	_busy = true
	_freeze(true)
	hero.play("stand_down")
	var card := Look.new()
	add_child(card)
	if not GameState.has_flag(LOOKED):
		await card.show_card(load(ART % "crown"), 4)
		await _say("dawn_crown")
		if not is_inside_tree(): return
		await card.show_card(load(ART % "roses"), 3)
		await _say("dawn_roses")
		if not is_inside_tree(): return
		await card.close()
		GameState.set_flag(LOOKED)
		Hud.refresh_goal()
		_freeze(false)
		_busy = false
		return
	AudioManager.play_sfx("note_read")
	await card.show_card(load(ART % "note"), 4, "ไปทะเล")
	await card.wait_key()
	await card.close()
	if not is_inside_tree(): return
	await _wait(0.5)
	await _say("dawn_where")
	if not is_inside_tree(): return
	# ตัดเข้าความมืดทันที
	black.color.a = 1.0
	AudioManager.stop_music(0.2)
	AudioManager.play_sfx("vanish")
	await _wait(1.0)
	var quote := Quote.new()
	add_child(quote)
	await quote.play(_text["dawn_quote"])
	if not is_inside_tree(): return
	GameState.set_value("spawn", "Spawn_Default")
	get_tree().change_scene_to_file(ROOMS + "ep5_r4cage.tscn")

func goal_hint() -> String:
	return "อ่านกระดาษในมือ" if GameState.has_flag(LOOKED) else "สำรวจตัวเอง"
