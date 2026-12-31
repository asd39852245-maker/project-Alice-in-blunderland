extends "res://scripts/ep5_room.gd"
## เปิด Ep 5: คำเปิดบนจอดำ แล้วอลิซตื่นในห้องนอน เห็นเด็กสาวที่เหมือนตัวเองวิ่งออกไป

const QUOTE := preload("res://scripts/ep5_quote.gd")
const DOOR := Vector2(262, 30)

@onready var girl: Node2D = $WorldSort/Wiltshire

func _open() -> void:
	# her white dress burns out under the bedroom light
	girl.modulate = Color(0.78, 0.78, 0.86)
	if GameState.has_flag("ep5_girl_left"):
		girl.hide()
		await _fade(0.0, 0.8)
		return
	_busy = true
	_freeze(true)
	hero.play("stand_side")
	if not GameState.has_flag("ep5_started"):
		AudioManager.stop_music(1.0)
		var quote := QUOTE.new()
		add_child(quote)
		await quote.play(_text.get("quotes", []))
		if not is_inside_tree(): return
		quote.queue_free()
		await _title("Ep 5 ปลายทาง", "บทสรุปของเรื่องราวทั้งหมด")
		if not is_inside_tree(): return
		GameState.set_flag("ep5_started")
	_play_around()
	camera.zoom = Vector2(1.05, 1.05)
	# ค่อยๆ ลืมตา
	for look: Array in [[0.55, 0.9], [0.95, 0.35], [0.3, 0.8], [0.7, 0.3], [0.0, 1.0]]:
		await _fade(look[0], look[1])
		if not is_inside_tree(): return
	await _wait(1.6)
	if not is_inside_tree(): return
	await _say("wake_who")
	if not is_inside_tree(): return
	await _run_away()

## เด็กสาวเล่นอยู่คนเดียว วิ่งวนเล่นจนกว่าจะรู้ตัวว่ามีคนมอง
var _noticed := false
func _play_around() -> void:
	var round_path := [iso(214, 150), iso(196, 196), iso(228, 236), iso(262, 180)]
	var at := 0
	while not _noticed:
		at = (at + 1) % round_path.size()
		await _walk(girl, [round_path[at]], 150.0, "stand_down")
		if not is_inside_tree() or _noticed: return
		await _wait(0.35)
		if not is_inside_tree(): return

func _run_away() -> void:
	_noticed = true
	await _wait(0.5)
	if not is_inside_tree(): return
	_face(girl, player.global_position)
	await _wait(0.9)
	if not is_inside_tree(): return
	_zoom(0.8, 1.2)
	await _walk(girl, [iso(262, 120), iso(DOOR.x, DOOR.y)], 330.0, "stand_up")
	if not is_inside_tree(): return
	AudioManager.play_sfx("door_open")
	girl.hide()
	GameState.set_flag("ep5_girl_left")
	_face(player, iso(DOOR.x, DOOR.y))
	await _say("wake_wait")
	if not is_inside_tree(): return
	Hud.refresh_goal()
	_freeze(false)
	_busy = false

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	match spot:
		"Bed": return "ดูเตียง"
		"Window": return "มองออกไปข้างนอก"
		"Door": return "วิ่งตามออกไป"
	return ""

func use_spot(spot: String) -> void:
	if _busy:
		return
	if spot != "Door":
		await _talk("wake_" + spot.to_lower())
		return
	await _talk("wake_chase")
	if is_inside_tree():
		_move_to("ep5_play", "Spawn_Default", "door_open", 0.6)

func goal_hint() -> String:
	return "ตามเด็กสาวคนนั้นไป" if GameState.has_flag("ep5_girl_left") else "มีใครบางคนอยู่ในห้อง"
