extends Node
## ระบบเซฟ (Autoload ชื่อ SaveManager) มี 40 ช่อง (10 หน้า หน้าละ 4 ช่อง, slot 1-40) + ช่องออโต้เซฟ (slot 0)
## - SaveManager.save_game(slot, ภาพย่อ)  บันทึกห้อง ตำแหน่ง ไอเท็ม สถานะเนื้อเรื่อง และภาพย่อหน้าจอ
## - SaveManager.load_game(slot)          โหลดกลับไปที่ห้องและตำแหน่งที่บันทึกไว้
## - SaveManager.get_slot_info(slot)      ข้อมูลของช่อง (ว่าง = {})
## - SaveManager.has_any_save()           มีเซฟอย่างน้อย 1 ช่องหรือไม่ (นับออโต้เซฟด้วย)
## - SaveManager.latest_slot()            ช่องที่บันทึกล่าสุด (รวมออโต้เซฟ) ไม่มีเลย = -1
## - SaveManager.autosave()               บันทึกลงช่องออโต้เซฟ (ทำเองอัตโนมัติ: เข้าห้องใหม่ + ทุก 5 นาที)
## - SaveManager.new_game(path)           ล้างสถานะแล้วเริ่มที่ฉากนั้น
## - SaveManager.go_to_main_menu()        กลับเมนูหลัก
## ไฟล์อยู่ที่ user://save_1.json ... save_40.json และภาพย่อ save_1.png ...
## ออโต้เซฟอยู่ที่ user://autosave.json และ autosave.png
## (บน Windows: %APPDATA%/Godot/app_userdata/<ชื่อโปรเจกต์>)
## ชื่อห้องที่แสดงในช่องเซฟ แก้ได้ที่ ROOM_NAMES ด้านล่าง
##
## ตั้งค่าเสียง: สร้างช่องเสียง Music และ SFX ให้อัตโนมัติ และจำความดังไว้ที่ user://settings.json

signal saved(slot: int)
signal autosaved

const SLOTS_PER_PAGE := 4
const PAGE_COUNT := 10
const SLOT_COUNT := SLOTS_PER_PAGE * PAGE_COUNT
const AUTO_SLOT := 0
## ออโต้เซฟ: หลังเข้าห้องใหม่กี่วินาที และบันทึกซ้ำทุกกี่วินาทีระหว่างเล่น (นับเฉพาะตอนเล่นจริง ไม่นับตอนหยุดเกม)
const AUTOSAVE_ROOM_DELAY := 0.6
const AUTOSAVE_INTERVAL := 300.0
## โหนดในกลุ่มนี้ = กำลังเล่นฉากในห้องอยู่ ห้ามออโต้เซฟจนกว่าโหนดจะออกจากกลุ่ม
const NO_AUTOSAVE_GROUP := "no_autosave"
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
	"res://scenes/rooms/school_courtyard.tscn": "ลานรั้วโรงเรียน",
	"res://scenes/rooms/school_infirmary.tscn": "ห้องพยาบาล",
	"res://scenes/rooms/school_auditorium.tscn": "ห้องปกครอง",
	"res://scenes/rooms/theatre.tscn": "โรงละคร",
	"res://scenes/rooms/salon_front.tscn": "ร้านตัดผม",
	"res://scenes/rooms/salon_back.tscn": "หลังร้านตัดผม",
	"res://scenes/rooms/bedroom.tscn": "ห้องนอนของเกรซ",
	"res://scenes/rooms/alley.tscn": "ซอยกลับบ้าน",
	"res://scenes/rooms/house_maze.tscn": "เขาวงกต",
	"res://scenes/rooms/house_front_moon.tscn": "หน้าคฤหาสน์",
	"res://scenes/rooms/house_front_red.tscn": "หน้าคฤหาสน์",
	"res://scenes/rooms/house_living.tscn": "ห้องนั่งเล่น",
	"res://scenes/rooms/house_bedroom.tscn": "ห้องที่ล็อกอยู่",
	"res://scenes/rooms/house_play_day.tscn": "สนามเด็กเล่น",
	"res://scenes/rooms/house_play_night.tscn": "สนามเด็กเล่นยามดึก",
	"res://scenes/rooms/house_study.tscn": "ห้องสีแดง",
	"res://scenes/rooms/ep5_wake.tscn": "ห้องพักที่ไม่คุ้นตา",
	"res://scenes/rooms/ep5_play.tscn": "สนามเด็กเล่นในฝัน",
	"res://scenes/rooms/ep5_front.tscn": "หน้าคฤหาสน์ยามดึก",
	"res://scenes/rooms/ep5_ward.tscn": "โรงพยาบาลสีขาว",
	"res://scenes/rooms/ep5_hub.tscn": "ห้องพักสีขาว",
	"res://scenes/rooms/ep5_hall.tscn": "ทางเดินสี่ประตู",
	"res://scenes/rooms/ep5_room1.tscn": "ห้องที่ 1",
	"res://scenes/rooms/ep5_secret.tscn": "ใต้ปล่องไฟ",
	"res://scenes/rooms/ep5_room2.tscn": "ห้องที่ 2",
	"res://scenes/rooms/ep5_room3.tscn": "ห้องที่ 3",
	"res://scenes/rooms/ep5_room3b.tscn": "ห้องกระดาน XO",
	"res://scenes/rooms/ep5_room3c.tscn": "ห้องเก็บหนังสือ",
	"res://scenes/rooms/ep5_r4tv.tscn": "ห้องที่มีแค่ทีวี",
	"res://scenes/rooms/ep5_dawn.tscn": "ตรอกตอนรุ่งสาง",
	"res://scenes/rooms/ep5_r4cage.tscn": "ห้องที่ 4",
}

var _pending_position = null
var _load_serial := 0
## ออโต้เซฟ
var _seen_scene: Node = null
var _room_wait := -1.0        # >= 0: รอบันทึกห้องใหม่ (นับถอยหลัง) ; < 0: ไม่มีงานรอ
var _skip_room_autosave := false
var _auto_timer := 0.0
var _autosaving := false

func _ready() -> void:
	_migrate_legacy_save()
	_ensure_buses()
	_load_settings()
	# ให้กล่องข้อความใช้ถามยืนยันได้ แม้เกมหยุดชั่วคราวอยู่ (ตอนเปิดหน้าต่างเซฟ)
	DialogueBox.process_mode = Node.PROCESS_MODE_ALWAYS
	# บันทึกเอง (ช่องใดก็ได้) = เริ่มนับ 5 นาทีใหม่
	saved.connect(func(_slot: int): _auto_timer = 0.0)

func _json_path(slot: int) -> String:
	return "user://autosave.json" if slot == AUTO_SLOT else "user://save_%d.json" % slot

func _thumb_path(slot: int) -> String:
	return "user://autosave.png" if slot == AUTO_SLOT else "user://save_%d.png" % slot

## หน้า (1-10) ที่ช่องนี้อยู่ ออโต้เซฟ = หน้า 0
func page_of(slot: int) -> int:
	return 0 if slot <= AUTO_SLOT else (slot - 1) / SLOTS_PER_PAGE + 1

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
	for s in range(AUTO_SLOT, SLOT_COUNT + 1):
		if has_save(s):
			return true
	return false

func latest_save_time() -> String:
	var s := latest_slot()
	return str(get_slot_info(s).get("time", "")) if s >= 0 else ""

## ช่องที่บันทึกล่าสุด (เทียบเวลาในไฟล์ รวมออโต้เซฟ) ไม่มีเซฟเลย = -1
## ถ้าเวลาเท่ากัน ช่องที่ผู้เล่นบันทึกเองชนะออโต้เซฟ
## manual_only = true: ไม่นับออโต้เซฟ
func latest_slot(manual_only: bool = false) -> int:
	var best := -1
	var best_time := ""
	for s in range(AUTO_SLOT, SLOT_COUNT + 1):
		if manual_only and s == AUTO_SLOT:
			continue
		if not has_save(s):
			continue
		var t := str(get_slot_info(s).get("time", ""))
		if best == -1 or t > best_time or (t == best_time and best == AUTO_SLOT):
			best = s
			best_time = t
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
## hide_ui = false: ถ่ายทั้งจอตามที่เห็น ไม่ซ่อน HUD (ใช้กับออโต้เซฟ กันจอกะพริบระหว่างเล่น)
func capture_thumbnail(hide_ui := true) -> Image:
	var hud := get_node_or_null("/root/Hud") as CanvasLayer
	var scene := get_tree().current_scene
	var bell: CanvasLayer = null
	if not hide_ui:
		hud = null
	elif scene != null:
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

# ---------------------------------------------------------------- ออโต้เซฟ

## ตอนนี้ออโต้เซฟได้ไหม: อยู่ในห้องที่เซฟได้ เกมไม่หยุด ไม่มีบทสนทนา/หน้าต่างเซฟ/การต่อสู้ และไม่ได้กำลังโหลด
func can_autosave() -> bool:
	if _autosaving or not can_save() or get_tree().paused or _pending_position != null:
		return false
	if DialogueBox.active:
		return false
	# ฉากสั้นในห้องที่ยังเล่นไม่จบ (เช่น The boy เดินออกแล้วจะพูดต่อ) ใส่ตัวเองในกลุ่มนี้ไว้จนจบฉาก
	if get_tree().get_first_node_in_group(NO_AUTOSAVE_GROUP) != null:
		return false
	var panel := get_node_or_null("/root/SavePanel") as CanvasLayer
	if panel and panel.visible:
		return false
	return get_tree().current_scene.get_node_or_null("Battle") == null

## บันทึกลงช่องออโต้เซฟ (พร้อมภาพย่อ) คืน true ถ้าบันทึกสำเร็จ
func autosave() -> bool:
	if not can_autosave():
		return false
	_autosaving = true
	var scene := get_tree().current_scene
	var thumb: Image = await capture_thumbnail(false)
	# ระหว่างรอถ่ายภาพ ห้องอาจเปลี่ยนหรือเริ่มบทสนทนา ให้ยกเลิก
	_autosaving = false
	if get_tree().current_scene != scene or not can_autosave():
		return false
	if not save_game(AUTO_SLOT, thumb):
		return false
	autosaved.emit()
	return true

func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _seen_scene:
		# เข้าห้องใหม่: รอให้ห้องตั้งตัวสักครู่แล้วค่อยบันทึก (เว้นห้องที่เพิ่งโหลดจากเซฟ เพราะมีเซฟอยู่แล้ว)
		# (ระหว่างเปลี่ยนฉาก current_scene เป็น null ชั่วครู่ ไม่นับเป็นห้องใหม่)
		_seen_scene = scene
		if scene != null:
			_room_wait = -1.0 if _skip_room_autosave else AUTOSAVE_ROOM_DELAY
			_skip_room_autosave = false
	if scene == null or _autosaving:
		return
	if _room_wait >= 0.0:
		_room_wait = maxf(0.0, _room_wait - delta)
		# ถ้าเข้าห้องมาแล้วมีบทสนทนาหรือฉากเล่าเรื่อง จะรอจนจบแล้วค่อยบันทึก
		if _room_wait <= 0.0 and can_autosave():
			_room_wait = -1.0
			autosave()
		return
	if can_save() and not get_tree().paused:
		_auto_timer += delta
		if _auto_timer >= AUTOSAVE_INTERVAL and can_autosave():
			autosave()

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
	_skip_room_autosave = true
	_auto_timer = 0.0
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
	_apply_position_later()
	return true

func new_game(start_scene: String) -> void:
	GameState.reset()
	_pending_position = null
	_load_serial += 1
	get_tree().paused = false
	get_tree().change_scene_to_file(start_scene)

func go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)

