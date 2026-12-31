extends Node
## เชสเชียร์โผล่มาแหย่อลิซในทุกห้อง ห้องละครั้ง (Autoload ชื่อ CheshireVisits)
## บทพูดและเงื่อนไขอยู่ใน data/cheshire_visits.json เพิ่มห้องใหม่ได้โดยไม่ต้องแก้ฉากหรือสคริปต์นี้
##
## หนึ่งรายการใน "visits":
##   id     ชื่อไม่ซ้ำ เล่นจบแล้วจำด้วย flag "ches_<id>_done"
##   room   ชื่อไฟล์ฉาก เช่น "kitchen_room"
##   when   flag ที่ต้องมีครบทุกตัว    not = flag ที่ต้องยังไม่มี
##   when_any   ต้องมี flag อย่างน้อยหนึ่งตัว    when_value = ค่าที่ต้องถูกตั้งแล้ว
##   delay  วินาทีที่ห้องต้องสงบก่อนโผล่ (ค่าเริ่มต้น 1.2)
##   grin   true = เห็นแค่ตากับรอยยิ้ม ใช้กับช่วงหนัก
##   blocks บทพูดแบบเดียวกับ dialogues.json และเพิ่มได้อีก:
##     {"ask": "คำถาม", "options": [{"text": "...", "fine": true, "blocks": [...]}, ...]}
##         fine = ตอบว่าไม่เป็นไร นับเพิ่มใน FINE_KEY    คำตอบจำไว้ที่ค่า "ches_<id>" (0, 1, ...)
##     {"if": {"flag": "..."} หรือ {"value": ["ชื่อ", ค่า]} หรือ {"fine_min": n}, "blocks": [...], "else": [...]}
##     {"effect": "taunt"} หัวเราะ    {"effect": "idle"} ยืน    {"effect": "fine_add"} นับเพิ่มหนึ่ง
##   ใช้ {fine} ในบทพูด = จำนวนครั้งที่บอกว่าไม่เป็นไร
## ห้องหนึ่งโผล่ไม่เกินครั้งเดียวต่อการเข้าห้องหนึ่งครั้ง

const DB_PATH := "res://data/cheshire_visits.json"
const CHESHIRE := preload("res://scenes/characters/cheshire.tscn")
const FINE_KEY := "fine_count"
const DEFAULT_DELAY := 1.2
## จุดยืนรอบตัวอลิซ เรียงตามที่อยากได้ก่อน (ขนาดอลิซ 1 เท่า)
const SPOTS: Array[Vector2] = [
	Vector2(82, -6), Vector2(-82, -6), Vector2(78, 26), Vector2(-78, 26), Vector2(78, -38), Vector2(-78, -38),
	Vector2(62, 4), Vector2(-62, 4), Vector2(110, 0), Vector2(-110, 0), Vector2(50, 46), Vector2(-50, 46),
	Vector2(50, -50), Vector2(-50, -50)]
const FOOT_RADIUS := 15.0

var visits: Array = []
var busy := false
var _pictures := {} # ภาพเฟอร์นิเจอร์ของห้องนี้ ใช้ดูว่าบังตัวจริงไหม

var _scene: Node
var _calm := 0.0
var _seen_here := false  # โผล่ในห้องนี้ไปแล้วตั้งแต่เดินเข้ามา
var _player: CharacterBody2D
var _cheshire: Node2D
var _frozen: Array[Node] = []
var _closed: Array[Node] = []
var _visit_id := ""
var _bell_node: Node

func _ready() -> void:
	var file := FileAccess.open(DB_PATH, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text()) if file else null
	if data is Dictionary and data.get("visits") is Array:
		visits = data["visits"]
	else:
		push_error("CheshireVisits: cannot read %s" % DB_PATH)

func _physics_process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _scene:
		_scene = scene
		_calm = 0.0
		_seen_here = false
		_pictures.clear()
		busy = false
		_frozen.clear()
		_closed.clear()
		_bell_node = _find_bell(scene) if scene else null
		if not DialogueBox.active:  # ฉากเก่าที่ถูกทิ้งกลางบทไม่มีใครมาปิดให้
			DialogueBox.playing_blocks = false
	if busy or _seen_here or scene == null:
		return
	var visit := next_visit()
	if visit.is_empty() or not _is_calm():
		_calm = 0.0
		return
	_calm += delta
	if _calm < float(visit.get("delay", DEFAULT_DELAY)):
		return
	var spot = _find_spot()
	if spot == null:  # ที่แคบไป รออลิซเดินต่ออีกนิด
		_calm -= 0.3
		return
	_play(visit, spot)

## รายการแรกของห้องนี้ที่เงื่อนไขครบและยังไม่เคยเล่น
func next_visit() -> Dictionary:
	var scene := get_tree().current_scene
	if scene == null:
		return {}
	var room := scene.scene_file_path.get_file().get_basename()
	for visit: Dictionary in visits:
		if str(visit.get("room", "")) != room or GameState.has_flag(done_flag(visit)):
			continue
		if _conditions_met(visit):
			return visit
	return {}

func _conditions_met(visit: Dictionary) -> bool:
	var has := func(f) -> bool: return GameState.has_flag(str(f))
	var any_of: Array = visit.get("when_any", [])
	if not visit.get("when", []).all(has) or visit.get("not", []).any(has) or not (any_of.is_empty() or any_of.any(has)):
		return false
	return not visit.has("when_value") or str(GameState.get_value(str(visit["when_value"]), "")) != ""

func done_flag(visit: Dictionary) -> String:
	return "ches_%s_done" % str(visit.get("id", ""))

# ---------------------------------------------------------------- จังหวะที่โผล่ได้

func _is_calm() -> bool:
	var tree := get_tree()
	var scene := tree.current_scene
	if tree.paused or DialogueBox.active or DialogueBox.playing_blocks or scene.is_in_group("no_hud"):
		return false
	if scene.get_node_or_null("Battle") != null or tree.get_first_node_in_group(SaveManager.NO_AUTOSAVE_GROUP) != null:
		return false
	if scene.get("_busy") == true:  # ฉากของห้องกำลังเล่นอยู่ (เช่นเก้าอี้ร้านตัดผม)
		return false
	_player = SaveManager._get_room_player(scene) as CharacterBody2D
	if _player == null or not _player.is_physics_processing() or not _player.is_processing_unhandled_input():
		return false
	for guard in tree.get_nodes_in_group("school_shadow"):
		if int(guard.get("_state")) in [2, 3, 4, 5]:  # ALERT, QUESTION, LUNGE, BATTLE
			return false
	return not is_instance_valid(_bell_node) or int(_bell_node.get("_phase")) == 0

func _find_bell(scene: Node) -> Node:
	for node in scene.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script and script.resource_path.ends_with("school_bell.gd"):
			return node
	return null

## จุดว่างข้างอลิซที่ไม่ทับกำแพงหรือเฟอร์นิเจอร์ ไม่มีอะไรกั้นหรือบัง (null = ไม่มี รออลิซเดินต่อ)
func _find_spot():
	var space := _player.get_world_2d().direct_space_state
	var size := absf(_player.scale.y)
	var tall := size * _body_factor()
	var foot := CircleShape2D.new()
	foot.radius = FOOT_RADIUS * size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = foot
	query.collision_mask = _player.collision_mask
	query.exclude = [_player.get_rid()]
	var cam := _player.get_node_or_null("Camera2D") as Camera2D
	var from := _player.global_position
	for offset in SPOTS:
		var to := from + offset * tall
		if cam and (to.x < cam.limit_left + 50 or to.x > cam.limit_right - 50 or to.y < cam.limit_top + 90 or to.y > cam.limit_bottom - 20):
			continue
		query.transform = Transform2D(0.0, to)
		query.motion = Vector2.ZERO
		if not space.intersect_shape(query, 1).is_empty():
			continue
		# กวาดจากอลิซไปหาจุดนั้น: มีกำแพงบางๆ คั่นก็ไม่เอา
		var ray := PhysicsRayQueryParameters2D.create(from, to, _player.collision_mask, [_player.get_rid()])
		if not space.intersect_ray(ray).is_empty():
			continue
		if not _is_covered(to, tall):
			return to
	return null

