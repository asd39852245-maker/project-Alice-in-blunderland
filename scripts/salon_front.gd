extends "res://scripts/room_base.gd"
## หน้าร้านตัดผม (ประตูทิศเหนือ): หาเบาะแส 3 อย่าง แล้วม่านไปหลังร้านจึงเปิด

const CLUES: Array[String] = ["salon_clue_receipt", "salon_clue_hair", "salon_clue_comb"]
const DONE_FLAG := "salon_clues_done"

func _ready() -> void:
	super._ready()
	GameState.flag_changed.connect(_on_flag_changed)
	if not GameState.has_flag("salon_front_entered"):
		await _say("salon_enter_first")
		if not is_inside_tree():
			return
		GameState.set_flag("salon_front_entered")
	await _check_clues()

func _on_flag_changed(flag: String, _value: bool) -> void:
	if flag in CLUES:
		_check_clues()

func _check_clues() -> void:
	if GameState.has_flag(DONE_FLAG):
		return
	for clue in CLUES:
		if not GameState.has_flag(clue):
			return
	GameState.set_flag(DONE_FLAG)
	await _say("salon_clues_done")

func _say(id: String) -> void:
	var entry := DialogueBox.get_entry(id)
	if (entry.get("lines", []) as Array).is_empty():  # ไม่มีบท: กล่องจะไม่เปิดและไม่ส่งสัญญาณจบ
		return
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished
