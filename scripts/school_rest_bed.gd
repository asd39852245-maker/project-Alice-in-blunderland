extends "res://scripts/interactable.gd"
## เตียงพักในห้องพยาบาล: นอนพักได้ทุกครั้ง หลับตาจนจอมืด ฟื้นสติ/แรงใจ (hp/mp) เต็ม แล้วลืมตา
## ค่าสูงสุดอ่านจาก data/battle.json ("player")
## ถ้ายาดม (item_potion) เหลือน้อยกว่า Potion Floor จะเติมให้ถึงจำนวนนี้ (กันไม่ให้สู้บอสต่อไม่ได้)

@export var potion_floor := 4

## เปลือกตาบนล่างค่อย ๆ ปิดเข้าหากัน shut: 0 = ลืมตา 1 = มืดสนิท
const LIDS := """
shader_type canvas_item;
uniform float shut = 0.0;
void fragment() {
	float side = UV.x * 2.0 - 1.0;
	float gap = (1.0 - shut) * 0.9 * (1.0 - 0.25 * side * side);
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(gap - 0.12, gap, abs(UV.y - 0.5)));
}
"""

var _sleeping := false

func interact(player: Node) -> void:
	if _sleeping:
		return
	await super.interact(player)
	if not is_inside_tree():
		return
	await _sleep(player)
	if not is_inside_tree():
		return
	await _say("school_infirmary_bed_wake")
	_refill()

## หลับตา (จอมืด) พักครู่หนึ่ง แล้วลืมตา ระหว่างนี้เดิน เปิดเมนู และเซฟไม่ได้
func _sleep(player: Node) -> void:
	_sleeping = true
	var room := get_tree().current_scene
	room.add_to_group("no_hud")
	add_to_group(SaveManager.NO_AUTOSAVE_GROUP)
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.get_node("PromptLabel").hide()
	var layer := CanvasLayer.new()
	layer.name = "Eyelids"
	layer.layer = 90
	var lids := ColorRect.new()
	lids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = LIDS
	look.set_shader_parameter("shut", 0.0)
	lids.material = look
	layer.add_child(lids)
	add_child(layer)
	var closing := create_tween().set_trans(Tween.TRANS_SINE)
	closing.tween_property(look, "shader_parameter/shut", 0.72, 0.7)
	closing.tween_property(look, "shader_parameter/shut", 0.5, 0.4)
	closing.tween_property(look, "shader_parameter/shut", 1.0, 0.9)
	await closing.finished
	AudioManager.play_sfx("music_box_chime", -4.0)
	_restore()
	await get_tree().create_timer(1.6, false).timeout
	if not is_inside_tree():
		return
	var opening := create_tween().set_trans(Tween.TRANS_SINE)
	opening.tween_property(look, "shader_parameter/shut", 0.6, 0.6)
	opening.tween_property(look, "shader_parameter/shut", 0.85, 0.25)
	opening.tween_property(look, "shader_parameter/shut", 0.0, 0.9)
	await opening.finished
	layer.queue_free()
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	remove_from_group(SaveManager.NO_AUTOSAVE_GROUP)
	room.remove_from_group("no_hud")
	_sleeping = false

func _say(id: String) -> void:
	var entry := DialogueBox.get_entry(id)
	if entry.is_empty():
		return
	DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
	await DialogueBox.finished

func _restore() -> void:
	var max_hp := 80
	var max_mp := 12
	var text := FileAccess.get_file_as_string("res://data/battle.json")
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary and parsed.has("player"):
		max_hp = int(parsed["player"].get("max_hp", max_hp))
		max_mp = int(parsed["player"].get("max_mp", max_mp))
	GameState.set_value("hp", max_hp)
	GameState.set_value("mp", max_mp)

func _refill() -> void:
	var potions := int(GameState.get_value("item_potion", 0))
	if potions < potion_floor:
		GameState.set_value("item_potion", potion_floor)
		AudioManager.play_sfx("item_get")
		await _say("school_infirmary_bed_refill")
