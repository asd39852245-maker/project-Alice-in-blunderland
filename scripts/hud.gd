extends CanvasLayer
## HUD ระหว่างเล่น (Autoload ชื่อ Hud)
## - มุมซ้ายบน: ไอคอนไอเท็มที่ GameState มี ข้อมูลไอเท็มอยู่ที่ res://data/items.json
## - มุมขวาบน: ปุ่ม "บันทึก" เปิดหน้าต่างบันทึก/โหลด 4 ช่อง (มีปุ่มกลับหน้าหลักในหน้าต่างนั้น)
## - กด Esc ระหว่างเล่น: เปิดเมนูหยุดเกม (เล่นต่อ / บันทึก・โหลด / กลับหน้าหลัก)
## - ซ่อนทั้งหมดในฉากที่อยู่ในกลุ่ม "no_hud" (เช่น เมนูเริ่มเกม)
## - กดไม่ได้ระหว่างต่อสู้หรือกำลังอ่านข้อความ

const ITEMS_PATH := "res://data/items.json"
const ICON_SCALE := 2

var _items_db: Dictionary = {}

@onready var row: HBoxContainer = $Margin/Row
@onready var save_area: Control = $SaveArea
@onready var save_button: Button = $SaveArea/SaveButton
@onready var pause_menu: Control = $PauseLayer/PauseMenu

func _ready() -> void:
	if FileAccess.file_exists(ITEMS_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH))
		if parsed is Dictionary:
			_items_db = parsed
	GameState.item_added.connect(func(_id): _refresh())
	GameState.item_removed.connect(func(_id): _refresh())
	GameState.state_loaded.connect(_refresh)
	save_button.focus_mode = Control.FOCUS_NONE
	save_button.pressed.connect(_open_save_panel)
	_refresh()

func _in_gameplay() -> bool:
	var scene := get_tree().current_scene
	return scene != null and not scene.is_in_group("no_hud")

func _can_open_menus() -> bool:
	return _in_gameplay() and SaveManager.can_save() and not get_tree().paused \
		and not DialogueBox.active and not SavePanel.visible and not pause_menu.visible

func _process(_delta: float) -> void:
	var playing := _in_gameplay()
	$Margin.visible = playing
	save_area.visible = playing
	if playing:
		save_button.disabled = not _can_open_menus()

func _open_save_panel() -> void:
	if not _can_open_menus():
		return
	var thumb: Image = await SaveManager.capture_thumbnail()
	SavePanel.open("save", thumb, true, true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _can_open_menus():
		get_viewport().set_input_as_handled()
		pause_menu.open()

func _refresh() -> void:
	for child in row.get_children():
		child.queue_free()
	for item_id in GameState.items:
		var info: Dictionary = _items_db.get(item_id, {})
		var icon_path: String = info.get("icon", "")
		if icon_path == "" or not ResourceLoader.exists(icon_path):
			continue
		var tex := TextureRect.new()
		tex.texture = load(icon_path)
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.custom_minimum_size = tex.texture.get_size() * ICON_SCALE
		tex.tooltip_text = str(info.get("name", item_id))
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		row.add_child(tex)
