extends Node2D
## Applies a named spawn from the previous room without changing checker camera bounds.
## The South shortcut keeps working; every other named marker under Spawns/ now works too.
## Once the North, South and East arcs are all finished (in any order), the police scene
## plays from here one time, and Alice wakes up at the same spot.
## Once all four arcs are finished the hub sends Alice to The House (chapter 4) one time.
## After that the boy waits here and can take her back.

const ENDING_SCENE := "res://scenes/cutscenes/school_ending.tscn"
const ENDING_SEEN_FLAG := "school_ending_seen"
const ENDING_ARC_FLAGS: Array[String] = ["north_arc_cleared", "south_arc_cleared", "east_arc_cleared"]
const ENDING_LINES := "hub_three_doors_done"
const ALLEY_SCENE := "res://scenes/rooms/house_maze.tscn"  # บทที่ 4 The House แทนตรอกเดิม
const ALLEY_SEEN_FLAG := "alley_opened"
const ALLEY_LINES := "hub_four_doors_done"
const ALLEY_GUIDE := "res://scenes/characters/alley_guide.tscn"
const ALLEY_GUIDE_SPOT := Vector2(812, 742)

func _ready() -> void:
	_reopen_old_north()
	var spawn_name := str(GameState.get_value("spawn", ""))
	var player := get_node_or_null("Player") as CharacterBody2D
	if spawn_name != "":
		var marker := get_node_or_null("Spawns/" + spawn_name) as Marker2D
		if player and marker:
			player.global_position = marker.global_position
			var camera := player.get_node_or_null("Camera2D") as Camera2D
			if camera:
				camera.reset_smoothing()
			GameState.set_value("spawn", "")
	if _ending_is_due():
		_play_ending(player, spawn_name)
	elif _alley_is_open():
		if GameState.has_flag(ALLEY_SEEN_FLAG):
			_add_alley_guide()
		else:
			_play_alley(player)

func _ending_is_due() -> bool:
	if GameState.has_flag(ENDING_SEEN_FLAG) or not ResourceLoader.exists(ENDING_SCENE):
		return false
	return ENDING_ARC_FLAGS.all(func(flag: String) -> bool: return GameState.has_flag(flag))

## Alice stands still, says she cannot keep her eyes open, the room goes dark, then the scene starts.
func _play_ending(player: CharacterBody2D, spawn_name: String) -> void:
	# "no_hud" turns off the HUD, menus, saving and autosave until the room changes.
	add_to_group("no_hud")
	if player:
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	await get_tree().create_timer(0.9).timeout
	var entry := DialogueBox.get_entry(ENDING_LINES)
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished
	var layer := CanvasLayer.new()
	layer.layer = 50
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dark)
	add_child(layer)
	AudioManager.stop_music(1.4)
	var tween := create_tween()
	tween.tween_property(dark, "color:a", 1.0, 1.4)
	await tween.finished
	GameState.set_value("spawn", spawn_name)
	get_tree().change_scene_to_file(ENDING_SCENE)

## Old saves finished North when it was still the tea duel. The door leads to the theatre now, so that chapter
## counts as not played yet. The key it gave stays given (north_key_given).
func _reopen_old_north() -> void:
	if GameState.has_flag("north_arc_cleared") and str(GameState.get_value("tea_duel_ending", "")) != "" \
			and str(GameState.get_value("choice_salon", "")) == "" and str(GameState.get_value("choice_theatre", "")) == "":
		GameState.set_flag("north_arc_cleared", false)
		GameState.set_flag("north_key_given")

func _alley_is_open() -> bool:
	return ResourceLoader.exists(ALLEY_SCENE) and GameState.has_flag("west_arc_cleared") \
			and ENDING_ARC_FLAGS.all(func(flag: String) -> bool: return GameState.has_flag(flag))

func _add_alley_guide() -> void:
	var guide := (load(ALLEY_GUIDE) as PackedScene).instantiate() as Node2D
	guide.position = ALLEY_GUIDE_SPOT
	add_child(guide)

## All four doors are done: the board goes dark and the rain takes over.
func _play_alley(player: CharacterBody2D) -> void:
	add_to_group("no_hud")
	if player:
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	await DialogueBox.play_blocks(DialogueBox.get_entry(ALLEY_LINES).get("blocks", []), Callable())
	if not is_inside_tree():
		return
	var layer := CanvasLayer.new()
	layer.layer = 50
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dark)
	add_child(layer)
	AudioManager.stop_music(1.4)
	var tween := create_tween()
	tween.tween_property(dark, "color:a", 1.0, 1.4)
	await tween.finished
	if not is_inside_tree():
		return
	GameState.set_flag(ALLEY_SEEN_FLAG)
	get_tree().change_scene_to_file(ALLEY_SCENE)
