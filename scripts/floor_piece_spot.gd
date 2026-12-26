extends Area2D
## กด E ดูหมากในห้องหมากรุก บทอยู่ใน dialogues.json: lines = ก่อนจบบท, lines_after = หลังจบบท
## Flag ใช้อ่านอย่างเดียว (interactable.gd จะตั้ง flag ให้เอง จึงใช้กับ flag ของบทไม่ได้)

@export var dialogue_id := ""
@export var flag := ""

func get_prompt() -> String:
	return str(DialogueBox.get_entry(dialogue_id).get("prompt", "ดู"))

func _lines(entry: Dictionary) -> Array:
	if flag != "" and GameState.has_flag(flag) and entry.has("lines_after"):
		return entry["lines_after"]
	return entry.get("lines", [])

func interact(_player: Node) -> void:
	var entry := DialogueBox.get_entry(dialogue_id)
	DialogueBox.start(str(entry.get("speaker", "")), _lines(entry), str(entry.get("portrait", "")))
	await DialogueBox.finished
