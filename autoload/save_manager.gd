extends Node
## ระบบเซฟ (Autoload ชื่อ SaveManager) มี 4 ช่อง (slot 1-4)
## - SaveManager.save_game(slot, ภาพย่อ)  บันทึกห้อง ตำแหน่ง ไอเท็ม สถานะเนื้อเรื่อง และภาพย่อหน้าจอ
## - SaveManager.load_game(slot)          โหลดกลับไปที่ห้องและตำแหน่งที่บันทึกไว้
## - SaveManager.get_slot_info(slot)      ข้อมูลของช่อง (ว่าง = {})
## - SaveManager.has_any_save()           มีเซฟอย่างน้อย 1 ช่องหรือไม่
## - SaveManager.new_game(path)           ล้างสถานะแล้วเริ่มที่ฉากนั้น
## - SaveManager.go_to_main_menu()        กลับเมนูหลัก
## ไฟล์อยู่ที่ user://save_1.json ... save_4.json และภาพย่อ save_1.png ...
## (บน Windows: %APPDATA%/Godot/app_userdata/<ชื่อโปรเจกต์>)
## ชื่อห้องที่แสดงในช่องเซฟ แก้ได้ที่ ROOM_NAMES ด้านล่าง
##
## ตั้งค่าเสียง: สร้างช่องเสียง Music และ SFX ให้อัตโนมัติ และจำความดังไว้ที่ user://settings.json

signal saved(slot: int)

const SLOT_COUNT := 4
const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const LEGACY_SAVE := "user://save.json"
const SETTINGS_PATH := "user://settings.json"
const BUSES := ["Master", "Music", "SFX", "Voice"]
const THUMB_SIZE := Vector2i(480, 270)
const ROOM_NAMES := {
	"res://scenes/part2/checker_room.tscn": "ห้องหมากรุก",
	"res://scenes/rooms/vacant_room.tscn": "ห้องว่าง",
	"res://scenes/rooms/kitchen_room.tscn": "ห้องครัว",
	"res://scenes/rooms/memory_parlor.tscn": "ห้องรับแขกแห่งความทรงจำ",
	"res://scenes/rooms/school_entrance.tscn": "โถงทางเข้าโรงเรียน",
	"res://scenes/rooms/school_corridor.tscn": "ทางเดินอาคารเรียน",
	"res://scenes/rooms/school_classroom.tscn": "ห้องเรียนร้าง",
}

var _pending_position = null

func _ready() -> void:
	_migrate_legacy_save()
	_ensure_buses()
	_load_settings()
	# ให้กล่องข้อความใช้ถามยืนยันได้ แม้เกมหยุดชั่วคราวอยู่ (ตอนเปิดหน้าต่างเซฟ)
	DialogueBox.process_mode = Node.PROCESS_MODE_ALWAYS

func _json_path(slot: int) -> String:
	return "user://save_%d.json" % slot

func _thumb_path(slot: int) -> String:
	return "user://save_%d.png" % slot

func _migrate_legacy_save() -> void:
	# เซฟเก่าแบบช่องเดียว ย้ายเข้าช่องที่ 1
	if FileAccess.file_exists(LEGACY_SAVE) and not FileAccess.file_exists(_json_path(1)):
		DirAccess.rename_absolute(LEGACY_SAVE, _json_path(1))

func room_name(scene_path: String) -> String:
	return ROOM_NAMES.get(scene_path, scene_path.get_file().get_basename())

# ---------------------------------------------------------------- สถานะ

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(_json_path(slot))

func has_any_save() -> bool:
	for s in range(1, SLOT_COUNT + 1):
		if has_save(s):
			return true
	return false

func latest_save_time() -> String:
	var best := ""
	for s in range(1, SLOT_COUNT + 1):
		var t := str(get_slot_info(s).get("time", ""))
		if t > best:
			best = t
	return best

func can_save() -> bool:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path == "" or scene.is_in_group("no_hud"):
		return false
	return _get_room_player(scene) != null

func get_slot_info(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(_json_path(slot)))
	return parsed if parsed is Dictionary else {}

