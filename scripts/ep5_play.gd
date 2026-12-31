extends "res://scripts/ep5_room.gd"
## สนามเด็กเล่นตอนกลางวัน เด็กสาวหายไปแล้ว เหลือเชสเชียร์ที่มองเนินดินอยู่เงียบๆ

const BACK := "res://assets/characters/ep5/cheshire_back_%d.png"
const BESIDE := [Vector2(115, 158), Vector2(110, 262)]  ## ที่ยืนคุย ข้างเชสเชียร์ พ้นปราสาททราย

@onready var cheshire: Node2D = $WorldSort/Cheshire

var look := Vector2.ZERO  ## จุดกล้องตอนคุย

func _open() -> void:
	if GameState.has_flag("ep5_cat_gone"):  # โหลดเซฟหลังคุยจบ
		cheshire.hide()
		_night()
		return
	_busy = true
	_freeze(true)
	_look_at_mound()
	hero.play("stand_up")
	_fade(0.0, 1.2)
	await _walk(player, [iso(226, 236)], 170.0, "stand_side")
	if not is_inside_tree(): return
	await _wait(0.4)
	if not is_inside_tree(): return
	_freeze(false)
	_busy = false

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	return "คุย" if spot == "Cheshire" else "ดูชิงช้า"

func use_spot(spot: String) -> void:
	if _busy:
		return
	if spot == "Swing":
		await _talk("play_swing")
		return
	_busy = true
	_freeze(true)
	var here := room_at(player.global_position)
	var beside: Vector2 = BESIDE[0] if here.distance_to(BESIDE[0]) < here.distance_to(BESIDE[1]) else BESIDE[1]
	await _walk(player, [iso(beside.x, beside.y)], 150.0)
	if not is_inside_tree(): return
	_face(player, cheshire.global_position)
	look = (cheshire.global_position - player.global_position) * 0.5 + Vector2(0, 10)
	_zoom(1.1, 1.6, look)
	await _say("play_cat")
	if not is_inside_tree(): return
	await cheshire.vanish()
	if not is_inside_tree(): return
	await _wait(0.7)
	if not is_inside_tree(): return
	await _say("play_name")
	if not is_inside_tree(): return
	GameState.set_flag("ep5_cat_gone")
	_night()

## หันหลังให้เรา มองเนินดินอยู่เงียบๆ
func _look_at_mound() -> void:
	var frames: SpriteFrames = cheshire.sprite.sprite_frames.duplicate()
	frames.add_animation("back")
	frames.set_animation_speed("back", 1.4)
	for i in 2:
		frames.add_frame("back", load(BACK % (i + 1)))
	cheshire.sprite.sprite_frames = frames
	cheshire.sprite.play("back")

func _night() -> void:
	_move_to("ep5_front", "Spawn_Default", "", 2.4)

func _effect(effect_name: String, _block: Dictionary) -> void:
	match effect_name:
		"nod":
			var home := hero.position.y
			for i in 2:
				var tween := create_tween()
				tween.tween_property(hero, "position:y", home + 5.0, 0.16)
				tween.tween_property(hero, "position:y", home, 0.2)
				await tween.finished
				if not is_inside_tree(): return
		"turn":
			cheshire.sprite.play("idle")
			await _wait(0.4)
		"grin":
			cheshire.taunt(1.8)
		"frozen":
			# ไม่มีแม่ให้กลับไปหา ทุกอย่างหยุดไปชั่วครู่
			AudioManager.stop_music(0.3)
			AudioManager.play_sfx("horror_reveal", -8.0)
			hero.pause()
			_blink(Color(0.75, 0.05, 0.12), 0.28, 1.4)
			_zoom(1.45, 1.4, Vector2(10, -40))
			await _wait(2.2)
			if not is_inside_tree(): return
			hero.play("stand_side")
			_zoom(1.1, 1.4, look)

func goal_hint() -> String:
	return "ตามหาเด็กสาวคนนั้น" if GameState.has_flag("ep5_cat_gone") else "มีใครบางคนมองเนินดินอยู่"
