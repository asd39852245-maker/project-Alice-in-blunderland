extends Node2D
## ประตูหนึ่งบานระหว่างห้อง เปิดปิดได้ (far_rooms.gd สร้างให้)
## - ประตูที่ผนังด้านหลังของห้อง: ตอนปิดอยู่ใช้ภาพห้องเดิม ตอนเปิดค่อยวาดช่องมืด กรอบ และบานประตูทับ
## - ประตูหน้าห้อง (gate): ภาพเดียวกับประตูในห้องถัดไป ตั้งอยู่ในช่องกำแพงเตี้ยของห้องนี้ เห็นตลอด
## - ภาพอยู่ใน assets/maps/far/door_*.png ชื่อคือ ห้องที่มีประตูบนผนัง_ห้องอีกฝั่ง พิกัดเป็นจุดในภาพห้องนั้น

const FOLDER := "res://assets/maps/far/"
const SEE_THROUGH := 0.4  # ตอนมีคนอยู่หลังประตูหน้าห้อง
const FAR_ANGLE := 1.85  # บานฝั่งไกล (เรเดียน)
const NEAR_ANGLE := 2.7  # บานฝั่งใกล้ เปิดแนบกำแพง ไม่บังช่องประตู
const ART := {
	"school_corridor_school_classroom": {"at": Vector2(156, 408), "leaves": [
		{"at": Vector2(160, 420), "hinge": "r", "quad": [Vector2(164, 469.3), Vector2(256, 425.1), Vector2(256, 605.1), Vector2(164, 649.3)]}]},
	"school_corridor_school_infirmary": {"at": Vector2(980, 312), "leaves": [
		{"at": Vector2(988, 324), "hinge": "l", "quad": [Vector2(992, 328.2), Vector2(1088, 374.2), Vector2(1088, 578.2), Vector2(992, 532.2)]}]},
	"school_infirmary_school_auditorium": {"at": Vector2(1080, 360), "leaves": [
		{"at": Vector2(1088, 372), "hinge": "l", "quad": [Vector2(1092, 376.2), Vector2(1172, 414.6), Vector2(1172, 622.6), Vector2(1092, 584.2)]},
		{"at": Vector2(1168, 408), "hinge": "r", "quad": [Vector2(1172, 414.6), Vector2(1252, 453), Vector2(1252, 661), Vector2(1172, 622.6)]}]},
	"school_courtyard_school_corridor": {"at": Vector2(136, 396), "leaves": [
		{"at": Vector2(140, 436), "hinge": "l", "quad": [Vector2(144, 474.9), Vector2(210, 443.2), Vector2(210, 633.2), Vector2(144, 664.9)]},
		{"at": Vector2(204, 408), "hinge": "r", "quad": [Vector2(210, 443.2), Vector2(276, 411.5), Vector2(276, 601.5), Vector2(210, 633.2)]}]},
	"kitchen_room_vacant_room": {"at": Vector2(148, 384), "leaves": [
		{"at": Vector2(160, 400), "hinge": "r", "quad": [Vector2(164, 445.3), Vector2(252, 403), Vector2(252, 575), Vector2(164, 617.3)]}]},
	"memory_parlor_kitchen_room": {"at": Vector2(132, 364), "leaves": [
		{"at": Vector2(144, 420), "hinge": "l", "quad": [Vector2(148, 457), Vector2(212, 426.2), Vector2(212, 658.2), Vector2(148, 689)]},
		{"at": Vector2(208, 392), "hinge": "r", "quad": [Vector2(212, 426.2), Vector2(276, 395.5), Vector2(276, 627.5), Vector2(212, 658.2)]}]},
	"school_entrance_school_corridor": {"at": Vector2(924, 288), "leaves": [
		{"at": Vector2(928, 296), "hinge": "l", "quad": [Vector2(934, 302.3), Vector2(1008, 337.8), Vector2(1008, 535.8), Vector2(934, 500.3)]},
		{"at": Vector2(1004, 332), "hinge": "r", "quad": [Vector2(1008, 337.8), Vector2(1082, 373.4), Vector2(1082, 571.4), Vector2(1008, 535.8)]}]},
	"vacant_room_checker_room": {"at": Vector2(972, 296), "leaves": [
		{"at": Vector2(980, 308), "hinge": "l", "quad": [Vector2(984, 312.3), Vector2(1104, 369.9), Vector2(1104, 593.9), Vector2(984, 536.3)]}]},
}
const ALWAYS := ["kitchen_room_vacant_room"]  # ในภาพห้องเป็นช่องเปิด ต้องวาดบานปิดทับเสมอ

