extends Area2D
## กระต่ายที่รอในห้องหมากรุก หลังจากเคยไปที่ซอยแล้ว พากลับไปได้ทุกเมื่อ

const ALLEY_SCENE := "res://scenes/rooms/alley.tscn"

func get_prompt() -> String:
	return "คุยกับกระต่าย"

func interact(_player: Node) -> void:
	await DialogueBox.play_blocks(DialogueBox.get_entry("hub_boy_alley").get("blocks", []), Callable())
	if not is_inside_tree():
		return
	if await DialogueBox.ask("", "ไปที่ซอยเลยไหม", ["ไปเลย", "ยังก่อน"]) == 0 and is_inside_tree():
		get_tree().change_scene_to_file(ALLEY_SCENE)
