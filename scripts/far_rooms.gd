extends Node2D
## ทางเชื่อมและห้องข้างเคียงที่เห็นราง ๆ ในความมืด ให้แมพดูต่อกันในระดับพื้นเดียวกัน
## - room_base.gd เรียก attach() ให้เองตอนเข้าห้อง ห้องที่ไม่มีใน DOORS จะไม่มีอะไรเปลี่ยน
## - ประตูด้านหน้าห้อง: ทางเดินหิน (path_*.png) ทอดจากขั้นประตูไปถึงซุ้มเสาของห้องถัดไป (gate_*.png) เลยซุ้มไปเห็นพื้นห้องนั้นจาง ๆ ในระดับเดียวกัน
## - ประตูที่ผนังด้านหลัง: เห็นห้องถัดไปจาง ๆ เหนือกำแพง ทุกห้องจางหายตรงขอบกำแพงห้องนี้ ไม่มีรอยต่อที่มุมห้อง
## - ภาพใน assets/maps/far/ เป็นภาพห้องย่อครึ่ง พื้นนอกห้องโปร่งใส ส่วน _edge คือเงาห้องแบบฟุ้ง (1 จุด = 8 px)
## - ประตูระหว่างห้อง (far_door.gd): ตอนออก ประตูเปิดแล้วอลิซเดินผ่านไป พอถึงห้องใหม่ ประตูที่เพิ่งผ่านมาปิดลงข้างหลัง