func get_slot_thumbnail(slot: int) -> Texture2D:
	if not FileAccess.file_exists(_thumb_path(slot)):
		return null
	var img := Image.load_from_file(_thumb_path(slot))
	return ImageTexture.create_from_image(img) if img else null

## ถ่ายภาพหน้าจอปัจจุบันไว้ใช้เป็นภาพย่อ (เรียกก่อนเปิดหน้าต่างเมนู)
## ซ่อน HUD (ปุ่มบันทึก ช่องไอเท็ม) หนึ่งเฟรมระหว่างถ่าย ภาพจึงเห็นแต่ฉากเกม
## ใช้แบบ: var img = await SaveManager.capture_thumbnail()
func capture_thumbnail() -> Image:
	var hud := get_node_or_null("/root/Hud") as CanvasLayer
	var scene := get_tree().current_scene
	var bell: CanvasLayer = null
	if scene != null:
		bell = scene.find_child("SchoolBell", true, false) as CanvasLayer
	var hud_was_visible := hud.visible if hud else false
	var bell_was_visible := bell.visible if bell else false
	if hud:
		hud.visible = false
	if bell:
		# The bell's warning/inspection border is a UI layer, not scene art.
		bell.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if hud:
		hud.visible = hud_was_visible
	if bell:
		bell.visible = bell_was_visible
	if img:
		img.resize(THUMB_SIZE.x, THUMB_SIZE.y, Image.INTERPOLATE_BILINEAR)
	return img

# ---------------------------------------------------------------- เซฟ / โหลด

func save_game(slot: int, thumbnail: Image = null) -> bool:
	if not can_save():
		return false
	var scene := get_tree().current_scene
	var player := _get_room_player(scene)
	if player == null:
		push_error("บันทึกไม่สำเร็จ: ไม่พบตัวละครผู้เล่นในฉาก")
		return false
	var data := {
		"version": 2,
		"scene": scene.scene_file_path,
		"room": room_name(scene.scene_file_path),
		"position": [player.global_position.x, player.global_position.y],
		"state": GameState.to_dict(),
		"time": Time.get_datetime_string_from_system(false, true),
	}
	var f := FileAccess.open(_json_path(slot), FileAccess.WRITE)
	if f == null:
		push_error("บันทึกไม่สำเร็จ: " + str(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if thumbnail:
		thumbnail.save_png(_thumb_path(slot))
	saved.emit(slot)
	return true

func load_game(slot: int) -> bool:
	var data := get_slot_info(slot)
	var scene_path := str(data.get("scene", ""))
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		push_error("ไฟล์เซฟเสียหายหรือฉากถูกลบไปแล้ว")
		return false
	GameState.from_dict(data.get("state", {}))
	var pos = data.get("position", null)
	_pending_position = null
	if pos is Array and pos.size() == 2:
		_pending_position = Vector2(pos[0], pos[1])
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
	_apply_position_later()
	return true

func new_game(start_scene: String) -> void:
	GameState.reset()
	_pending_position = null
	get_tree().paused = false
	get_tree().change_scene_to_file(start_scene)

func go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)

func _apply_position_later() -> void:
	# รอให้ฉากใหม่โหลดเสร็จ แล้ววางตัวละครที่ตำแหน่งที่บันทึกไว้
	await get_tree().process_frame
	await get_tree().process_frame
	if _pending_position == null:
		return
	var scene := get_tree().current_scene
	var player := _get_room_player(scene) if scene else null
	if player:
		player.global_position = _pending_position
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.reset_smoothing()
	_pending_position = null

func _get_room_player(scene: Node) -> Node2D:
	var player := scene.get_node_or_null("Player") as Node2D
	if player == null:
		player = scene.get_node_or_null("WorldSort/Player") as Node2D
	return player

# ---------------------------------------------------------------- ตั้งค่าเสียง

func _ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func get_volume(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	return db_to_linear(AudioServer.get_bus_volume_db(idx)) if idx != -1 else 1.0

func set_volume(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	value = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(idx, value <= 0.001)

func save_settings() -> void:
	var data := {}
	for bus_name in BUSES:
		data[bus_name] = get_volume(bus_name)
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if parsed is Dictionary:
		for bus_name in BUSES:
			if parsed.has(bus_name):
				set_volume(bus_name, float(parsed[bus_name]))
