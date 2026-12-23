extends "res://scripts/room_base.gd"
## หลังร้านตัดผม: ห้องของช่างตัดผม (บอสประตูทิศเหนือ)
## ลำดับ: เก้าอี้ถามว่าจะนั่งมั้ย (salon_chair.gd) -> begin_boss() -> สู้ -> begin_choice() เลือกเก็บหรือทิ้งช่อผม
## ผลของทางเลือก: value "choice_salon" = "keep" หรือ "forget"  เลือกเก็บจะได้ flag "truth_north" (ใช้ตัดสินฉากจบ)
## แพ้แล้วห้องโหลดใหม่ ต้องกลับไปนั่งเก้าอี้อีกครั้ง

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const BARBER_FRAMES := "res://enemy/salon_barber/barber_frames.tres"
## ยืนหลังเก้าอี้ ตำแหน่ง = จุดที่เท้าแตะพื้น (ภาพกว้าง 164 สูง 172 เท้าอยู่แถวล่างสุด กลางตัวที่ช่อง 82)
const BARBER_POS := Vector2(822, 706)
const BARBER_SCALE := 1.25
const BARBER_FOOT := Vector2(82, 171)

var _busy := false
var _barber: AnimatedSprite2D

func _ready() -> void:
	super._ready()
	if GameState.has_flag("salon_back_entered"):
		return
	await _say("salon_back_enter")
	if is_inside_tree():
		GameState.set_flag("salon_back_entered")

func boss_done() -> bool:
	return GameState.has_flag("salon_boss_done")

func choice_made() -> bool:
	return str(GameState.get_value("choice_salon", "")) != ""

func begin_boss() -> void:
	if _busy or boss_done():
		return
	_busy = true
	_show_barber()
	var first := not GameState.has_flag("seen_salon_boss_intro")
	await _blocks("salon_boss_intro" if first else "salon_boss_again")
	if not is_inside_tree():
		return
	GameState.set_flag("seen_salon_boss_intro")
	var battle := (load(BATTLE_SCENE) as PackedScene).instantiate()
	add_child(battle)
	battle.start("salon_barber")
	var won: bool = await battle.finished
	if not won:
		return
	_lock(true)
	await _blocks("salon_boss_after")
	_busy = false
	await begin_choice()

## เรียกซ้ำได้ ถ้าเซฟไว้หลังชนะแต่ยังไม่ได้เลือก
func begin_choice() -> void:
	if _busy or choice_made() or not is_inside_tree():
		return
	_busy = true
	_lock(true)
	await _blocks("salon_choice_before")
	var entry := DialogueBox.get_entry("salon_choice")
	var pick := -1
	while pick < 0 and is_inside_tree():
		pick = await DialogueBox.ask(str(entry.get("speaker", "")), str(entry.get("question", "")), entry.get("options", []))
	if not is_inside_tree():
		return
	# จำผลก่อนเล่นบทต่อ จะได้ไม่หายถ้าปิดเกมกลางบท
	GameState.set_value("choice_salon", "keep" if pick == 0 else "forget")
	GameState.set_flag("truth_north", pick == 0)
	await _blocks("salon_choice_keep" if pick == 0 else "salon_choice_forget")
	if not is_inside_tree():
		return
	if not GameState.has_flag("north_arc_cleared") and not GameState.has_flag("north_key_given"):
		await _blocks("salon_key")
	complete_north_arc()
	_lock(false)
	_busy = false

## กติกาเดียวกับทิศอื่น: จำว่าประตูเหนือเปิดแล้ว คืนช่องกุญแจ ให้กุญแจใหม่ครั้งเดียว
static func complete_north_arc() -> void:
	if GameState.has_flag("north_arc_cleared"):
		return
	var saved: Variant = GameState.get_value("opened_doors", [])
	var opened: Array = (saved as Array).duplicate() if saved is Array else []
	var chosen := str(GameState.get_value("chosen_door", ""))
	for door: String in [chosen, "north"]:
		if door != "" and door not in opened:
			opened.append(door)
	GameState.set_value("opened_doors", opened)
	GameState.set_value("chosen_door", "")
	GameState.set_flag("north_arc_cleared")
	if not GameState.has_flag("north_key_given"):
		GameState.add_item("key")

func _show_barber() -> void:
	AudioManager.play_sfx("horror_reveal")
	_barber = AnimatedSprite2D.new()
	_barber.name = "Barber"
	_barber.sprite_frames = load(BARBER_FRAMES)
	_barber.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_barber.centered = false
	_barber.offset = -BARBER_FOOT
	_barber.position = BARBER_POS
	_barber.scale = Vector2.ONE * BARBER_SCALE
	_barber.modulate = Color(0.82, 0.78, 0.84, 0.0)
	$WorldSort.add_child(_barber)
	_barber.play("idle")
	var tw := create_tween()
	tw.tween_property(_barber, "modulate:a", 1.0, 1.1)

func _on_effect(effect: String, _data: Dictionary) -> void:
	if effect == "key":
		AudioManager.play_sfx("item_get")
		return
	if effect != "vanish" or not is_instance_valid(_barber):
		return
	AudioManager.play_sfx("vanish")
	_barber.play("idle_low")
	var tw := create_tween()
	tw.tween_property(_barber, "modulate:a", 0.0, 1.2)
	await tw.finished
	_barber.queue_free()

## หยุดอลิซและปิดเมนูกับเซฟ ตั้งแต่ชนะจนเลือกเสร็จ (ช่วงช่างจางหาย กล่องคำพูดปิดอยู่)
func _lock(on: bool) -> void:
	if on:
		add_to_group("no_hud")
	else:
		remove_from_group("no_hud")
	var player := $WorldSort/Player as CharacterBody2D
	player.velocity = Vector2.ZERO
	player.set_physics_process(not on)
	player.set_process_unhandled_input(not on)
	if on:
		player.call("_update_animation", Vector2.ZERO)
		(player.get_node("PromptLabel") as CanvasItem).hide()

func _blocks(entry_id: String) -> void:
	if is_inside_tree():
		await DialogueBox.play_blocks(DialogueBox.get_entry(entry_id).get("blocks", []), _on_effect)

func _say(entry_id: String) -> void:
	var entry := DialogueBox.get_entry(entry_id)
	if (entry.get("lines", []) as Array).is_empty():  # ไม่มีบท: กล่องจะไม่เปิดและไม่ส่งสัญญาณจบ
		return
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished
