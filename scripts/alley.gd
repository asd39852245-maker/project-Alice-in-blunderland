extends "res://scripts/room_base.gd"
## ซอยคืนนั้น (บอสสุดท้าย) ค่า alley_stage เก็บว่าถึงตอนไหน โหลดเซฟหรือแพ้แล้วเริ่มต่อจากตอนนั้น
## ""       เดินไปหาแสงไฟ 3 รอบ รอบ 2-3 มีคนเดินตาม ห้ามหันกลับและห้ามยืนนาน (alley_steps.gd)
## "grins"  หารอยยิ้มอันจริงจากเสียงกระดิ่ง 3 รอบ (alley_grins.gd)
## "battle" สู้กับรอยยิ้มบนหน้าเกรซ (battle.json: alley_smile)
## "choice" เลือกฉากจบด้วยการเดิน: เข้าไปในแสง = ลืมตา / ไปหาเชสเชียร์ = นอนต่อ

const Endings := preload("res://scripts/endings.gd")
const STAGE := "alley_stage"
const LAP := "alley_lap"
const SCENE := "res://scenes/rooms/alley.tscn"
const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const HUB_SCENE := "res://scenes/part2/checker_room.tscn"
const WAKE_SCENE := "res://scenes/cutscenes/hospital_ending.tscn"
const SLEEP_SCENE := "res://scenes/cutscenes/sleep_ending.tscn"
const LAMP := Vector2(718, 545)
const LAPS := 3
const CLOSE_ORDER: Array[int] = [0, 6, 5, 1, 4, 2, 3]
const WINDOW_LIGHT: Array[int] = [0, 1, 1, 2, 2, 3, 3]  # หน้าต่างบานไหนใช้ไฟดวงไหนใน Gloom
const LAMP_LIGHTS: Array[int] = [4, 5]
const GRIN_ROUNDS := [[3, 3, 0.62], [4, 4, 0.54], [4, 6, 0.42]]
const GRIN_WATCH := Vector2(700, 850)
const WRONG_HP := 8
const GRACE_SPOT := Vector2(850, 612)

var lap := 1  # เก็บใน GameState ด้วย โหลดเซฟแล้วเริ่มต่อที่รอบเดิม
var _busy := false  # CheshireVisits อ่านค่านี้ ระหว่างเหตุการณ์จะไม่โผล่
var _walking := false
var _start_distance := 1.0
var _open_windows: Array[bool] = [true, true, true, true, true, true, true]
var _knocks := 0
var _wrong := 0

@onready var player := get_node(player_path) as CharacterBody2D
@onready var steps: CanvasLayer = $Steps
@onready var grins: Node = $Grins
@onready var cheshire: Node2D = $WorldSort/Cheshire
@onready var grace: Node2D = $WorldSort/Grace
@onready var black: ColorRect = $Curtain/Black
@onready var flash: TextureRect = $Flash/Picture

func _ready() -> void:
	super._ready()
	steps.caught.connect(_on_caught)
	_show_grace(false)
	for spot: String in ["Light", "Sleep", "Grace"]:
		_can_use($Interactables.get_node(spot), false)
	match str(GameState.get_value(STAGE, "")):
		"grins":
			_set_all_windows(false)
			_set_lamp(false)
			_grin_phase()
		"battle":
			_set_all_windows(false)
			_battle_phase(true)
		"choice":
			_open_choice()
		_:
			_walk_phase()

func _process(_delta: float) -> void:
	if not _walking:
		return
	var left: float = steps.distance()
	if lap == 2:
		# หน้าต่างปิดทีละบาน ช่วงแรกช้าให้มีเวลาไปเคาะ แล้วเร็วขึ้น ไม่เหลือสักบานก่อนถึงไฟ
		var passed := clampf(1.0 - left / _start_distance, 0.0, 1.0)
		var should_close := int(passed * passed * 1.45 * CLOSE_ORDER.size())
		for i in mini(should_close, CLOSE_ORDER.size()):
			if _open_windows[CLOSE_ORDER[i]]:
				_close_window(CLOSE_ORDER[i])
				break
	if left < 118.0:
		_walking = false
		steps.stop()
		_reached_lamp()

