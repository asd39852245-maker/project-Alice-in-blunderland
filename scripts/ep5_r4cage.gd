extends "res://scripts/ep5_room.gd"
## ห้องที่ 4 "บอกความปรารถนาของเธอมาสิ": กรงใหญ่กลางความว่างเปล่า
## เก็บกระติกกับเชือก > อลิซ วิลต์เชอร์มาบอกลา > คุยกับเกรซ > ซี่กรงถ่าง เกรซลากโดด > ร่วงลงไปหาทะเล

const TITLE := "ep5_r4_title"
const ITEMS := {"Flask": "ep5_flask", "Rope": "ep5_rope"}
const CENTRE := Vector2(624, 640)  # กลางกรงทั้งใบ
const STREAKS := preload("res://shaders/fall_streaks.gdshader")

var _falling := false

@onready var grace: Node2D = $WorldSort/Grace
@onready var her: Node2D = $WorldSort/Wiltshire
@onready var bars: Sprite2D = $Bars
@onready var cat: AnimatedSprite2D = $Cat

func _open() -> void:
	camera.limit_left = -6000
	camera.limit_top = -6000
	camera.limit_right = 8000
	camera.limit_bottom = 8000
	_busy = true
	_freeze(true)
	_refresh()
	if GameState.has_flag(TITLE):
		await _fade(0.0, 0.8)
	else:
		await _wait(0.4)
		await _title("ห้องที่ 4", "บอกความปรารถนาของเธอมาสิ")
		if not is_inside_tree(): return
		camera.zoom = Vector2(0.44, 0.44)
		camera.offset = CENTRE - camera.global_position
		camera.reset_smoothing()
		await _fade(0.0, 1.6)
		await _wait(1.4)
		await _zoom(0.8, 1.8)
		if not is_inside_tree(): return
		GameState.set_flag(TITLE)
	if not is_inside_tree(): return
	if _has_both():
		await _farewell()
		return
	_freeze(false)
	_busy = false

func _refresh() -> void:
	for spot: String in ITEMS:
		var left := not GameState.has_flag(ITEMS[spot])
		$WorldSort.get_node(spot).visible = left
		_can_use($Interactables.get_node(spot), left)
	Hud.refresh_goal()

func _has_both() -> bool:
	return GameState.has_flag("ep5_flask") and GameState.has_flag("ep5_rope")

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	return "หยิบกระติก" if spot == "Flask" else "หยิบเชือก"

func use_spot(spot: String) -> void:
	var id: String = ITEMS[spot]
	GameState.set_flag(id)
	GameState.add_item(id)
	AudioManager.play_sfx("item_get")
	_refresh()
	await _talk("cage_" + spot.to_lower())
	if is_inside_tree() and _has_both():
		await _farewell()

func goal_hint() -> String:
	return "" if _falling else ("คุยกับเกรซ" if _has_both() else "เก็บของที่อยู่ในกรง")

# ---------------------------------------------------------------- บอกลา

## กล้องไปหยุดที่จุด at ของฉาก ไม่ว่าผู้เล่นจะอยู่ตรงไหน
func _aim(at: Vector2, zoom: float, seconds: float) -> void:
	await _zoom(zoom, seconds, at - camera.global_position)

func _farewell() -> void:
	_busy = true
	_freeze(true)
	_solid(grace, false)
	_walk(grace, [Vector2(780, 846)])
	await _walk(player, [Vector2(660, 892)])
	await _wait(0.4)
	if not is_inside_tree(): return
	her.get_node("FootShadow").hide()
	var shape: AnimatedSprite2D = her.get_node("Sprite")
	shape.flip_h = true
	shape.play("stand_side")
	her.modulate.a = 0.0
	her.show()
	var float_y := shape.position.y
	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(shape, "position:y", float_y - 9.0, 1.5)
	bob.tween_property(shape, "position:y", float_y, 1.5)
	AudioManager.play_sfx("music_box_chime", -6.0)
	create_tween().tween_property(her, "modulate:a", 1.0, 1.0)
	_face(grace, her.global_position)
	_face(player, her.global_position)
	await _aim(Vector2(800, 800), 0.8, 1.2)
	await _say("cage_her")
	if not is_inside_tree(): return
	AudioManager.play_sfx("vanish")
	await create_tween().tween_property(her, "modulate:a", 0.0, 0.7).finished
	bob.kill()
	her.hide()
	# วิ่งไปเกาะซี่กรง กล้องอยู่ที่เดิม
	await _run_to(player, Vector2(902, 856), 330.0, Vector2(800, 800))
	await _say("cage_wait")
	if not is_inside_tree(): return
	_face(player, grace.global_position)
	await _aim(Vector2(716, 800), 0.8, 1.0)
	await _say("cage_talk")
	if not is_inside_tree(): return
	await _break_out()