const FarDoor := preload("res://scripts/far_door.gd")
const FOLDER := "res://assets/maps/far/"
const VIEW_MORE := Vector2(210, 150)  # กล้องเลื่อนเลยขอบภาพห้องได้อีกเท่านี้ (เฉพาะด้านที่มีห้องอื่น)
const TINT := Color(0.72, 0.7, 0.92, 0.95)  # สีและความชัดของห้องข้าง ๆ
const GLOW := 430.0  # ประตูที่ผนังด้านหลัง: เห็นไกลเท่านี้แล้วมืดสนิท
const WALL_AHEAD := 400.0  # ต้องไกลกว่านี้ถึงพ้นกำแพง
const PATH_TILES := 2.0  # ทางเชื่อมยาวกี่แผ่นหิน (ตรงกับ path_*.png)
const NO_PILLARS := ["school_corridor"]  # มองผ่านซุ้มใช้ภาพพื้นไม่มีเสา
const EDGE_PAD := 128.0
const LEAN := 150.0
const PACE := 3.4  # ก้าว (แผ่นหิน) ต่อวินาที ตอนเดินออก
const LEAVE_TIME := 0.32
const DOOR_TIME := 0.38
const ARRIVE_TIME := 0.55
## ประตูระหว่างห้อง: ห้อง -> ห้องถัดไป -> จุดกลางธรณีประตูในภาพห้อง (ไม่นับทางไปห้องหมากรุก)
const DOORS := {
	"vacant_room": {"kitchen_room": Vector2(1014, 856)},
	"kitchen_room": {"vacant_room": Vector2(208, 596.2), "memory_parlor": Vector2(1018, 814.1)},
	"memory_parlor": {"kitchen_room": Vector2(212, 658.2)},
	"school_entrance": {"school_corridor": Vector2(1008, 535.8)},
	"school_corridor": {"school_classroom": Vector2(210, 627.2), "school_infirmary": Vector2(1040, 555.2), "school_courtyard": Vector2(1028, 841.3), "school_entrance": Vector2(380, 845.1)},
	"school_classroom": {"school_corridor": Vector2(1026, 846.2)},
	"school_infirmary": {"school_auditorium": Vector2(1172, 622.6), "school_corridor": Vector2(376, 847.2)},
	"school_courtyard": {"school_corridor": Vector2(210, 651.2)},
	"school_auditorium": {"school_infirmary": Vector2(380, 877.1)},
	"alley": {},
}
const HUB_DOOR := {"vacant_room": {"checker_room": Vector2(1044, 565.1)}}  # ประตูไปห้องหมากรุก: มีแค่ประตู ไม่มีห้องราง ๆ
## ทางเชื่อมหน้าประตู: ห้อง -> [ชื่อภาพ, มุมซ้ายบนของภาพ, ขนาดก้าวต่อแผ่นหิน, ห้องปลายทาง, มุมซ้ายบนของซุ้มเสา] ปลายทางว่าง = หายไปในความมืด
const PATHS := {
	"vacant_room": [["vacant_room", Vector2(980, 824), Vector2(80, 38.4), "kitchen_room", Vector2(968, 772)]],
	"kitchen_room": [["kitchen_room", Vector2(972, 776), Vector2(80, 38.4), "memory_parlor", Vector2(972, 728)]],
	"school_corridor": [["school_corridor_se", Vector2(996, 808), Vector2(80, 38.4), "school_courtyard", Vector2(980, 756)],
		["school_corridor_sw", Vector2(164, 812), Vector2(-80, 38.4), "school_entrance", Vector2(12, 760)]],
	"school_classroom": [["school_classroom", Vector2(992, 812), Vector2(80, 38.4), "school_corridor", Vector2(980, 760)]],
	"school_infirmary": [["school_infirmary", Vector2(160, 816), Vector2(-80, 38.4), "school_corridor", Vector2(8, 760)]],
	"school_auditorium": [["school_auditorium", Vector2(156, 840), Vector2(-80, 38.4), "school_infirmary", Vector2(12, 792)]],
	"school_entrance": [["school_entrance", Vector2(156, 804), Vector2(-80, 38.4), ""]],
	"alley": [["alley", Vector2(192, 856), Vector2(-80, 38.4), ""]],
}
## ประตูที่เปิดค้างอยู่ในภาพห้อง: อลิซเดินผ่านได้เลย ไม่มีบานให้เปิดปิด
const OPEN := {"school_entrance": ["school_corridor"]}
const CUT_SHADER := """
shader_type canvas_item;
uniform sampler2D mask : filter_nearest;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);
void fragment() { COLOR.a *= step(0.5, texture(mask, part.xy + UV * part.zw).a); }
"""
const FAR_SHADER := """
shader_type canvas_item;
uniform vec2 door;
uniform vec4 tint;
uniform float glow;
uniform vec2 onward = vec2(0.0);  // ไม่ใช่ศูนย์ = ประตูปลายทางเชื่อม
uniform sampler2D edge : filter_linear, repeat_disable;
uniform vec4 edge_box;
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	bool gate = dot(onward, onward) > 0.0;
	vec2 s = TEXTURE_PIXEL_SIZE * (gate ? 0.6 : 1.25);
	vec4 soft = (texture(TEXTURE, UV + s) + texture(TEXTURE, UV - s) + texture(TEXTURE, UV + vec2(s.x, -s.y)) + texture(TEXTURE, UV + vec2(-s.x, s.y))) * 0.25;
	float far = 1.0 - smoothstep(0.0, 1.0, length((world - door) * vec2(1.0, 1.35)) / glow);
	if (gate) {
		// พื้นห้องถัดไปเท่านั้น: ตัดกำแพงหลังของห้องนั้นตรงแนวซุ้มเสา ไม่ให้บังทางเดิน
		vec2 inward = normalize(vec2(onward.y, onward.x) * sign(onward.x));
		float ground = 1.0 - smoothstep(0.15, 1.0, length((world - door - onward * 90.0) / vec2(330.0, 175.0)));
		far = ground * 1.1 * step(26.0, dot(world - door, inward));  // 26 = ใต้ธรณีของทางเดิน
	}
	float wall = 1.0 - smoothstep(0.03, 0.5, texture(edge, (world - edge_box.xy) / edge_box.zw).a);
	COLOR = vec4(soft.rgb * tint.rgb * max(far, 1.0), soft.a * min(far, 1.0) * wall * tint.a);
}
"""

static var _arrive_from := Vector2.ZERO  # ทิศที่เดินมาจากห้องก่อนหน้า ใช้ครั้งเดียว
static var _came_from := ""  # ห้องก่อนหน้า ประตูบานนั้นปิดลงตอนมาถึง ใช้ครั้งเดียว

