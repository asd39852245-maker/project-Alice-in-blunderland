extends Node2D
## Applies a named spawn from the previous room without changing checker camera bounds.
## The South shortcut keeps working; every other named marker under Spawns/ now works too.

func _ready() -> void:
	var spawn_name := str(GameState.get_value("spawn", ""))
	if spawn_name == "":
		return
	var player := get_node_or_null("Player") as CharacterBody2D
	var marker := get_node_or_null("Spawns/" + spawn_name) as Marker2D
	if player and marker:
		player.global_position = marker.global_position
		var camera := player.get_node_or_null("Camera2D") as Camera2D
		if camera:
			camera.reset_smoothing()
		GameState.set_value("spawn", "")