## ข้อความเป้าหมายบนจอ (hud.gd)
func goal_hint() -> String:
	match str(GameState.get_value(STAGE, "")):
		"":
			return "เดินไปหาแสงไฟ รอบที่ %d จาก %d%s" % [lap, LAPS, "\n   อย่าหันกลับ อย่าหยุดเดิน" if lap > 1 else ""]
		"grins":
			return "จำรอยยิ้มที่มีเสียงกระดิ่ง\n   แล้วเดินไปกด E"
		"choice":
			return "เดินเข้าไปในแสง หรือไปหา\n   เชสเชียร์ เลือกได้ทางเดียว"
	return ""

# ---------------------------------------------------------------- จุดกด E

func spot_prompt(spot: String) -> String:
	var stage := str(GameState.get_value(STAGE, ""))
	if spot.begins_with("Window"):
		var i := int(spot.trim_prefix("Window_"))
		return "เคาะหน้าต่าง" if stage == "" and _open_windows[i] else ""
	match spot:
		"Boy": return "คุยกับกระต่าย"
		"Light": return "เดินเข้าไปในแสง" if stage == "choice" else ""
		"Sleep": return "คุยกับเชสเชียร์" if stage == "choice" else ""
		"Grace": return "คุยกับเกรซ" if stage == "choice" else ""
	return ""

func use_spot(spot: String) -> void:
	if spot.begins_with("Window"):
		_knock(int(spot.trim_prefix("Window_")))
		return
	match spot:
		"Boy":
			match str(GameState.get_value(STAGE, "")):
				"": await _say("alley_boy_walk")
				"choice": await _say("alley_boy_choice")
				_: await _say("alley_boy_later")
			await _ask_leave()
		"Grace": await _talk_grace()
		"Light": await _ask_ending("alley_light_ask", "จะลืมตาไหม", ["ลืมตา", "ยังก่อน"], WAKE_SCENE)
		"Sleep": await _ask_ending("alley_sleep_ask", "จะอยู่ที่นี่ต่อไหม", ["นอนต่อ", "ยังก่อน"], SLEEP_SCENE)

## เคยเห็นฉากจบแล้วและยังมีคำที่หายไป = คืนคำนั้นให้เธอได้ จะได้ไม่ต้องเล่นใหม่ทั้งเกม
func _talk_grace() -> void:
	if Endings.missing().is_empty() or Endings.seen().is_empty():
		await _say("alley_grace")
		return
	await _say("alley_grace_give")
	if not is_inside_tree() or await DialogueBox.ask("", "จะคืนคำที่หายไปให้เกรซไหม", ["คืนให้เธอ", "ไว้ก่อน"]) != 0:
		return
	for side: String in Endings.missing():
		GameState.set_flag("truth_" + side)
		GameState.set_flag("truth_%s_lost" % side, false)
	await _say("alley_grace_given")

## กลับไปเตรียมตัวที่ห้องหมากรุกได้เสมอ กระต่ายจะรอพากลับมาที่นั่น
func _ask_leave() -> void:
	if not is_inside_tree() or await DialogueBox.ask("", "จะกลับห้องหมากรุกก่อนไหม", ["ยังไม่กลับ", "กลับก่อน"]) != 1:
		return
	if not is_inside_tree():
		return
	_walking = false
	steps.stop()
	_freeze(true)
	await _fade(1.0, 0.8)
	if is_inside_tree():
		GameState.set_value("spawn", "Spawn_FromSouthClear")
		get_tree().change_scene_to_file(HUB_SCENE)

## เคาะหน้าต่าง: มีคนมายืนหลังม่าน แล้วม่านก็ปิด ไม่หยุดเกม เสียงเท้ายังเดินต่อ
func _knock(i: int) -> void:
	if not _open_windows[i] or not _walking:
		return
	_open_windows[i] = false
	_knocks += 1
	GameState.set_value("alley_knocks", int(GameState.get_value("alley_knocks", 0)) + 1)
	player.prompt_label.hide()
	AudioManager.play_sfx("door_knock", -4.0)
	steps.caption(["ช่วยด้วยค่ะ!", "มีใครอยู่ไหมคะ!", "เปิดหน่อย ขอร้อง!"][_knocks % 3], 1.6)
	await _wait(0.8)
	if not is_inside_tree():
		return
	_window("Who", i).show()
	await _wait(1.0)
	if not is_inside_tree():
		return
	_open_windows[i] = true
	_close_window(i)
	steps.caption(["(ม่านปิด)", "(เขาเห็นเธอแล้ว แล้วก็ปิดม่าน)", "(ไฟดับลงเงียบๆ)"][_knocks % 3], 2.0)

# ---------------------------------------------------------------- ตอนที่ 1: คนข้างหลัง

func _walk_phase() -> void:
	_busy = true
	lap = clampi(int(GameState.get_value(LAP, 1)), 1, LAPS)
	Hud.refresh_goal.call_deferred()
	_freeze(true)
	AudioManager.stop_music(1.5)
	if not GameState.has_flag("alley_entered"):
		await _wait(0.8)
		if not is_inside_tree():
			return
		await _say("alley_enter")
		if not is_inside_tree():
			return
		GameState.set_flag("alley_entered")
	_begin_lap()

func _begin_lap() -> void:
	player.global_position = $Spawns/Spawn_Default.global_position
	_freeze(true)
	_set_all_windows(lap < 3)
	if black.color.a > 0.0:
		await _fade(0.0, 0.7)
		if not is_inside_tree():
			return
	var key := "alley_lap_%d" % lap
	if lap > 1 and not GameState.has_flag("seen_" + key):
		GameState.set_flag("seen_" + key)
		await _say(key)
		if not is_inside_tree():
			return
	_freeze(false)
	steps.begin(lap, LAMP)
	_start_distance = steps.distance()
	_walking = true

func _reached_lamp() -> void:
	_freeze(true)
	if lap < LAPS:
		await _fade(1.0, 0.45)
		if not is_inside_tree():
			return
		lap += 1
		GameState.set_value(LAP, lap)
		await _wait(0.5)
		if is_inside_tree():
			_begin_lap()
		return
	await _walk_player(Vector2(690, 640))
	if not is_inside_tree():
		return
	await _say("alley_reach_light")
	if not is_inside_tree():
		return
	GameState.set_value(LAP, 1)
	GameState.set_value(STAGE, "grins")
	_grin_phase()

## หันกลับหรือยืนนานเกินไป: จอดับ แล้วเริ่มรอบเดิมใหม่ ไม่ใช่เกมโอเวอร์
func _on_caught(turned: bool) -> void:
	if not _walking:
		return
	_walking = false
	steps.stop()
	_freeze(true)
	AudioManager.play_sfx("horror_reveal", -8.0)
	black.color.a = 1.0
	steps.caption("“ผมสวยนะ”", 1.8)
	await _wait(2.0)
	if not is_inside_tree():
		return
	steps.caption("อย่าหัน" if turned else "อย่าหยุดเดิน", 1.6)
	await _wait(1.6)
	if is_inside_tree():
		_begin_lap()

# ---------------------------------------------------------------- ตอนที่ 3: เหลือแต่รอยยิ้ม

