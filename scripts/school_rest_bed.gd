extends "res://scripts/interactable.gd"
## เตียงพักในห้องพยาบาล: นอนพักได้ทุกครั้ง หลังบทพูดจบจะฟื้นสติ/แรงใจ (hp/mp) เต็ม
## ค่าสูงสุดอ่านจาก data/battle.json ("player")
## ถ้ายาดม (item_potion) เหลือน้อยกว่า Potion Floor จะเติมให้ถึงจำนวนนี้ (กันไม่ให้สู้บอสต่อไม่ได้)

@export var potion_floor := 4

func interact(player: Node) -> void:
	await super.interact(player)
	var max_hp := 80
	var max_mp := 12
	var text := FileAccess.get_file_as_string("res://data/battle.json")
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary and parsed.has("player"):
		max_hp = int(parsed["player"].get("max_hp", max_hp))
		max_mp = int(parsed["player"].get("max_mp", max_mp))
	GameState.set_value("hp", max_hp)
	GameState.set_value("mp", max_mp)
	AudioManager.play_sfx("music_box_chime")
	var potions := int(GameState.get_value("item_potion", 0))
	if potions < potion_floor:
		GameState.set_value("item_potion", potion_floor)
		AudioManager.play_sfx("item_get")
		var refill := DialogueBox.get_entry("school_infirmary_bed_refill")
		if not refill.is_empty():
			DialogueBox.start(str(refill.get("speaker", "")), refill.get("lines", []), str(refill.get("portrait", "")))
			await DialogueBox.finished
