extends "res://scripts/interactable.gd"
## เก้าอี้ตัดผมหลังร้าน: ก่อนสู้ถามว่าจะนั่งมั้ย / ชนะแล้วแต่ยังไม่เลือก ให้เลือกต่อ / เลือกแล้วบทพูดเปลี่ยนตามทางเลือก
## ใช้คู่กับ salon_back.gd (รากของฉาก)

func interact(player: Node) -> void:
	var room := owner
	if room.boss_done() and not room.choice_made():
		await room.begin_choice()
		return
	if room.boss_done():
		var kept := str(GameState.get_value("choice_salon", "")) == "keep"
		await _play(DialogueBox.get_entry("salon_chair_keep" if kept else "salon_chair_forget"))
		return
	await super.interact(player)
	var ask := DialogueBox.get_entry("salon_chair_ask")
	var pick: int = await DialogueBox.ask(str(ask.get("speaker", "")), str(ask.get("question", "")), ask.get("options", []))
	if pick == 0 and is_inside_tree():
		await room.begin_boss()

func _play(entry: Dictionary) -> void:
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished
