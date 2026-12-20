extends "res://scripts/room_base.gd"
## School entrance: cold hall, rules board, class photo, one-time intro.

const BACKGROUND_PATH := "res://assets/maps/school_entrance_iso.png"

func _ready() -> void:
	var background := $Background as Sprite2D
	if background.texture == null and ResourceLoader.exists(BACKGROUND_PATH):
		background.texture = load(BACKGROUND_PATH) as Texture2D
	super._ready()
	_hide_placeholders_with_art()
	if not GameState.has_flag("school_entered"):
		var entry := DialogueBox.get_entry("school_enter_first")
		if not entry.is_empty():
			DialogueBox.start(
				str(entry.get("speaker", "")),
				entry.get("lines", []),
				str(entry.get("portrait", ""))
			)
			await DialogueBox.finished
			if not is_inside_tree():
				return
			GameState.set_flag("school_entered")

func _hide_placeholders_with_art() -> void:
	var pairs := {
		"WorldSort/Board_Rules/Art": "WorldSort/Board_Rules/Placeholder",
		"WorldSort/Class_Photo/Art": "WorldSort/Class_Photo/Placeholder",
	}
	for art_path in pairs:
		var art := get_node_or_null(art_path) as Sprite2D
		if art == null or art.texture == null:
			continue
		var placeholder := get_node_or_null(pairs[art_path])
		if placeholder is CanvasItem:
			placeholder.hide()
