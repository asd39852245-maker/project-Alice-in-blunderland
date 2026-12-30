extends "res://scripts/house_room.gd"
## สนามเด็กเล่น "day" ช่วยก่อปราสาททราย ได้เลือดและสติคืน / "night" ถามชื่อ

@onready var child: Node2D = $WorldSort/Child
@onready var child_sprite: AnimatedSprite2D = $WorldSort/Child/Sprite

func _start() -> void:
	_can_use($Interactables/Way_Out, false)  # ออกได้ด้วยเหตุการณ์เท่านั้น
	if stage == "night":
		player.global_position = iso(228, 194)
		_face(player, child.global_position)
	await _fade(0.0, 1.6)

func spot_prompt(spot: String) -> String:
	match spot:
		"Child": return "คุยกับเด็กสาว"
		"Mound": return "ดูเนินดิน"
		"Swing": return "ดูชิงช้า"
		"Bench": return "ดูม้านั่ง"
	return ""

func use_spot(spot: String) -> void:
	if _busy:
		return
	if spot != "Child":
		await _say("house_play_%s%s" % [spot.to_lower(), "_night" if stage == "night" and spot == "Mound" else ""])
		return
	_busy = true
	_freeze(true)
	await _walk(player, [iso(236, 208), iso(228, 194)], 150.0)
	if not is_inside_tree(): return
	_face(player, child.global_position)
	if stage == "night":
		_night()
	else:
		_day()

func _day() -> void:
	await _say("house_child_day")
	if not is_inside_tree(): return
	child_sprite.play("build")
	hero.hide()
	var sitting := Sprite2D.new()
	sitting.texture = load("res://assets/characters/house/grace_sit.png")
	sitting.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sitting.position = hero.position + Vector2(0, 14)
	sitting.scale = hero.scale
	sitting.flip_h = true
	player.add_child(sitting)
	_zoom(1.2, 3.0, Vector2(-40, -20))
	await _wait(1.8)
	if not is_inside_tree(): return
	GameState.set_value("hp", 80)
	GameState.set_value("mp", 12)
	Hud.refresh_goal()
	AudioManager.play_sfx("item_get", -4.0)
	await _wait(0.8)
	if not is_inside_tree(): return
	await _picture("still_sand.jpg", Vector3(0.42, 0.8, 1.3), Vector3(0.5, 0.44, 1.0), 7.0)
	if not is_inside_tree(): return
	await _say("house_child_heal")
	if not is_inside_tree(): return
	await _wait(1.6)
	if not is_inside_tree(): return
	_goto("night", "house_play_night", "Spawn_Default", 3.0)

func _night() -> void:
	await _say("house_child_night")
	if not is_inside_tree(): return
	_goto_white("b", "front2", "house_front_red")

func _effect(effect_name: String, _block: Dictionary) -> void:
	match effect_name:
		"shake", "nod":
			child_sprite.play(effect_name)
			await _wait(1.1)
			if is_inside_tree():
				child_sprite.play("build")
		"name":
			child_sprite.play("side")
			AudioManager.stop_music(0.2)
			await _zoom(1.3, 1.4, Vector2(-40, -30))
		"still":
			# เวลาหยุด ทุกอย่างค้าง
			child_sprite.pause()
			hero.pause()
			_blink(Color(1, 1, 1), 0.3, 1.6)
			await _wait(2.2)

func goal_hint() -> String:
	return "คุยกับเด็กสาวที่กองทราย"