## ห้องนี้ปรับตัวอลิซใหญ่กว่าขนาดตั้งต้นใน player.tscn กี่เท่า
func _body_factor() -> float:
	var sprite := _player.get_node_or_null("Sprite") as Node2D
	return maxf(1.0, absf(sprite.scale.y * _player.scale.y) / 3.5) if sprite else 1.0

## มีเฟอร์นิเจอร์ที่อยู่ข้างหน้าจุดนี้บังตัวหรือเปล่า
func _is_covered(foot: Vector2, size: float) -> bool:
	var body := Rect2(foot + Vector2(-20, -52) * size, Vector2(40, 48) * size)
	for prop in _player.get_parent().get_children():
		if prop.has_method("line_y") and prop.line_y(foot.x) > foot.y and _hides(prop, body):
			return true
	# ห้องรุ่นแรก (occluder.gd): ของจะทับทุกตัวเมื่อผู้เล่นอยู่ข้างหลังมัน จึงต้องเลี่ยงทั้งสองกรณี
	for prop: Sprite2D in get_tree().current_scene.find_children("*", "Sprite2D", true, false):
		if not prop.has_method("_is_behind") or prop.texture == null:
			continue
		if (prop._is_behind(foot) or prop._is_behind(_player.global_position)) and (prop.get_global_transform() * prop.get_rect()).intersects(body):
			return true
	return false

## ภาพของชิ้นนี้ทับตัวเกิน 1 ใน 10 ไหม (นับเฉพาะพิกเซลที่ทึบ มุมว่างของภาพไม่นับ)
func _hides(prop: Node2D, body: Rect2) -> bool:
	var shared := Rect2(prop.global_position, prop.region.size).intersection(body)
	if not shared.has_area() or prop.texture == null:
		return false
	var key: int = prop.texture.get_instance_id()
	if not _pictures.has(key):
		var picture: Image = prop.texture.get_image()
		if picture == null:
			return false
		if picture.is_compressed():
			picture.decompress()
		_pictures[key] = picture
	var image: Image = _pictures[key]
	var start: Vector2 = shared.position - prop.global_position + prop.region.position
	var solid := 0
	for x in range(0, int(shared.size.x), 6):
		for y in range(0, int(shared.size.y), 6):
			var at := Vector2i(start) + Vector2i(x, y)
			if at.x >= 0 and at.y >= 0 and at.x < image.get_width() and at.y < image.get_height() and image.get_pixelv(at).a > 0.5:
				solid += 1
	return solid * 36.0 > body.get_area() * 0.1

# ---------------------------------------------------------------- ฉาก

func _play(visit: Dictionary, spot: Vector2) -> void:
	busy = true
	_seen_here = true
	_visit_id = str(visit.get("id", ""))
	var scene := get_tree().current_scene
	_lock(scene)
	_cheshire = CHESHIRE.instantiate()
	_cheshire.name = "CheshireVisit"
	_cheshire.set("start_hidden", true)
	_cheshire.set("player_path", NodePath("../" + str(_player.name)))
	_cheshire.position = (_player.get_parent() as Node2D).to_local(spot) if _player.get_parent() is Node2D else spot
	_player.get_parent().add_child(_cheshire)
	_face_player(spot.x < _player.global_position.x)
	var grin := bool(visit.get("grin", false))
	AudioManager.play_sfx("vanish", -8.0)
	if grin:
		await _cheshire.grin_appear()
	else:
		await _cheshire.appear()
	if not _still_in(scene):
		return
	await _run_blocks(visit.get("blocks", []), scene, grin)
	if not _still_in(scene):
		return
	# จำก่อนหายตัว จะได้ไม่เล่นซ้ำถ้าฉากเปลี่ยนกลางคัน
	GameState.set_flag(done_flag(visit))
	AudioManager.play_sfx("vanish", -8.0)
	await _cheshire.vanish()
	if not _still_in(scene):
		return
	_cheshire.queue_free()
	_cheshire = null
	_unlock(scene)

## scene ไม่ระบุชนิด: ห้องอาจถูกทิ้งไปแล้วกลางบท
func _still_in(scene) -> bool:
	return busy and is_instance_valid(scene) and scene.is_inside_tree() and get_tree().current_scene == scene and is_instance_valid(_cheshire)

