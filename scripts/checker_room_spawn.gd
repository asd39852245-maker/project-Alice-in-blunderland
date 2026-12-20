extends Node2D
## Applies a named spawn from the previous room without changing checker camera bounds.
## The South shortcut keeps working; every other named marker under Spawns/ now works too.
## Once the North, South and East arcs are all finished (in any order), the police scene
## plays from here one time, and Alice wakes up at the same spot.

const ENDING_SCENE := "res://scenes/cutscenes/school_ending.tscn"
const ENDING_SEEN_FLAG := "school_ending_seen"
const ENDING_ARC_FLAGS: Array[String] = ["north_arc_cleared", "south_arc_cleared", "east_arc_cleared"]
const ENDING_LINES := "hub_three_doors_done"

func _ready() -> void:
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