var openness := 0.0:
	set(value):
		openness = value
		_pose()
var is_gate := false
var foot := Vector2.ZERO  # จุดกลางธรณีประตูหน้าห้อง
var player: Node2D
var _key := ""
var _hole: Polygon2D
var _frame: Array[Sprite2D] = []
var _leaves: Array[Dictionary] = []
var _tween: Tween
var _leaf_shapes: Array[PackedVector2Array] = []  ## รูปบานประตูจริง ใช้ดูว่าบังอลิซอยู่ไหม

static func known(key: String) -> bool:
	return ART.has(key)

## จุดกลางขอบล่างของประตู ในภาพห้องที่ประตูอยู่
static func sill(key: String) -> Vector2:
	var leaves: Array = ART[key]["leaves"]
	return ((leaves[0]["quad"][3] as Vector2) + (leaves[-1]["quad"][2] as Vector2)) * 0.5

## origin = มุมซ้ายบนของภาพห้องนี้ (ประตูผนังหลัง) หรือจุดกลางธรณีประตูหน้าห้อง (gate)  wall = ความเอียงของกำแพงเตี้ย  width = ช่องระหว่างเสา ประตูยืดหดให้พอดี
func setup(key: String, origin: Vector2, gate := false, wall := 0.0, width := 0.0) -> void:
	_key = key
	is_gate = gate
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var art: Dictionary = ART[key]
	var leaves: Array = art["leaves"]
	var left: Vector2 = leaves[0]["quad"][3]
	var right: Vector2 = leaves[-1]["quad"][2]
	if gate:
		foot = origin
		var base := sill(key)
		var fit := 1.0
		if width > 0.0:
			fit = width / (load(FOLDER + "door_%s.png" % key) as Texture2D).get_width()
		var skew_ := wall * fit - (right.y - left.y) / (right.x - left.x)
		transform = Transform2D(Vector2(fit, skew_), Vector2(0.0, 1.0), origin - Vector2(base.x * fit, base.y + skew_ * base.x))
	else:
		position = origin
		var points := PackedVector2Array([leaves[0]["quad"][0], leaves[-1]["quad"][1], right, left])
		_hole = Polygon2D.new()
		_hole.polygon = points
		_hole.vertex_colors = PackedColorArray([Color(0.02, 0.01, 0.04), Color(0.02, 0.01, 0.04), Color(0.13, 0.1, 0.21), Color(0.13, 0.1, 0.21)])
		_layer(_hole, -9)
	_frame.append(_picture("", art["at"], 4 if gate else -7))
	for i in leaves.size():
		var quad: Array = leaves[i]["quad"]
		_leaf_shapes.append(PackedVector2Array(quad))
		var right_hinge: bool = leaves[i]["hinge"] == "r"
		var hinge := [quad[1], quad[2]] if right_hinge else [quad[0], quad[3]]
		var free := [quad[0], quad[3]] if right_hinge else [quad[1], quad[2]]
		var across: Vector2 = free[1] - hinge[1]
		var on_left_wall := right.y < left.y
		var side := Polygon2D.new()
		var face := Polygon2D.new()
		face.texture = load(FOLDER + "door_%s_%d.png" % [key, i])
		var uv := PackedVector2Array()
		for corner: Vector2 in [hinge[0], free[0], free[1], hinge[1]]:
			uv.append(corner - (leaves[i]["at"] as Vector2))
		face.uv = uv
		var far_side := right_hinge == on_left_wall
		var level := (4 if far_side else 6) if gate else -7
		_layer(side, level)
		_layer(face, level)
		_leaves.append({"face": face, "side": side, "hinge": hinge, "across": across, "tilt": free[0] - hinge[0] - across,
			"toward": Vector2(absf(across.x) if on_left_wall else -absf(across.x), absf(across.y)), "angle": FAR_ANGLE if far_side else NEAR_ANGLE})
	_pose()

