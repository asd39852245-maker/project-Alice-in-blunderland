extends "res://scripts/house_room.gd"
## ห้องนั่งเล่น "living" นั่งโซฟาด้วยกันจนเสียงตุบ / "mother" แม่รออยู่ / "mother_end" ลงมาจากห้องสีแดง

@onready var grace: Node2D = $WorldSort/Grace
@onready var mother: Node2D = $WorldSort/Mother
@onready var sit_alice: Sprite2D = $WorldSort/Sit_Alice
@onready var sit_grace: Sprite2D = $WorldSort/Sit_Grace

var _told := false

func _start() -> void:
	_show(grace, false)
	_show(mother, false)
	for spot: Node in $Interactables.get_children():
		_can_use(spot, false)
	match stage:
		"mother": _mother_waits()
		"mother_end": _come_down()
		_: _sofa()

# ---------------------------------------------------------------- โซฟา ไม่มีบทพูด

func _sofa() -> void:
	add_to_group("no_hud")
	_busy = true
	_freeze(true)
	grace.show()
	player.global_position = iso(238, 300)
	grace.global_position = iso(216, 284)
	AudioManager.play_music("parlor_quiet")
	await _fade(0.0, 1.2)
	if not is_inside_tree(): return
	_walk(grace, [iso(222, 180), iso(226, 74)], 140.0)
	await _walk(player, [iso(214, 190), iso(212, 100), iso(186, 74)], 140.0)
	if not is_inside_tree(): return
	await _wait(0.3)
	if not is_inside_tree(): return
	player.hide()
	grace.hide()
	sit_alice.show()
	sit_grace.show()
	_breathe(sit_alice, 0.0)
	_breathe(sit_grace, 0.7)
	await _zoom(1.05, 5.0, Vector2(20, -30))
	if not is_inside_tree(): return
	await _wait(1.4)
	if not is_inside_tree(): return
	AudioManager.stop_music(0.1)
	black.color.a = 1.0
	AudioManager.play_sfx("door_thud", 2.0)
	await _wait(1.6)
	if not is_inside_tree(): return
	for i in 2:
		AudioManager.play_sfx("box_drag", -2.0 - i * 5.0)
		await _wait(1.7)
		if not is_inside_tree(): return
	_goto("bed", "house_bedroom", "Spawn_Default", 0.1)

func _breathe(who: Sprite2D, delay: float) -> void:
	var home := who.scale.y
	var tween := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.1 + delay)
	tween.tween_property(who, "scale:y", home * 1.02, 1.3)
	tween.tween_property(who, "scale:y", home, 1.3)

# ---------------------------------------------------------------- แม่

func _mother_waits() -> void:
	_busy = true
	_freeze(true)
	_show(mother, true)
	mother.global_position = iso(214, 104)
	await _fade(0.0, 0.8)
	if not is_inside_tree(): return
	if not _seen("slap"):
		await _walk(player, [iso(222, 178)], 120.0, "stand_up")
		if not is_inside_tree(): return
		await _say("house_mother")
		if not is_inside_tree(): return
		_mark("slap")
	_can_use($Interactables/Stairs, true)
	Hud.refresh_goal()
	_busy = false
	_freeze(false)

func _effect(effect_name: String, _block: Dictionary) -> void:
	if effect_name == "slap":
		var sprite: AnimatedSprite2D = mother.get_node("Sprite")
		sprite.play("attack")
		await _wait(0.35)
		if not is_inside_tree(): return
		AudioManager.play_sfx("battle_enemy_hit", 2.0)
		_blink(Color(1, 0.92, 0.94), 0.95, 0.5)
		_shake(11.0, 0.3)
		hero.flip_h = true
		hero.play("stand_side")
		var home := hero.position
		var tween := create_tween()
		tween.tween_property(hero, "position", home + Vector2(-16, 4), 0.07)
		tween.tween_property(hero, "position", home + Vector2(-9, 2), 0.5)
		tween.tween_interval(0.8)
		tween.tween_property(hero, "position", home, 0.4)
		await _wait(1.3)
		if is_inside_tree():
			sprite.play("idle")

# ---------------------------------------------------------------- ลงมาจากห้องสีแดง

func _come_down() -> void:
	_busy = true
	_freeze(true)
	if _seen("mother_gone"):
		AudioManager.stop_music(0.3)
		_told = _seen("mirror")
		await _fade(0.0, 1.2)
		if is_inside_tree(): _room_empty()
		return
	_show(mother, true)
	mother.global_position = iso(214, 104)
	(mother.get_node("Sprite") as AnimatedSprite2D).flip_h = true
	AudioManager.stop_music(0.3)
	hero.play("stand_down")
	for i in 4:
		AudioManager.play_sfx("footstep", -3.0)
		await _wait(0.55)
		if not is_inside_tree(): return
	await _fade(0.0, 1.2)
	if not is_inside_tree(): return
	await _say("house_mother_end")
	if not is_inside_tree(): return
	await _walk(player, [iso(120, 122), iso(188, 108)], 430.0)
	if not is_inside_tree(): return
	# ไม่ให้เห็นตอนลงมือ มืดไปทั้งห้องแล้วเหลือแต่ความเงียบ
	_blink(Color(0.75, 0.02, 0.08), 1.0, 1.4)
	black.color.a = 1.0
	AudioManager.play_sfx("battle_attack", 2.0)
	_show(mother, false)
	await _wait(0.5)
	if not is_inside_tree(): return
	AudioManager.play_sfx("door_thud", -2.0)
	await _wait(1.6)
	if not is_inside_tree(): return
	hero.play("stand_down")
	await _fade(0.0, 1.8)
	if not is_inside_tree(): return
	_mark("mother_gone")
	_room_empty()

func _room_empty() -> void:
	_can_use($Interactables/Mirror, true)
	_can_use($Interactables/Way_Out, true)
	Hud.refresh_goal()
	_busy = false
	_freeze(false)

func spot_prompt(spot: String) -> String:
	match spot:
		"Stairs": return "ขึ้นไปข้างบน"
		"Mirror": return "มองกระจก"
		"Way_Out": return "ออกไปหน้าบ้าน"
	return ""

func use_spot(spot: String) -> void:
	if _busy:
		return
	match spot:
		"Stairs":
			AudioManager.play_sfx("hall_steps", -4.0)
			_goto("red", "house_study", "Spawn_Default", 1.4)
		"Mirror":
			_told = true
			_mark("mirror")
			_blink(Color(0.8, 0.05, 0.12), 0.35, 1.2)
			await _say("house_mirror")
		"Way_Out":
			if not _told:
				_busy = true
				_freeze(true)
				await _walk(player, [iso(120, 262), iso(64, 268)], 150.0)
				if not is_inside_tree(): return
				_told = true
				_blink(Color(0.8, 0.05, 0.12), 0.35, 1.2)
				await _say("house_mirror")
				if not is_inside_tree(): return
			AudioManager.play_sfx("door_open")
			_goto("end", "house_front_red", "Spawn_Door", 1.4)

func goal_hint() -> String:
	match stage:
		"mother": return "ขึ้นบันไดไปข้างบน"
		"mother_end": return "เดินออกไปหน้าบ้าน"
	return ""
