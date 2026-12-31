extends "res://scripts/ep5_room.gd"
## พื้นที่สีขาวหลังห้องแม่: โต๊ะหนึ่งตัว อลิซ วิลต์เชอร์นั่งขวางประตู ชนะ XO แล้วเข้าไปได้

const Xo := preload("res://scripts/ep5_xo.gd")
const WON := "ep5_xo_won"

@onready var grace: Node2D = $WorldSort/Grace
@onready var wiltshire: Node2D = $WorldSort/Wiltshire

func _open() -> void:
	wiltshire.get_node("Sprite").flip_h = false
	if GameState.has_flag(WON):
		await _fade(0.0, 0.7)
		return
	_show(grace, true)
	_face(grace, wiltshire.global_position)
	hero.flip_h = false
	hero.play("stand_side")
	if GameState.has_flag("ep5_xo_met"):
		await _fade(0.0, 0.7)
		return
	_busy = true
	_freeze(true)
	await _fade(0.0, 0.9)
	await _zoom(0.95, 0.8, (wiltshire.global_position - player.global_position) * 0.4)
	await _say("r3b_meet")
	await _zoom(0.8, 0.6)
	GameState.set_flag("ep5_xo_met")
	_freeze(false)
	_busy = false

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	return "เปิดประตู" if spot == "Door" else "คุย"

func use_spot(spot: String) -> void:
	if not GameState.has_flag(WON):
		await _challenge()
	elif spot == "Wiltshire":
		await _talk("r3b_silent" if GameState.has_flag("ep5_grace_gone") else "r3b_gone")
		GameState.set_flag("ep5_grace_gone")
	else:
		if not GameState.has_flag("ep5_grace_gone"):
			GameState.set_flag("ep5_grace_gone")
			await _talk("r3b_gone")
		_move_to("ep5_room3c")

func _challenge() -> void:
	_busy = true
	_freeze(true)
	await _say("r3b_again" if GameState.has_flag("ep5_xo_asked") else "r3b_ask")
	GameState.set_flag("ep5_xo_asked")
	await _fade(1.0, 0.4)
	var game := Xo.new()
	add_child(game)
	black.color.a = 0.0
	var won: bool = await game.closed
	if not is_inside_tree():
		return
	if won:
		GameState.set_flag(WON)
		_show(grace, false)  # หายไปตอนที่ไม่มีใครมอง
	black.color.a = 1.0
	game.queue_free()
	await _fade(0.0, 0.7)
	_freeze(false)
	_busy = false
	Hud.refresh_goal()

func goal_hint() -> String:
	return "คุยกับอลิซ วิลต์เชอร์" if not GameState.has_flag(WON) else _goal()
