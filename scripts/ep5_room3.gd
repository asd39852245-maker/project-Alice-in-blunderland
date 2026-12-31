extends "res://scripts/ep5_room.gd"
## ห้องที่ 3: เกรซกับแม่ที่กลายร่าง สู้ชนะแล้วประตูด้านในเปิด

const BATTLE := preload("res://scenes/battle/battle_pair.tscn")
const WON := "ep5_boss_won"
const SHAKEN: Array[Texture2D] = [
	preload("res://assets/characters/house/alice_shaken_1.png"),
	preload("res://assets/characters/house/alice_shaken_2.png"),
	preload("res://assets/characters/house/alice_shaken_3.png"),
	preload("res://assets/characters/house/alice_shaken_4.png"),
]
const AFTER := "ep5_boss_after"  ## คุยกันหลังสู้จบแล้ว

@onready var grace: Node2D = $WorldSort/Grace
@onready var mother: Node2D = $WorldSort/Mother
@onready var stand := iso(164, 208)  # ข้างหน้าเกรซ ไม่ซ้อนกัน

func _open() -> void:
	if GameState.has_flag(WON):
		# บันทึกไว้ระหว่างสู้จบกับคุยจบ: เล่นช่วงที่ค้างต่อ
		if not GameState.has_flag(AFTER) and not GameState.has_flag("ep5_xo_met"):
			_busy = true
			_freeze(true)
			_show(grace, true)
			_solid(grace, false)
			await _after()
			return
		await _fade(0.0, 0.7)
		return
	_busy = true
	_freeze(true)
	_show(grace, true)
	_show(mother, true)
	_solid(grace, false)
	_solid(mother, false)
	hero.flip_h = true
	hero.play("stand_side")
	await _fade(0.0, 0.9)
	await _zoom(0.85, 0.9, Vector2(740, 560) - player.global_position)
	# แม่ขยับเข้าหาเกรซ อลิซพุ่งเข้าไปขวาง
	AudioManager.play_sfx("mother_roar", -6.0)
	create_tween().tween_property(mother, "global_position", iso(118, 118), 0.9)
	_shake(4.0, 0.6)
	await _wait(0.45)
	_zoom(0.95, 0.5, Vector2(46, -92))
	await _walk(player, [iso(236, 206), stand], 430.0)
	_face(player, mother.global_position)
	await _wait(0.25)
	await _say("r3_meet")
	if not is_inside_tree():
		return
	var battle: Node = BATTLE.instantiate()
	add_child(battle)
	battle.start("ep5_the_mother")
	var won: bool = await battle.finished
	if not won or not is_inside_tree():
		return
	GameState.set_flag(WON)
	await _after()

func _after() -> void:
	mother.hide()
	black.color.a = 1.0
	player.global_position = stand
	grace.global_position = stand + Vector2(130, -8)
	_face(grace, player.global_position)
	# อลิซยังมองไปทางที่แม่ล้ม เกรซเดินเข้ามาจากข้างหลัง
	_face(player, stand + Vector2(-100, 0))
	await _wait(0.6)
	await _fade(0.0, 1.0)
	_zoom(1.25, 0.8, Vector2(58, 0))
	await _walk(grace, [stand + Vector2(84, 3)], 120.0)
	_face(grace, player.global_position)
	await _grab()
	await _say("r3_after")
	if not is_inside_tree():
		return
	GameState.set_flag(AFTER)
	await _zoom(0.8, 0.8)
	await _walk(grace, [iso(200, 90), iso(162, 34)], 170.0, "stand_up")
	AudioManager.play_sfx("door_open")
	await create_tween().tween_property(grace, "modulate:a", 0.0, 0.4).finished
	_show(grace, false)
	_freeze(false)
	_busy = false
	Hud.refresh_goal()

## เกรซจับไหล่จากข้างหลังแล้วเขย่า อลิซหันกลับมาตอนเกรซปล่อยมือ
## เฟรมท่า reach: 0 ยกแขน, 1 มือวางบนไหล่, 2-3 ผลัก, 4-5 ดึงกลับ (ภาพหลังของแต่ละคู่ผมแกว่งตามทัน), 6-7 ผมแกว่งจนนิ่ง
func _grab() -> void:
	var hands: AnimatedSprite2D = grace.get_node("Sprite")
	hands.play("reach")
	hands.pause()
	hands.frame = 0
	await _wait(0.16)
	AudioManager.play_sfx("footstep")
	await create_tween().tween_property(grace, "global_position", stand + Vector2(54, 3), 0.16).finished
	hands.frame = 1
	await _wait(0.45)
	var still := hero.sprite_frames
	var shaken := still.duplicate() as SpriteFrames
	shaken.add_animation("shaken")
	for picture: Texture2D in SHAKEN:
		shaken.add_frame("shaken", picture)
	hero.sprite_frames = shaken
	hero.play("shaken")
	hero.pause()
	for i in 6:
		var pull := i % 2
		hero.position.x = -1.96 + (4.9 if pull else -4.9)
		for late in 2:
			hero.frame = pull * 2 + late
			hands.frame = 2 + pull * 2 + late
			await _wait(0.06)
	hero.position.x = -1.96
	hero.sprite_frames = still
	hero.play("stand_side")
	for frame: int in [6, 7, 1]:
		hands.frame = frame
		await _wait(0.13)
	await _wait(0.25)
	hands.frame = 0
	await _wait(0.12)
	hands.play("stand_side")
	# ปล่อยแล้วถอยครึ่งก้าว อลิซหันมาคุยกันในระยะปกติ
	await create_tween().tween_property(grace, "global_position", stand + Vector2(118, 1), 0.35).finished
	_face(player, grace.global_position)
	await _wait(0.25)

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	return "เปิดประตู" if spot == "Door" else "ออกไป"

func use_spot(spot: String) -> void:
	if spot == "Door":
		_move_to("ep5_room3b")
	else:
		_move_to("ep5_hall", "Spawn_3")

func goal_hint() -> String:
	if not GameState.has_flag(WON):
		return "ไปหาเกรซ"
	return "ตามเกรซเข้าประตูไป" if not GameState.has_flag("ep5_xo_won") else _goal()