func _apply_position_later() -> void:
	# รอให้ฉากใหม่โหลดเสร็จ แล้ววางตัวละครที่ตำแหน่งที่บันทึกไว้
	# ถ้ามีการโหลดใหม่ซ้อนเข้ามาระหว่างรอ ให้งานเก่าเลิกไป งานล่าสุดเป็นตัววางตำแหน่ง
	_load_serial += 1
	var serial := _load_serial
	await get_tree().process_frame
	await get_tree().process_frame
	if serial != _load_serial or _pending_position == null:
		return
	var pos: Vector2 = _pending_position
	var scene := get_tree().current_scene
	var player := _get_room_player(scene) if scene else null
	if player:
		# เซฟเก่าอาจอยู่ในจุดที่ตอนนี้มีเฟอร์นิเจอร์ทับ ถ้าติดก็ให้อยู่ที่จุดเกิดปกติของห้องแทน
		var blocked: bool = await _is_position_blocked(player, pos)
		if serial != _load_serial or not is_instance_valid(player):
			return
		if not blocked and _is_shut_in(player, pos):
			blocked = true
		if blocked:
			push_warning("ตำแหน่งในเซฟถูกสิ่งของทับ ใช้จุดเกิดของห้องแทน")
		else:
			player.global_position = pos
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.reset_smoothing()
	_pending_position = null

func _is_position_blocked(player: Node2D, pos: Vector2) -> bool:
	var body := player as CollisionObject2D
	var col := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body == null or col == null or col.shape == null:
		return false
	await get_tree().physics_frame
	if not is_instance_valid(player) or not player.is_inside_tree():
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	# ย่อรูปทรงลงเล็กน้อย ยืนชิดกำแพงตามปกติจะได้ไม่นับว่าติด นับเฉพาะตัวที่จมเข้าไปในของจริง ๆ
	query.shape = _shrunk_shape(col.shape, 3.0)
	var xform := col.global_transform
	xform.origin = pos + (col.global_position - player.global_position)
	query.transform = xform
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	query.collide_with_areas = false
	return not player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

## จุดในเซฟว่างอยู่ แต่เป็นช่องปิดเล็ก ๆ ที่เดินออกไปหาจุดเกิดของห้องไม่ได้ (เช่น ในกระบะทราย)
## ไล่เดินทีละ 4 พิกเซลจากจุดในเซฟ ถ้าถึงจุดเกิดหรือพื้นที่กว้างพอแล้วถือว่าไม่ติด
const SHUT_STEP := 4.0
const SHUT_CELLS := 3000

func _is_shut_in(player: Node2D, pos: Vector2) -> bool:
	var body := player as CollisionObject2D
	var col := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body == null or col == null or col.shape == null or not player.is_inside_tree():
		return false
	var space := player.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shrunk_shape(col.shape, 0.5)
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	var xform := col.global_transform
	var offset := col.global_position - player.global_position
	var goal := Vector2i(((player.global_position - pos) / SHUT_STEP).round())
	var seen := {}
	var queue: Array[Vector2i] = []
	# เริ่มจากรอบตัวด้วย เพราะยืนชิดของอาจจมเข้าไปนิดเดียว
	for y in range(-1, 2):
		for x in range(-1, 2):
			queue.append(Vector2i(x, y))
			seen[Vector2i(x, y)] = true
	var i := 0
	var open := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		xform.origin = pos + Vector2(cell) * SHUT_STEP + offset
		query.transform = xform
		if not space.intersect_shape(query, 1).is_empty():
			continue
		open += 1
		if open >= SHUT_CELLS or (cell - goal).length_squared() <= 2:
			return false
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	return true

func _shrunk_shape(shape: Shape2D, by: float) -> Shape2D:
	if shape is CircleShape2D:
		var c := CircleShape2D.new()
		c.radius = maxf(1.0, shape.radius - by)
		return c
	if shape is CapsuleShape2D:
		var cap := CapsuleShape2D.new()
		cap.radius = maxf(1.0, shape.radius - by)
		cap.height = maxf(cap.radius * 2.0, shape.height - by * 2.0)
		return cap
	if shape is RectangleShape2D:
		var r := RectangleShape2D.new()
		r.size = (shape.size - Vector2(by, by) * 2.0).max(Vector2(2, 2))
		return r
	return shape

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
