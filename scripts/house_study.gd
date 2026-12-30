extends "res://scripts/house_room.gd"
## ห้องสีแดงชั้นบน: หยิบคัตเตอร์ เดินเข้าไปหาชายแก่ หยุดนิ่งทุกครั้งที่เขาหันมา ถึงตัวแล้วสู้ (battle.json: house_old_man)

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const START := [140.0, 262.0]
const NEAR := 128.0
const CAUGHT_HP := 8
const STILL_TOO_LONG := 8.0

var _creeping := false
var _taken := false
var _phase := "smoke"
var _left := 3.0
var _still := 0.0

@onready var man: Node2D = $WorldSort/Man
@onready var man_sprite: AnimatedSprite2D = $WorldSort/Man/Sprite
@onready var child: Node2D = $WorldSort/Child
@onready var cutter: Sprite2D = $Cutter

func _start() -> void:
	_can_use($Interactables/Way_Out, false)
	if stage == "after":
		_after()
		return
	_busy = true
	_freeze(true)
	if _seen("uncle_won"):  # เซฟไว้หลังชนะ: ไม่ต้องสู้ซ้ำ
		_spots_off()
		cutter.hide()
		_clear_man()
		await _fade(0.0, 1.8)
		if is_inside_tree():
			_leave_red()
		return
	await _fade(0.0, 1.8)
	if not is_inside_tree(): return
	if not GameState.has_flag("house_red_seen"):
		await _say("house_red_in")
		if not is_inside_tree(): return
		GameState.set_flag("house_red_seen")
	_busy = false
	_freeze(false)

func spot_prompt(spot: String) -> String:
	match spot:
		"Cutter": return "" if _creeping or stage == "after" else "หยิบคัตเตอร์"
		"Child": return "" if _creeping or stage == "after" else "ดูเด็กสาว"
		"Desk": return "" if _creeping else "ดูบนโต๊ะ"
		"Way_Out": return "ลงไปข้างล่าง"
	return ""

func use_spot(spot: String) -> void:
	if _busy:
		return
	match spot:
		"Cutter": _take()
		"Child": await _say("house_red_child")
		"Desk": await _say("house_red_desk")
		"Way_Out": _goto("mother_end", "house_living", "Spawn_Stairs", 1.0)

## จุดที่กดไม่ได้แล้วต้องออกจากกลุ่ม ไม่อย่างนั้นจะบังป้ายของจุดที่อยู่ติดกัน
func _spots_off() -> void:
	for spot in $Interactables.get_children():
		_can_use(spot, false)

# ---------------------------------------------------------------- เดินเข้าไปหา

func _take() -> void:
	_busy = true
	_taken = true
	_spots_off()
	cutter.hide()
	AudioManager.play_sfx("item_get")
	await _say("house_red_cutter")
	if not is_inside_tree(): return
	player.speed = 108.0
	_busy = true  # เชสเชียร์ห้ามโผล่ระหว่างนี้
	_creeping = true
	_set_phase("smoke")
	Hud.refresh_goal()

func _set_phase(next: String) -> void:
	_phase = next
	match next:
		"smoke":
			_left = randf_range(1.7, 3.0)
			man_sprite.play("smoke")
		"tremble":
			_left = randf_range(0.75, 0.95)
			man_sprite.play("tremble")
			AudioManager.play_sfx("door_handle", -2.0)
		"look":
			_left = randf_range(1.1, 1.6)
			man_sprite.play("look")
			AudioManager.play_sfx("horror_reveal", -18.0)

func _process(delta: float) -> void:
	if not _creeping or DialogueBox.active:
		return
	_left -= delta
	if _left <= 0.0:
		_set_phase({"smoke": "tremble", "tremble": "look", "look": "smoke"}[_phase])
	var moving := player.velocity.length() > 6.0
	_still = 0.0 if moving else _still + delta
	if _phase == "look" and moving and _left < 1.0:
		_caught()
	elif player.global_position.distance_to(man.global_position) < NEAR:
		_creeping = false
		_fight()
	elif _still > STILL_TOO_LONG:
		_still = 0.0
		_say("house_red_go")

func _caught() -> void:
	_creeping = false
	_freeze(true)
	AudioManager.play_sfx("battle_enemy_hit")
	_blink(Color(0.8, 0.02, 0.08), 0.9, 0.7)
	_shake(12.0, 0.35)
	GameState.set_value("hp", maxi(1, int(GameState.get_value("hp", 80)) - CAUGHT_HP))
	await _wait(0.25)
	if not is_inside_tree(): return
	await _fade(1.0, 0.25)
	if not is_inside_tree(): return
	player.global_position = iso(START[0], START[1])
	camera.reset_smoothing()
	_set_phase("smoke")
	await _fade(0.0, 0.5)
	if not is_inside_tree(): return
	if not GameState.has_flag("house_red_caught"):
		GameState.set_flag("house_red_caught")
		await _say("house_red_caught")
		if not is_inside_tree(): return
	_still = 0.0
	_freeze(false)
	_creeping = true

func _fight() -> void:
	_freeze(true)
	man_sprite.play("look")
	await _say("house_red_reach")
	if not is_inside_tree(): return
	GameState.set_value("hp", 80)
	GameState.set_value("mp", 12)
	var battle := (load(BATTLE_SCENE) as PackedScene).instantiate()
	add_child(battle)
	battle.start("house_old_man")
	var won: bool = await battle.finished
	if not won or not is_inside_tree():
		return
	GameState.set_flag("house_uncle_done")
	_mark("uncle_won")
	_clear_man()
	player.speed = 160.0
	_leave_red()

func _clear_man() -> void:
	AudioManager.stop_music(0.6)
	_show(man, false)
	(child.get_node("Sprite") as AnimatedSprite2D).play("side")
	Hud.refresh_goal()

func _leave_red() -> void:
	await _wait(0.8)
	if not is_inside_tree(): return
	await _say("house_red_win")
	if not is_inside_tree(): return
	_goto_white("c", "after", "house_study")

func _after() -> void:
	_show(man, false)
	_show(child, false)
	cutter.hide()
	_can_use($Interactables/Cutter, false)
	_can_use($Interactables/Child, false)
	AudioManager.stop_music(0.3)
	player.global_position = iso(210, 120)
	hero.play("stand_down")
	_can_use($Interactables/Way_Out, true)
	await _fade(0.0, 2.0)

func goal_hint() -> String:
	if stage == "after":
		return "ลงบันไดไปชั้นล่าง"
	if _seen("uncle_won"):
		return ""
	return "เดินเข้าไปหาเขา\n   หยุดนิ่งเมื่อเขาหันมา" if _taken else "หยิบของที่ตกอยู่บนพื้น"
