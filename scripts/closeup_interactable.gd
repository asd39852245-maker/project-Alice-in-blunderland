extends "res://scripts/interactable.gd"
## Interactable ที่โชว์ภาพขยาย (เช่น รูปถ่าย) ระหว่างที่บทพูดของมันกำลังเล่น
## ใช้แทน interactable.gd ได้เลย ใส่ Dialogue Id เหมือนเดิม แล้วใส่ Closeup Image
## ภาพจะจางขึ้นเหนือฉาก/HUD แต่อยู่ใต้กล่องข้อความ และจางหายเมื่อบทพูดจบ
## วางภาพชิดขวาเพื่อเว้นที่ให้รูปตัวละครทางซ้าย และเว้นขอบล่างให้กล่องข้อความ

@export_file("*.png") var closeup_image := ""
@export var fade_time := 0.35
## พื้นที่ของภาพ เป็นสัดส่วนของจอ (ซ้าย, บน, ขวา, ล่าง)
@export var area := Rect2(0.32, 0.02, 0.66, 0.68)

const LAYER := 96  # เหนือ HUD (90/94) ใต้ DialogueBox (100)

var _layer: CanvasLayer
var _root: Control

func interact(player: Node) -> void:
	if _entry().is_empty():
		await super.interact(player)
		return
	_show_closeup()
	await super.interact(player)
	_hide_closeup()

func is_closeup_visible() -> bool:
	return _layer != null and is_instance_valid(_layer)

func _show_closeup() -> void:
	if closeup_image == "" or not ResourceLoader.exists(closeup_image):
		if closeup_image != "":
			push_warning("closeup: ไม่พบภาพ " + closeup_image)
		return
	if is_closeup_visible():
		_layer.queue_free()
	_layer = CanvasLayer.new()
	_layer.name = "CloseupLayer"
	_layer.layer = LAYER
	add_child(_layer)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.modulate.a = 0.0
	_layer.add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.02, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var pic := TextureRect.new()
	pic.name = "Picture"
	pic.texture = load(closeup_image) as Texture2D
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.anchor_left = area.position.x
	pic.anchor_top = area.position.y
	pic.anchor_right = area.position.x + area.size.x
	pic.anchor_bottom = area.position.y + area.size.y
	pic.offset_left = 0; pic.offset_top = 0; pic.offset_right = 0; pic.offset_bottom = 0
	_root.add_child(pic)
	var tw := _root.create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, fade_time)

func _hide_closeup() -> void:
	if not is_closeup_visible():
		return
	var layer := _layer
	_layer = null
	if not is_inside_tree() or _root == null or not is_instance_valid(_root):
		layer.queue_free()
		return
	var tw := _root.create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, fade_time)
	tw.tween_callback(layer.queue_free)
	_root = null
