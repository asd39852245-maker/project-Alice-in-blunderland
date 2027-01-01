extends Node2D
## Data-driven cutscene runner.
## Reads a JSON step list (default: data/cutscenes/prologue_walk_home.json) and plays it
## without player control. The root scene must be in the "no_hud" group so Hud, the
## save button, the pause menu and SaveManager.can_save() stay off.
##
## Step types: wait, fade, flash, dialogue, sfx, anim, flip, walk, tween, shake, flag, scene.
## Holding Esc (ui_cancel) for skip_hold_seconds skips the whole cutscene safely.

signal cutscene_finished

@export_file("*.json") var steps_path := "res://data/cutscenes/prologue_walk_home.json"
@export_file("*.tscn") var next_scene := "res://scenes/part2/checker_room.tscn"
@export var done_flag := "prologue_seen"
@export var autostart := true
@export var skip_hold_seconds := 1.0

var step_index := -1
var current_id := ""

var _steps: Array = []
var _skipping := false
var _done := false
var _tween: Tween
var _skip_hold := 0.0
var _cutscene_sfx: Array[AudioStreamPlayer] = []

@onready var fade: ColorRect = $FadeLayer/Fade
@onready var flash: ColorRect = $FadeLayer/Flash
@onready var skip_bar: ProgressBar = $SkipLayer/SkipBar
@onready var camera: Camera2D = $Camera2D

