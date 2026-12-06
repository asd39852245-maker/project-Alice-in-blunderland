extends Area2D
## Small adapter for Memory Parlor actions that need custom state changes.

@export var action_id := ""

func get_prompt() -> String:
	var entry := DialogueBox.get_entry("parlor_supply_drawer" if action_id == "supply" else "parlor_altar_tempt")
	if action_id == "mirror":
		return "กลับห้องหมากรุก"
	return str(entry.get("prompt", "ตรวจดู"))

func interact(player: Node) -> void:
	var room := get_tree().current_scene
	if room and room.has_method("handle_action"):
		await room.handle_action(action_id, player)