func _layer(node: CanvasItem, level: int) -> void:
	node.z_as_relative = false
	node.z_index = level
	add_child(node)

func _picture(part: String, at: Vector2, level: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(FOLDER + "door_%s%s.png" % [_key, "" if part == "" else "_" + part])
	sprite.centered = false
	sprite.position = at
	_layer(sprite, level)
	return sprite

func _pose() -> void:
	var moving := openness > 0.001
	if _hole:
		_hole.visible = moving
	for sprite in _frame:
		sprite.visible = moving or is_gate or _key in ALWAYS
	for leaf in _leaves:
		var angle: float = leaf["angle"] * openness
		var across: Vector2 = leaf["across"] * cos(angle) + leaf["toward"] * sin(angle)
		var thick: Vector2 = (leaf["toward"] * cos(angle) - leaf["across"] * sin(angle)) * 0.07
		var top: Vector2 = leaf["hinge"][0]
		var low: Vector2 = leaf["hinge"][1]
		var tilt: Vector2 = leaf["tilt"] * cos(angle)
		var face: Polygon2D = leaf["face"]
		var side: Polygon2D = leaf["side"]
		face.polygon = PackedVector2Array([top, top + across + tilt, low + across, low])
		face.color = Color.WHITE.darkened(0.38 * sin(minf(angle, PI * 0.5)))
		side.polygon = PackedVector2Array([top + across + tilt, top + across + tilt - thick, low + across - thick, low + across])
		side.color = Color(0.11, 0.07, 0.13)
		side.visible = moving
		face.visible = moving or is_gate or _key in ALWAYS

## เปิด (1) หรือปิด (0) ภายในเวลา time หลังรอ delay
func swing(to: float, time: float, delay := 0.0) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(maxf(delay, 0.001))
	if to > 0.5:
		_tween.tween_callback(AudioManager.play_sfx.bind("door_open", -5.0))
	_tween.tween_property(self, "openness", to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if to > 0.5 else Tween.EASE_IN)
	if to < 0.5:
		_tween.tween_callback(AudioManager.play_sfx.bind("door_thud", -9.0))

## ประตูหน้าห้องสูงกว่ากำแพงเตี้ย: จางลงเมื่ออลิซหรือเงาที่ไล่จับอยู่ข้างหลังพอดี
func _process(delta: float) -> void:
	if not is_gate:
		return
	var hidden_ := false
	if not get_tree().paused:
		hidden_ = player != null and _covers(player)
		for shadow: Node in get_tree().get_nodes_in_group("school_shadow"):
			hidden_ = hidden_ or (shadow is Node2D and (shadow as Node2D).is_visible_in_tree() and _covers(shadow))
	modulate.a = move_toward(modulate.a, SEE_THROUGH if hidden_ else 1.0, delta * 5.0)

func _covers(who: Node2D) -> bool:
	var here := get_global_transform().affine_inverse() * who.global_position
	var body := PackedVector2Array([here + Vector2(-22, -120), here + Vector2(22, -120), here + Vector2(22, 0), here + Vector2(-22, 0)])
	for shape in _leaf_shapes:
		if not Geometry2D.intersect_polygons(shape, body).is_empty():
			return true
	return false