func _ready() -> void:
	add_to_group("no_hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	skip_bar.max_value = 1.0
	skip_bar.value = 0.0
	_load_steps()
	_hide_placeholders_with_art()
	if autostart:
		_run.call_deferred()

func _load_steps() -> void:
	if not FileAccess.file_exists(steps_path):
		push_error("cutscene: missing step file " + steps_path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(steps_path))
	if not parsed is Dictionary:
		push_error("cutscene: invalid JSON " + steps_path)
		return
	_steps = parsed.get("steps", [])
	if str(parsed.get("next_scene", "")) != "":
		next_scene = str(parsed["next_scene"])
	if str(parsed.get("done_flag", "")) != "":
		done_flag = str(parsed["done_flag"])

func _process(delta: float) -> void:
	if not autostart or _done or _skipping:
		return
	if Input.is_action_pressed("ui_cancel"):
		_skip_hold += delta
		skip_bar.value = clampf(_skip_hold / maxf(skip_hold_seconds, 0.05), 0.0, 1.0)
		if _skip_hold >= skip_hold_seconds:
			_skip_now()
	else:
		_skip_hold = 0.0
		skip_bar.value = 0.0

# ---------------------------------------------------------------- sequence

func _run() -> void:
	for i in _steps.size():
		if not is_inside_tree() or _skipping or _done:
			return
		var step = _steps[i]
		if not step is Dictionary:
			continue
		step_index = i
		current_id = str(step.get("id", ""))
		await _do_step(step)
	if not is_inside_tree() or _skipping or _done:
		return
	_finish()

func _do_step(step: Dictionary) -> void:
	match str(step.get("type", "")):
		"wait":
			await _wait(float(step.get("seconds", 0.5)))
		"fade":
			await _fade_to(float(step.get("to", 0.0)), float(step.get("seconds", 0.5)))
		"flash":
			await _flash(step)
		"dialogue":
			await _dialogue(str(step.get("entry", "")))
		"sfx":
			_play_sfx(str(step.get("name", "ui_confirm")), float(step.get("volume_db", 0.0)))
		"anim":
			_anim(step)
		"flip":
			_flip(step)
		"walk":
			await _walk(step)
		"tween":
			await _tween_tracks(step)
		"shake":
			await _shake(float(step.get("strength", 12.0)), float(step.get("seconds", 0.35)))
		"flag":
			GameState.set_flag(str(step.get("name", "")), bool(step.get("value", true)))
		"scene":
			_finish(str(step.get("path", next_scene)))
		_:
			push_warning("cutscene: unknown step type '%s' at %d" % [str(step.get("type", "")), step_index])

func _finish(path: String = "") -> void:
	if _done:
		return
	_done = true
	if done_flag != "":
		GameState.set_flag(done_flag)
	if _tween and _tween.is_valid():
		_tween.kill()
	# The cutscene's own stings stop at the handoff; other audio is untouched.
	_stop_cutscene_sfx(0.0)
	var target := path if path != "" else next_scene
	if not ResourceLoader.exists(target):
		push_warning("cutscene: missing next scene %s, falling back to the main menu" % target)
		target = "res://scenes/ui/main_menu.tscn"
	if not ResourceLoader.exists(target):
		push_error("cutscene: missing fallback scene " + target)
		return
	cutscene_finished.emit()
	get_tree().change_scene_to_file(target)

# ---------------------------------------------------------------- skip

func _skip_now() -> void:
	if _skipping or _done:
		return
	_skipping = true
	if DialogueBox.active:
		DialogueBox.cancel()
	if _tween and _tween.is_valid():
		_tween.kill()
	_play_sfx("ui_confirm")
	await _fade_to(1.0, 0.15)
	await _stop_cutscene_sfx(0.2)
	if not is_inside_tree():
		return
	_finish()

# ---------------------------------------------------------------- audio

func _play_sfx(id: String, volume_db_offset := 0.0) -> void:
	var player := AudioManager.play_sfx(id, volume_db_offset)
	if player != null and not _cutscene_sfx.has(player):
		_cutscene_sfx.append(player)

## Stops only the sounds this cutscene started (pooled players may repeat, so unique).
func _stop_cutscene_sfx(fade_seconds := 0.2) -> void:
	if _cutscene_sfx.is_empty():
		return
	var players := _cutscene_sfx.duplicate()
	_cutscene_sfx.clear()
	await AudioManager.stop_sfx_players(players, fade_seconds)

func _exit_tree() -> void:
	# Safety net: a cutscene freed by any path never leaves its stings playing.
	if is_instance_valid(AudioManager):
		_stop_cutscene_sfx(0.0)

## Hide placeholder drawing for every layer that already has real art assigned.
func _hide_placeholders_with_art() -> void:
	var pairs := {
		"World/Sky": ["PlaceholderArt/SkyFill", "PlaceholderArt/Notice"],
		"World/Ground": ["PlaceholderArt/GroundFill", "PlaceholderArt/NearStrip"],
		"World/Far": [],
		"World/Foreground": [],
		"World/Streetlight/Prop": ["World/Streetlight/Pole"],
		"World/Bush/Prop": ["World/Bush/Fill"],
	}
	for art_path in pairs:
		var art := get_node_or_null(art_path) as Sprite2D
		if art == null or art.texture == null:
			continue
		for placeholder_path in pairs[art_path]:
			var placeholder := get_node_or_null(placeholder_path)
			if placeholder is CanvasItem:
				placeholder.hide()

# ---------------------------------------------------------------- helpers

func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		if _skipping or _done:
			return
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()

func _fade_to(alpha: float, seconds: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(fade, "color:a", clampf(alpha, 0.0, 1.0), maxf(seconds, 0.01))
	await _tween.finished

func _flash(step: Dictionary) -> void:
	var col: Array = step.get("color", [0.95, 0.25, 0.25])
	var rgb := Color(0.95, 0.25, 0.25, 1.0)
	if col.size() >= 3:
		rgb = Color(float(col[0]), float(col[1]), float(col[2]), 1.0)
	flash.color = Color(rgb.r, rgb.g, rgb.b, clampf(float(step.get("alpha", 0.7)), 0.0, 1.0))
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(flash, "color:a", 0.0, maxf(float(step.get("seconds", 0.22)), 0.01))
	await _tween.finished

func _dialogue(entry_id: String) -> void:
	if entry_id == "":
		return
	var entry: Dictionary = DialogueBox.get_entry(entry_id)
	if entry.is_empty():
		push_warning("cutscene: unknown dialogue entry " + entry_id)
		return
	if entry.has("blocks"):
		# Play one block at a time so a skip (hold Esc) cannot leave the next block open.
		for block in entry.get("blocks", []):
			if _skipping or _done or not is_inside_tree():
				return
			await DialogueBox.play_blocks([block])
	else:
		DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
		await DialogueBox.finished

func _anim(step: Dictionary) -> void:
	var sprite := _sprite_of(_node(str(step.get("node", ""))))
	if sprite == null:
		return
	var anim_name := str(step.get("name", ""))
	if anim_name != "" and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)
		sprite.frame = 0

func _flip(step: Dictionary) -> void:
	var sprite := _sprite_of(_node(str(step.get("node", ""))))
	if sprite != null:
		sprite.flip_h = bool(step.get("flip_h", false))

func _walk(step: Dictionary) -> void:
	var actor := _node(str(step.get("node", ""))) as Node2D
	if actor == null:
		return
	var sprite := _sprite_of(actor)
	if sprite != null:
		var anim_name := str(step.get("anim", ""))
		if anim_name != "" and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
			sprite.play(anim_name)
		if step.has("flip_h"):
			sprite.flip_h = bool(step["flip_h"])
	var seconds := maxf(float(step.get("seconds", 1.0)), 0.01)
	var start_x := actor.position.x
	var target_x := float(step.get("to_x", start_x))
	var start_y := actor.position.y
	var target_y := float(step.get("to_y", start_y))
	var camera_target = step.get("camera_x", null)
	var camera_start := camera.position.x
	var footstep := float(step.get("footstep", 0.0))
	var foot_acc := 0.0
	var elapsed := 0.0
	while elapsed < seconds:
		if _skipping or _done:
			return
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var d := get_process_delta_time()
		elapsed += d
		var k := clampf(elapsed / seconds, 0.0, 1.0)
		actor.position = Vector2(lerpf(start_x, target_x, k), lerpf(start_y, target_y, k))
		if camera_target != null:
			camera.position.x = lerpf(camera_start, float(camera_target), k)
		if footstep > 0.0:
			foot_acc += d
			if foot_acc >= footstep:
				foot_acc = 0.0
				_play_sfx("footstep")
	actor.position = Vector2(target_x, target_y)
	if camera_target != null:
		camera.position.x = float(camera_target)
	var stand_name := str(step.get("stand", ""))
	if stand_name == "" and sprite != null and str(step.get("anim", "")).begins_with("walk_"):
		stand_name = "stand_" + str(step["anim"]).substr(5)
	if stand_name != "" and sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(stand_name):
		sprite.play(stand_name)

func _tween_tracks(step: Dictionary) -> void:
	var seconds := maxf(float(step.get("seconds", 0.3)), 0.01)
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	var tracks: Array = step.get("tracks", [])
	var used := 0
	for track in tracks:
		if not track is Dictionary:
			continue
		var target := _node(str(track.get("node", "")))
		if target == null:
			continue
		_tween.tween_property(target, NodePath(str(track.get("property", ""))), _to_value(track.get("to", null)), seconds)
		used += 1
	if used == 0:
		return
	await _tween.finished

func _shake(strength: float, seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		if _skipping or _done:
			return
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		camera.offset = Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
	camera.offset = Vector2.ZERO

func _node(path: String) -> Node:
	if path == "":
		return null
	var found := get_node_or_null(NodePath(path))
	if found == null:
		push_warning("cutscene: missing node " + path)
	return found

func _sprite_of(node: Node) -> AnimatedSprite2D:
	if node == null:
		return null
	if node is AnimatedSprite2D:
		return node
	return node.get_node_or_null("Sprite") as AnimatedSprite2D

func _to_value(value: Variant) -> Variant:
	if value is Array:
		var arr: Array = value
		if arr.size() == 2:
			return Vector2(float(arr[0]), float(arr[1]))
		if arr.size() == 3:
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), 1.0)
		if arr.size() >= 4:
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	return value