func _run_blocks(blocks: Array, scene, grin: bool) -> void:
	for block: Dictionary in blocks:
		if not _still_in(scene):
			return
		if block.has("if"):
			await _run_blocks(block.get("blocks", []) if _passes(block["if"]) else block.get("else", []), scene, grin)
		elif block.has("ask"):
			await _ask(block, scene, grin)
		elif block.has("effect"):
			await _effect(str(block["effect"]), block, grin)
		else:
			await DialogueBox.play_blocks([_with_count(block)])

func _ask(block: Dictionary, scene, grin: bool) -> void:
	var options: Array = block.get("options", [])
	var texts := options.map(func(o: Dictionary) -> String: return str(o.get("text", "")))
	var pick := -1
	while pick < 0 and _still_in(scene):
		pick = await DialogueBox.ask("เชสเชียร์", str(block["ask"]), texts)
	if not _still_in(scene):
		return
	GameState.set_value("ches_" + _visit_id, pick)
	var chosen: Dictionary = options[pick]
	if chosen.get("fine", false):
		_add_fine()
	await _run_blocks(chosen.get("blocks", []), scene, grin)

func _effect(effect: String, block: Dictionary, grin: bool) -> void:
	match effect:
		"taunt":
			if not grin:
				_cheshire.taunt(0.0)
		"idle":
			if not grin:
				_cheshire.idle()
		"fine_add":
			_add_fine()
		"wait":
			await get_tree().create_timer(float(block.get("seconds", 0.6))).timeout

func _passes(rule: Dictionary) -> bool:
	if rule.has("flag"):
		return GameState.has_flag(str(rule["flag"]))
	if rule.has("value"):
		return str(GameState.get_value(str(rule["value"][0]), "")) == str(rule["value"][1])
	return fine_count() >= int(rule.get("fine_min", 0))

func fine_count() -> int:
	return int(GameState.get_value(FINE_KEY, 0))

func _add_fine() -> void:
	GameState.set_value(FINE_KEY, fine_count() + 1)

func _with_count(block: Dictionary) -> Dictionary:
	var out := block.duplicate(true)
	var lines: Array = out.get("lines", [])
	for i in lines.size():
		if lines[i] is Dictionary:
			lines[i]["text"] = str(lines[i].get("text", "")).replace("{fine}", str(fine_count()))
		else:
			lines[i] = str(lines[i]).replace("{fine}", str(fine_count()))
	return out

# ---------------------------------------------------------------- ล็อกห้องระหว่างฉาก

## หยุดอลิซ เงาตรวจการ กริ่ง และจุดกด E ทั้งห้อง ปิดเมนูกับเซฟ (กลุ่ม no_hud เหมือนฉากเด็กสาว)
func _lock(scene: Node) -> void:
	scene.add_to_group("no_hud")
	_player.velocity = Vector2.ZERO
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	if _player.has_method("_update_animation"):
		_player.call("_update_animation", Vector2.ZERO)
	var prompt := _player.get_node_or_null("PromptLabel") as CanvasItem
	if prompt:
		prompt.hide()
	for guard in get_tree().get_nodes_in_group("school_shadow"):
		if guard.is_physics_processing():
			guard.set_physics_process(false)
			_frozen.append(guard)
	if is_instance_valid(_bell_node) and _bell_node.is_processing():
		_bell_node.set_process(false)
		_closed.append(_bell_node)

func _unlock(scene: Node) -> void:
	for guard in _frozen:
		if is_instance_valid(guard):
			guard.set_physics_process(true)
	for node in _closed:
		if is_instance_valid(node):
			node.set_process(true)
	_frozen.clear()
	_closed.clear()
	if is_instance_valid(_player):
		_player.set_physics_process(true)
		_player.set_process_unhandled_input(true)
	scene.remove_from_group("no_hud")
	busy = false

func _face_player(left: bool) -> void:
	var alice := _player.get_node_or_null("Sprite") as AnimatedSprite2D
	if alice == null or alice.sprite_frames == null or not alice.sprite_frames.has_animation("stand_side"):
		return
	alice.flip_h = left
	alice.play("stand_side")
	if "facing" in _player:
		_player.set("facing", "side")