var _ways := {}  # ชื่อห้อง -> ทิศบนจอ
var _steps := {}  # ชื่อห้องที่มีทางเชื่อมไปถึง -> ก้าวต่อแผ่นหิน
var _doors := {}  # ชื่อห้อง -> ประตู (far_door.gd)
var _camera: Camera2D
var _veil: ColorRect

static func attach(room: Node2D, background: Sprite2D, camera: Camera2D) -> void:
	var id := room.scene_file_path.get_file().get_basename()
	if DOORS.has(id):
		var far := new()
		far.name = "FarRooms"
		room.add_child(far)
		far._build(id, background, camera)
		return
	_arrive_from = Vector2.ZERO
	_came_from = ""

## ห้องที่ไม่มีห้องราง ๆ (ห้องหมากรุก) บอกไว้ก่อนเปลี่ยนฉาก
static func leaving(room: Node) -> void:
	_came_from = room.scene_file_path.get_file().get_basename()

func _build(id: String, background: Sprite2D, camera: Camera2D) -> void:
	add_to_group("far_rooms")
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = background.z_index
	_camera = camera
	var size := background.texture.get_size()
	var mask := load(FOLDER + id + ".png") as Texture2D
	if mask == null:
		return
	_cut(background, mask, Rect2(Vector2.ZERO, size))
	var front := background.get_parent().get_node_or_null("FrontLayer") as Sprite2D
	if front and front.texture:
		_cut(front, mask, Rect2(front.position - background.position, front.texture.get_size() * front.scale))
	var box := Rect2(background.global_position - Vector2.ONE * EDGE_PAD, Vector2(1664, 1384))
	var seen := Rect2(Vector2.ZERO, size)
	for path: Array in PATHS.get(id, []):
		var stones := Sprite2D.new()
		stones.name = "Path_" + str(path[0])
		stones.texture = load(FOLDER + "path_%s.png" % path[0])
		stones.centered = false
		stones.position = background.position + (path[1] as Vector2)
		stones.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		stones.z_index = 2 - z_index  # เหนือ FrontLayer (1) เพราะบางห้องมีขั้นบันไดอยู่ในภาพนั้นด้วย
		add_child(stones)
		if path.size() > 4:
			var gate := Sprite2D.new()
			gate.name = "Gate_" + str(path[3])
			gate.texture = load(FOLDER + "gate_%s.png" % path[0])
			gate.centered = false
			gate.position = background.position + (path[4] as Vector2)
			gate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			gate.z_index = stones.z_index
			add_child(gate)
		seen = seen.merge(Rect2(path[1], stones.texture.get_size()))
		if path[3] != "":
			_steps[path[3]] = path[2]
	for other: String in DOORS[id]:
		var here: Vector2 = DOORS[id][other]
		var front_door := _steps.has(other)
		var step: Vector2 = _steps[other] if front_door else -_step_from(other, id)
		var shift: Vector2 = here + step * PATH_TILES - DOORS[other][id]
		var way := step.normalized()
		_ways[other] = way
		var fog := _material(FAR_SHADER)
		fog.set_shader_parameter("door", background.global_position + here + (step * PATH_TILES if front_door else way * WALL_AHEAD))
		fog.set_shader_parameter("onward", way if front_door else Vector2.ZERO)
		fog.set_shader_parameter("tint", TINT)
		fog.set_shader_parameter("glow", GLOW)
		fog.set_shader_parameter("edge", load(FOLDER + id + "_edge.png"))
		fog.set_shader_parameter("edge_box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
		var ghost := Sprite2D.new()
		ghost.name = "Far_" + other
		ghost.texture = load(FOLDER + other + ("_floor.png" if front_door and other in NO_PILLARS else ".png"))
		ghost.centered = false
		ghost.position = background.position + shift
		ghost.scale = Vector2(2, 2)
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ghost.light_mask = 0
		ghost.material = fog
		if not front_door:
			ghost.z_index = -1  # หลังกำแพงห้องนี้
		add_child(ghost)
		for path: Array in PATHS.get(other, []):
			if front_door or path[3] != id: continue
			var link := Sprite2D.new()  # ทางเชื่อมที่ทอดจากห้องนั้นมาหาประตูนี้
			link.name = "Link_" + other
			link.texture = load(FOLDER + "path_%s.png" % path[0])
			link.centered = false
			link.position = ghost.position + (path[1] as Vector2)
			link.z_index = -1
			link.light_mask = 0
			link.material = fog
			add_child(link)
		seen = seen.merge(Rect2(shift, size))
	_hang_doors(id, background)
	camera.limit_left = int(maxf(seen.position.x, -VIEW_MORE.x))
	camera.limit_top = int(maxf(seen.position.y, -VIEW_MORE.y))
	camera.limit_right = int(minf(seen.end.x, size.x + VIEW_MORE.x))
	camera.limit_bottom = int(minf(seen.end.y, size.y + VIEW_MORE.y))
	if _doors.has(_came_from):
		var behind: Node2D = _doors[_came_from]
		behind.set("openness", 1.0)
		behind.call("swing", 0.0, 0.42, 0.3 if _arrive_from != Vector2.ZERO else 0.15)
	_came_from = ""
	if _arrive_from != Vector2.ZERO:
		_arrive()

func _hang_doors(id: String, background: Sprite2D) -> void:
	var sills: Dictionary = DOORS[id].duplicate()
	sills.merge(HUB_DOOR.get(id, {}))
	for other: String in sills:
		var gate := _steps.has(other)
		var key := "%s_%s" % ([other, id] if gate else [id, other])
		if not FarDoor.known(key) or (not gate and other in OPEN.get(id, [])):
			continue
		var door := FarDoor.new()
		door.name = "Door_" + other
		door.player = _camera.get_parent() as Node2D
		add_child(door)
		if gate:
			var step: Vector2 = _steps[other]
			door.setup(key, background.position + (sills[other] as Vector2) + step * PATH_TILES, true, -step.y / step.x)
		else:
			door.setup(key, background.position)
		_doors[other] = door

## ก้าวของทางเชื่อมที่ออกจากห้อง room ไปห้อง to
func _step_from(room: String, to: String) -> Vector2:
	for path: Array in PATHS.get(room, []):
		if path[3] == to:
			return path[2]
	return Vector2(80, 38.4)

## ตัดพื้นดำรอบห้องออก ให้เห็นห้องข้างหลัง (ภาพต้นฉบับไม่เปลี่ยน)
func _cut(sprite: Sprite2D, mask: Texture2D, part: Rect2) -> void:
	var full := mask.get_size() * 2.0
	var cut := _material(CUT_SHADER)
	cut.set_shader_parameter("mask", mask)
	cut.set_shader_parameter("part", Vector4(part.position.x / full.x, part.position.y / full.y, part.size.x / full.x, part.size.y / full.y))
	sprite.material = cut

func _material(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var material_ := ShaderMaterial.new()
	material_.shader = shader
	return material_

func _make_veil(alpha: float) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3  # เหนือห้องและขอบมืด ใต้ HUD
	add_child(layer)
	_veil = ColorRect.new()
	_veil.color = Color(0.01, 0.0, 0.02, alpha)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_veil)

func _arrive() -> void:
	var from := _arrive_from
	_arrive_from = Vector2.ZERO
	_make_veil(1.0)
	_camera.offset = -from * LEAN
	var tween := create_tween().set_parallel()
	tween.tween_property(_camera, "offset", Vector2.ZERO, ARRIVE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_veil, "color:a", 0.0, ARRIVE_TIME)
	tween.chain().tween_callback(_veil.get_parent().queue_free)

## เดินออกไปห้อง destination: ประตูเปิด อลิซเดินผ่าน แล้วจอมืดลง (เกมหยุดชั่วครู่ ไม่ให้เงาตรวจการจับตอนนี้)
func leave(destination: String) -> void:
	var name_ := destination.get_file().get_basename()
	var way: Vector2 = _ways.get(name_, Vector2.ZERO)
	var door: FarDoor = _doors.get(name_)
	if (way == Vector2.ZERO and door == null) or is_arriving():
		return
	var tree := get_tree()
	tree.current_scene.add_to_group("no_hud")
	tree.paused = true
	_make_veil(0.0)
	_camera.process_mode = Node.PROCESS_MODE_ALWAYS
	for hint: String in ["PromptLabel", "PromptGlint"]:  # ป้าย E ไม่ค้างตอนเดินออก
		var node := _camera.get_parent().get_node_or_null(hint) as CanvasItem
		if node: node.hide()
	var time := LEAVE_TIME
	if _steps.has(name_):
		time = _walk_out(name_, door)
	elif door or name_ in OPEN.get(get_parent().scene_file_path.get_file().get_basename(), []):
		time = _walk_in(name_, door)
	var tween := create_tween().set_parallel()
	if not _steps.has(name_):
		var lean := way if way != Vector2.ZERO else Vector2(0.89, -0.45)
		tween.tween_property(_camera, "offset", _camera.offset + lean * LEAN * 0.6, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(_veil, "color:a", 1.0, 0.3).set_delay(time - 0.3)
	await tween.finished
	tree.paused = false
	_arrive_from = way
	_came_from = get_parent().scene_file_path.get_file().get_basename()

func _start_walk(animation: String, left: bool) -> Node2D:
	var player := _camera.get_parent() as Node2D
	var sprite := player.get_node_or_null("Sprite") as AnimatedSprite2D
	if sprite:
		sprite.process_mode = Node.PROCESS_MODE_ALWAYS
		sprite.flip_h = left
		sprite.play(animation)
	return player

## ประตูหน้าห้อง: เดินไปตามทางเชื่อม ผ่านประตูปลายทาง (ภาพเท่านั้น ห้องกำลังจะเปลี่ยน) คืนเวลาที่ใช้
func _walk_out(other: String, door: FarDoor) -> float:
	var step: Vector2 = _steps[other]
	var player := _start_walk("walk_side", step.x < 0.0)
	var sill: Vector2 = DOORS[get_parent().scene_file_path.get_file().get_basename()][other]
	var walk := create_tween()
	walk.tween_property(player, "global_position", sill - step * 0.45, 0.18)
	walk.tween_callback(player.set.bind("z_index", 3))  # พ้นเสาประตูห้องนี้ แต่ยังอยู่หลังประตูปลายทาง
	if door == null:
		walk.tween_property(player, "global_position", sill + step * 0.9, 1.35 / PACE)
		return 0.18 + 1.35 / PACE
	door.swing(1.0, DOOR_TIME, 0.1)
	walk.tween_property(player, "global_position", sill + step * (PATH_TILES + 0.1), (PATH_TILES + 0.55) / PACE)
	walk.tween_callback(player.set.bind("z_index", 5))  # ข้ามธรณีแล้ว อยู่หน้ากรอบประตู
	walk.tween_property(player, "global_position", sill + step * (PATH_TILES + 1.0), 0.9 / PACE)
	return 0.18 + (PATH_TILES + 1.45) / PACE

## ประตูที่ผนังด้านหลัง: ประตูเปิดเข้าหาเรา อลิซเดินเข้าไปในความมืด ทางไปห้องหมากรุกปิดให้เห็นตรงนี้เลย
func _walk_in(other: String, door: FarDoor) -> float:
	var id := get_parent().scene_file_path.get_file().get_basename()
	var hub: bool = HUB_DOOR.get(id, {}).has(other)
	var sill: Vector2 = HUB_DOOR[id][other] if hub else DOORS[id][other]
	var way: Vector2 = _ways.get(other, Vector2(0.89, -0.45))
	var player := _start_walk("walk_up", false)
	if door:
		door.swing(1.0, DOOR_TIME)
	var walk := create_tween()
	walk.tween_interval(0.16)
	walk.tween_property(player, "global_position", sill - way * 6.0, 0.24)
	walk.tween_callback(player.set.bind("z_index", -8))  # หลังกรอบประตู หน้าช่องมืด
	walk.tween_property(player, "global_position", sill + way * 34.0, 0.24)
	walk.parallel().tween_property(player, "modulate", Color(0.08, 0.05, 0.14, 0.0), 0.24)
	if hub:
		walk.tween_callback(door.swing.bind(0.0, 0.3))
		return 1.05
	return 0.72

func is_arriving() -> bool:
	return is_instance_valid(_veil) and _veil.color.a > 0.5