## เดินโดยให้กล้องค้างที่ hold (กล้องเป็นลูกของผู้เล่น)
func _run_to(actor: Node2D, to: Vector2, pace: float, hold: Vector2) -> void:
	var keep := func() -> void: camera.offset = hold - camera.global_position
	get_tree().process_frame.connect(keep)
	await _walk(actor, [to], pace)
	if is_inside_tree():
		get_tree().process_frame.disconnect(keep)
		keep.call()

func _break_out() -> void:
	var stage := Vector2(716, 830)
	_aim(stage, 0.62, 0.9)
	await _wait(0.5)
	AudioManager.play_sfx("illusion_crack")
	for i in range(1, 6):
		bars.frame = i
		await _wait(0.11)
	await _shake(7.0, 0.35)
	if not is_inside_tree(): return
	# เกรซคว้ามือแล้วพาวิ่งไปที่ขอบ
	await _walk(grace, [player.global_position + Vector2(-64, 8)], 300.0)
	hero.play("stand_side")
	await _wait(0.25)
	_walk(grace, [Vector2(606, 1008)], 330.0, "stand_down")
	await _run_to(player, Vector2(676, 1000), 330.0, stage)
	if not is_inside_tree(): return
	hero.play("stand_down")
	await _wait(0.35)
	var hold := func() -> void: camera.offset = stage - camera.global_position
	get_tree().process_frame.connect(hold)
	for actor: Node2D in [grace, player]:
		actor.z_index = 2
		actor.get_node("FootShadow").hide()
		var up := create_tween()
		up.tween_property(actor, "global_position", actor.global_position + Vector2(10, -70), 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		up.tween_property(actor, "global_position", actor.global_position + Vector2(40, 760), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await _wait(0.12)
	AudioManager.play_sfx("vanish", -4.0)
	await _wait(0.75)
	await _fade(1.0, 0.35)
	get_tree().process_frame.disconnect(hold)
	if is_inside_tree():
		await _fall()

# ---------------------------------------------------------------- ร่วงลงไป

func _fall() -> void:
	_falling = true
	add_to_group("no_hud")
	for part: String in ["Backdrop", "Background", "Bars", "WorldSort/Flask", "WorldSort/Rope", "WorldSort/Wiltshire"]:
		get_node(part).hide()
	var sky := CanvasLayer.new()
	sky.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var paint := ShaderMaterial.new()
	paint.shader = STREAKS
	paint.set_shader_parameter("dawn", 0.0)
	rect.material = paint
	sky.add_child(rect)
	add_child(sky)
	create_tween().tween_method(func(v: float) -> void: paint.set_shader_parameter("dawn", v), 0.0, 1.0, 9.0)
	# พิกัดบนจอ: อลิซ (480, 250) เกรซ (620, 226) เชสเชียร์ (780, 170) อยู่เหนือกล่องข้อความ
	player.global_position = Vector2(2000, 2000)
	camera.zoom = Vector2(0.8, 0.8)
	camera.offset = player.global_position + Vector2(0, 20) - camera.global_position
	camera.reset_smoothing()
	grace.global_position = player.global_position + Vector2(178, -30)
	cat.global_position = player.global_position + Vector2(378, -100)
	for actor: Node2D in [player, grace]:
		var shape: AnimatedSprite2D = actor.get_node("Sprite")
		shape.play("walk_side", 0.5)
		shape.flip_h = actor == grace
		shape.rotation = -0.16 if actor == player else 0.14
		var y := shape.position.y
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(shape, "position:y", y - 10.0, 0.9 if actor == player else 1.1)
		bob.tween_property(shape, "position:y", y + 6.0, 0.9 if actor == player else 1.1)
	AudioManager.play_music("sea", 3.0)
	await _fade(0.0, 1.2)
	await _wait(1.0)
	await _say("fall_last")
	if not is_inside_tree(): return
	await _wait(0.6)
	await _say("fall_cat")
	if not is_inside_tree(): return
	cat.show()
	cat.play("appear")
	AudioManager.play_sfx("music_box_chime")
	await cat.animation_finished
	cat.play("idle")
	await _wait(2.4)
	await _fade(1.0, 1.8)
	if not is_inside_tree(): return
	# ทางต่อชั่วคราวระหว่างรอบทถัดไป: ไปทะเล
	GameState.set_value("ep5_sea_at", "")
	get_tree().change_scene_to_file("res://scenes/cutscenes/ep5_sea.tscn")