func _grin_phase() -> void:
	_busy = true
	_freeze(true)
	for i in GRIN_ROUNDS.size():
		_wrong = 0
		while true:
			await _walk_player(GRIN_WATCH)
			if not is_inside_tree():
				return
			steps.caption("ดูให้ดี อันจริงมีกระดิ่ง", 2.2)
			var rule: Array = GRIN_ROUNDS[i]
			await grins.shuffle(rule[0], maxi(2, int(rule[1]) - _wrong), float(rule[2]) * (1.0 + 0.2 * _wrong))
			if not is_inside_tree():
				return
			steps.caption("เดินไปหาอันที่มีกระดิ่ง แล้วกด E", 3.0)
			_freeze(false)
			var right: bool = await grins.picked
			if not is_inside_tree():
				return
			_freeze(true)
			await grins.reveal()
			if not is_inside_tree():
				return
			if right:
				break
			_wrong += 1
			GameState.set_value("hp", maxi(1, int(GameState.get_value("hp", 80)) - WRONG_HP))
			steps.caption("สติ -%d" % WRONG_HP, 1.6)
			await _say("alley_grin_wrong")
			if not is_inside_tree():
				return
		await _say("alley_grin_%d" % (i + 1))
		if not is_inside_tree():
			return
	GameState.set_value(STAGE, "battle")
	_battle_phase(false)

# ---------------------------------------------------------------- ตอนที่ 4: รอยยิ้มบนหน้าเกรซ

func _battle_phase(retry: bool) -> void:
	_busy = true
	_freeze(true)
	_show_grace(true)
	if retry:
		player.global_position = Vector2(690, 690)
		await _wait(0.6)
		if not is_inside_tree():
			return
		await _say("alley_retry")
		if not is_inside_tree():
			return
	# เข้าบอสสุดท้ายด้วยสติเต็มเสมอ ที่เสียไปในด่านรอยยิ้มไม่ตามมา
	GameState.set_value("hp", 80)
	GameState.set_value("mp", 12)
	var battle := (load(BATTLE_SCENE) as PackedScene).instantiate()
	add_child(battle)
	steps.caption("", 0.01)
	battle.start("alley_smile")
	var won: bool = await battle.finished
	if not won or not is_inside_tree():
		return
	AudioManager.stop_music(0.6)
	$WorldSort/Grace/Smile.hide()
	_set_window(2, true)  # มีคนเปิดไฟขึ้นมาหนึ่งบาน
	await _wait(0.8)
	if not is_inside_tree():
		return
	await _say("alley_after")
	if not is_inside_tree():
		return
	GameState.set_value(STAGE, "choice")
	_open_choice()

func _open_choice() -> void:
	_busy = true
	_set_all_windows(false)
	_set_window(2, true)
	_set_lamp(true)
	_show_grace(true)
	$WorldSort/Grace/Smile.hide()
	cheshire.global_position = $Spawns/Cheshire_Choice.global_position
	cheshire.idle()
	AudioManager.play_scene_music(SCENE)
	for spot: String in ["Light", "Sleep", "Grace"]:
		_can_use($Interactables.get_node(spot), true)
	_freeze(false)

func _ask_ending(line: String, question: String, options: Array, scene: String) -> void:
	await _say(line)
	if not is_inside_tree():
		return
	if await DialogueBox.ask("", question, options) != 0 or not is_inside_tree():
		return
	_freeze(true)
	AudioManager.stop_music(1.4)
	await _fade(1.0, 1.4)
	if not is_inside_tree():
		return
	if scene == SLEEP_SCENE:
		GameState.set_value(Endings.NOW, "sleep")
	if not ResourceLoader.exists(scene):
		push_warning("ยังไม่มีฉากจบ: " + scene)
		await _fade(0.0, 0.8)
		if is_inside_tree():
			_freeze(false)
		return
	get_tree().change_scene_to_file(scene)

# ---------------------------------------------------------------- ตัวช่วย

func _window(kind: String, i: int) -> Sprite2D:
	return $Events.get_node("%s%d" % [kind, i]) as Sprite2D

func _close_window(i: int) -> void:
	_set_window(i, false)
	AudioManager.play_sfx("door_locked", -12.0)

## เปิดปิดจุดกด E ด้วยกลุ่ม ไม่ใช้ monitorable เพราะถ้าอลิซยืนทับอยู่ตอนเปิด Godot จะไม่เห็นจุดนั้นจนกว่าจะเดินออกไปก่อน
func _can_use(spot: Node, on: bool) -> void:
	if on:
		spot.add_to_group("interactable")
	else:
		spot.remove_from_group("interactable")

func _set_window(i: int, open: bool) -> void:
	_open_windows[i] = open
	_window("Win", i).visible = not open
	_window("Who", i).hide()
	var can_knock := open and str(GameState.get_value(STAGE, "")) == ""
	_can_use($Interactables.get_node("Window_%d" % i), can_knock)
	var any_open := false
	for w in _open_windows.size():
		if WINDOW_LIGHT[w] == WINDOW_LIGHT[i] and _open_windows[w]:
			any_open = true
	_light(WINDOW_LIGHT[i], any_open)
	$Events/FloorWinOff.visible = not _open_windows.has(true)

func _set_all_windows(open: bool) -> void:
	for i in _open_windows.size():
		_set_window(i, open)

func _set_lamp(on: bool) -> void:
	$WorldSort/LampOff.visible = not on
	$Events/FloorLampOff.visible = not on
	for i in LAMP_LIGHTS:
		_light(i, on)

func _light(i: int, on: bool) -> void:
	var gloom := $Gloom
	if i < gloom._base_energy.size():
		gloom._base_energy[i] = gloom.light_energy if on else 0.0

func _show_grace(on: bool) -> void:
	grace.visible = on
	grace.position = GRACE_SPOT
	$WorldSort/Grace/Smile.visible = on
	$WorldSort/Grace/Body/CollisionShape2D.set_deferred("disabled", not on)

func _freeze(on: bool) -> void:
	player.velocity = Vector2.ZERO
	player.set_physics_process(not on)
	player.set_process_unhandled_input(not on)
	if on:
		player.prompt_label.hide()

func _fade(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(black, "color:a", alpha, seconds)
	await tween.finished

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout

func _walk_player(to: Vector2) -> void:
	_freeze(true)
	var sprite: AnimatedSprite2D = player.get_node("Sprite")
	if player.global_position.distance_to(to) > 6.0:
		sprite.flip_h = to.x < player.global_position.x
		sprite.play("walk_side")
		var tween := create_tween()
		tween.tween_property(player, "global_position", to, clampf(player.global_position.distance_to(to) / 220.0, 0.2, 2.0))
		await tween.finished
	sprite.flip_h = false
	sprite.play("stand_side")

func _say(id: String) -> void:
	while DialogueBox.active or DialogueBox.playing_blocks:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await DialogueBox.play_blocks(DialogueBox.get_entry(id).get("blocks", []), _effect)

func _effect(effect: String, _block: Dictionary) -> void:
	match effect:
		"sightings":
			for i in 4:
				flash.texture = load("res://assets/props/man/seen_%d.png" % (i + 1))
				flash.show()
				AudioManager.play_sfx("illusion_crack", -12.0)
				await _wait(0.75)
				if not is_inside_tree():
					return
			flash.hide()
		"cheshire":
			cheshire.global_position = $Spawns/Cheshire_Lamp.global_position
			await cheshire.appear()
		"cheshire_back":
			_set_lamp(true)
			cheshire.global_position = $Spawns/Cheshire_Choice.global_position
			await cheshire.appear()
		"cheshire_gone":
			AudioManager.play_sfx("vanish")
			await cheshire.vanish()
		"taunt":
			cheshire.taunt(0.0)
		"idle":
			cheshire.idle()
		"lamp_off":
			AudioManager.play_sfx("illusion_crack", -8.0)
			_set_lamp(false)
			await _wait(0.7)
		"lamp_on":
			_set_lamp(true)
			await _wait(0.5)
		"grace":
			_show_grace(true)
			AudioManager.play_sfx("horror_reveal", -8.0)
			await _wait(0.9)
