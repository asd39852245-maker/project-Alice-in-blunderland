extends "res://scripts/cutscene_player.gd"
## ริมแม่น้ำก่อนฟ้าสาง: เด็กสาวชุดขาวเดินเท้าเปล่าไปดูพระอาทิตย์ขึ้น จบแล้วกลับไปห้องที่เพิ่งร้องไห้

var _text: Dictionary = {}
var _time := 0.0

@onready var world: Node2D = $World
@onready var girl: Node2D = $World/Girl
@onready var body: AnimatedSprite2D = $World/Girl/Sprite
@onready var roses: Sprite2D = $World/Girl/Roses

func _load_steps() -> void:
	done_flag = "ep5_river_seen"
	next_scene = "res://scenes/rooms/ep5_room3c.tscn"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ep5.json"))
	if parsed is Dictionary:
		_text = parsed

func _run() -> void:
	AudioManager.play_music("opening", 2.0)
	# ฟ้าค่อยๆ สางตลอดฉาก
	world.modulate = Color(0.66, 0.66, 0.86)
	create_tween().tween_property(world, "modulate", Color.WHITE, 15.0)
	await _wait(0.8)
	if _gone(): return
	_fade_to(0.0, 3.0)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera, "position", Vector2(660, 300), 8.0)
	await _stroll(680.0, 8.4)
	if _gone(): return
	# หันไปหาแสงแรก
	body.play("stand_up")
	roses.show_behind_parent = true
	roses.position = Vector2(26, -52)
	await _wait(2.2)
	if _gone(): return
	var glide := create_tween().set_trans(Tween.TRANS_SINE)
	glide.tween_property(camera, "position", Vector2(700, 370), 1.6)
	await glide.finished
	if _gone(): return
	for block: Variant in _text.get("river", []):
		await DialogueBox.play_blocks([block])
		if _gone(): return
	await _wait(1.6)
	if _gone(): return
	AudioManager.stop_music(2.2)
	await _fade_to(1.0, 2.4)
	if not _gone():
		_finish()

func _stroll(to_x: float, seconds: float) -> void:
	body.flip_h = false
	body.play("walk_side", 0.6)
	var tween := create_tween()
	tween.tween_property(girl, "position:x", to_x, seconds)
	var step := 0.0
	while tween.is_running():
		await get_tree().process_frame
		if _gone(): return
		step += get_process_delta_time()
		if step > 0.62:
			step = 0.0
			_play_sfx("footstep", -16.0)

func _process(delta: float) -> void:
	super._process(delta)
	_time += delta
	$World/Water.frame = int(_time * 4.0) % 8

func _gone() -> bool:
	return _skipping or _done or not is_inside_tree()
