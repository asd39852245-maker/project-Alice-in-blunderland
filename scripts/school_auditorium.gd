extends "res://scripts/room_base.gd"
## ห้องปกครอง (ห้องบอสบทที่ 2, เดิมคือหอประชุม ชื่อไฟล์และ flag คงไว้เพื่อให้เซฟเก่าใช้ได้)
## - บอสยืนหน้าโต๊ะครูปกครอง การต่อสู้เริ่มจาก BossTrigger (battle_trigger.gd) เมื่อเดินเข้าใกล้
## - ชนะแล้ว (school_boss_done) ได้ชิ้นส่วนที่ 4 (rabbit_piece_4) และบอสหายไปถาวร
## - โต๊ะครูปกครอง (school_pedestal.gd) ใช้ประกอบตุ๊กตาและจบบท

func _ready() -> void:
	super._ready()
	if GameState.has_flag("school_boss_done"):
		_grant_piece_4()
		var boss := get_node_or_null("WorldSort/Boss")
		if boss:
			boss.queue_free()
	GameState.flag_changed.connect(_on_flag_changed)
	var trigger := get_node_or_null("BossTrigger") as Area2D
	if trigger:
		trigger.body_entered.connect(_on_boss_zone_entered)
	_play_arrival_lines()

const BOSS_CAMERA_LIFT := -90.0
var _camera_tween: Tween

## ตอนเดินเข้าโซนบอส เลื่อนกล้องขึ้นให้เห็นบอสทั้งตัวระหว่างบทพูด แล้วเลื่อนกลับหลังชนะ
func _on_boss_zone_entered(body: Node) -> void:
	if body.name != "Player" or GameState.has_flag("school_boss_done"):
		return
	_tween_camera(BOSS_CAMERA_LIFT)

func _tween_camera(lift: float) -> void:
	var cam := get_node_or_null("WorldSort/Player/Camera2D") as Camera2D
	if cam == null:
		return
	if _camera_tween and _camera_tween.is_valid():
		_camera_tween.kill()
	_camera_tween = create_tween()
	_camera_tween.tween_property(cam, "offset:y", lift, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _return_camera_after_dialogue() -> void:
	var boss := get_node_or_null("WorldSort/Boss")
	var quiet := 0
	# Wait out the battle banner, the vanish effect and the after-dialogue (as long as they last).
	while true:
		if not is_inside_tree():
			return
		var boss_left := boss == null or not is_instance_valid(boss) or boss.is_queued_for_deletion()
		if boss_left and not DialogueBox.active and not get_tree().paused:
			quiet += 1
			if quiet >= 20:
				break
		else:
			quiet = 0
		await get_tree().process_frame
	if is_inside_tree():
		_tween_camera(0.0)

## บทพูดตอนเข้าห้อง: ครั้งแรกเล่น school_auditorium_enter
## ถ้าบอสยังไม่ตายและยังไม่มีอาวุธ จะบอกใบ้ให้หาอาวุธก่อน (ครั้งแรก และทุกครั้งหลังเคยเจอบอสแล้ว)
func _play_arrival_lines() -> void:
	var first_visit := not GameState.has_flag("school_auditorium_entered")
	if first_visit:
		GameState.set_flag("school_auditorium_entered")
		await _say("school_auditorium_enter")
	if GameState.has_flag("school_boss_done"):
		return
	if not _has_weapon():
		if first_visit or GameState.has_flag("seen_school_boss_intro"):
			await _say("school_boss_need_weapon")
		return
	# Has a weapon but lost with few inhalers (ยาดม, item_potion) left: point to the infirmary bed (it tops them up).
	if GameState.has_flag("seen_school_boss_intro") and int(GameState.get_value("item_potion", 0)) < POTION_HINT_BELOW:
		await _say("school_boss_need_potions")

const POTION_HINT_BELOW := 4

## The knife (from the crying girl, coming later) is the school weapon now.
## The mop pickup was removed, but old saves that already carry it still count.
func _has_weapon() -> bool:
	return GameState.has_item("knife") or GameState.has_item("mop")

func _say(entry_id: String) -> void:
	var entry := DialogueBox.get_entry(entry_id)
	if entry.is_empty() or not is_inside_tree():
		return
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished

func _on_flag_changed(flag: String, value: bool) -> void:
	if flag == "school_boss_done" and value:
		_grant_piece_4()
		_return_camera_after_dialogue()

func _grant_piece_4() -> void:
	if not GameState.has_flag("rabbit_piece_4"):
		GameState.set_flag("rabbit_piece_4")
