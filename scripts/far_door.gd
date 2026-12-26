extends Node2D
## ประตูหนึ่งบานระหว่างห้อง เปิดปิดได้ (far_rooms.gd สร้างให้)
## - ประตูที่ผนังด้านหลังของห้อง: ตอนปิดอยู่ใช้ภาพห้องเดิม ตอนเปิดค่อยวาดช่องมืด กรอบ และบานประตูทับ
## - ประตูปลายทางเดินหิน (gate): ภาพเดียวกับประตูในห้องถัดไป วางไว้ตรงแนวกำแพงเตี้ย เห็นตลอด
## - ภาพอยู่ใน assets/maps/far/door_*.png ชื่อคือ ห้องที่มีประตูบนผนัง_ห้องอีกฝั่ง พิกัดเป็นจุดในภาพห้องนั้น

const FOLDER := "res://assets/maps/far/"
const GATE_TINT := Color(0.84, 0.82, 0.94)  # อยู่ไกลออกไปในความมืด
const GATE_LIFT := {"school_courtyard_school_corridor": 1.45, "school_entrance_school_corridor": 1.45, "school_corridor_school_classroom": 1.4, "school_infirmary_school_auditorium": 1.25}  # ภาพเดิมมืดมาก ยกให้พอเห็นเป็นประตู
const SEE_THROUGH := 0.4  # ตอนอลิซยืนอยู่หลังประตูปลายทาง
const FAR_ANGLE := 1.85  # บานฝั่งไกล (เรเดียน)
const NEAR_ANGLE := 2.7  # บานฝั่งใกล้ เปิดแนบกำแพง ไม่บังช่องประตู
const ART := {
	"school_corridor_school_classroom": {"at": Vector2(160, 373), "leaves": [
		{"at": Vector2(172, 396), "hinge": "r", "quad": [Vector2(173, 434), Vector2(249, 397), Vector2(249, 588), Vector2(173, 624)]}]},
	"school_corridor_school_infirmary": {"at": Vector2(987, 283), "leaves": [
		{"at": Vector2(1003, 307), "hinge": "r", "quad": [Vector2(1004, 308), Vector2(1075, 342), Vector2(1075, 528), Vector2(1004, 496)]}], "fill": Vector2(989, 460)},
	"school_infirmary_school_auditorium": {"at": Vector2(1087, 301), "leaves": [
		{"at": Vector2(1117, 369), "hinge": "l", "quad": [Vector2(1118, 370), Vector2(1187, 402), Vector2(1187, 597), Vector2(1118, 564)]},
		{"at": Vector2(1186, 401), "hinge": "r", "quad": [Vector2(1187, 402), Vector2(1253, 430), Vector2(1253, 630), Vector2(1187, 597)]}]},
	"school_courtyard_school_corridor": {"at": Vector2(136, 280), "leaves": [
		{"at": Vector2(147, 356), "hinge": "l", "quad": [Vector2(148, 382), Vector2(214.5, 357), Vector2(214.5, 541), Vector2(148, 565)]},
		{"at": Vector2(213, 332), "hinge": "r", "quad": [Vector2(214.5, 357), Vector2(280, 333), Vector2(280, 518), Vector2(214.5, 541)]}]},
	"kitchen_room_vacant_room": {"at": Vector2(161, 327), "leaves": [
		{"at": Vector2(192, 375), "hinge": "r", "quad": [Vector2(193, 411), Vector2(274.5, 376), Vector2(274.5, 553), Vector2(193, 590)]}]},
	"memory_parlor_kitchen_room": {"at": Vector2(130, 324), "leaves": [
		{"at": Vector2(162, 417), "hinge": "l", "quad": [Vector2(163, 444), Vector2(218.5, 418), Vector2(218.5, 625), Vector2(163, 652)]},
		{"at": Vector2(217, 390), "hinge": "r", "quad": [Vector2(218.5, 418), Vector2(275.5, 391), Vector2(275.5, 600), Vector2(218.5, 625)]}]},
	"school_entrance_school_corridor": {"at": Vector2(915, 294), "leaves": [
		{"at": Vector2(953, 326), "hinge": "l", "quad": [Vector2(954.5, 327), Vector2(1011, 354), Vector2(1011, 522), Vector2(954.5, 495)]},
		{"at": Vector2(1010, 353), "hinge": "r", "quad": [Vector2(1011, 354), Vector2(1068, 384), Vector2(1068, 550), Vector2(1011, 522)]}], "patch": Vector2(872, 300)},
	"vacant_room_checker_room": {"at": Vector2(956, 261), "leaves": [
		{"at": Vector2(1001, 330), "hinge": "r", "quad": [Vector2(1002, 331), Vector2(1093.5, 371), Vector2(1093.5, 577), Vector2(1002, 535)]}]},
}
const ALWAYS := ["kitchen_room_vacant_room", "school_entrance_school_corridor"]  # ในภาพห้องเป็นช่องเปิดค้าง ต้องวาดบานปิดทับเสมอ

var openness := 0.0:
	set(value):
		openness = value
		_pose()
var is_gate := false
var player: Node2D
var _key := ""
var _hole: Polygon2D
var _frame: Array[Sprite2D] = []
var _leaves: Array[Dictionary] = []
var _tween: Tween
var _box := Rect2()

static func known(key: String) -> bool:
	return ART.has(key)

## จุดกลางขอบล่างของประตู ในภาพห้องที่ประตูอยู่
static func sill(key: String) -> Vector2:
	var leaves: Array = ART[key]["leaves"]
	return ((leaves[0]["quad"][3] as Vector2) + (leaves[-1]["quad"][2] as Vector2)) * 0.5

## origin = มุมซ้ายบนของภาพห้องนี้ (ประตูผนังหลัง) หรือจุดปลายทางเดินหิน (gate)  wall = ความเอียงของกำแพงเตี้ย
func setup(key: String, origin: Vector2, gate := false, wall := 0.0) -> void:
	_key = key
	is_gate = gate
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var art: Dictionary = ART[key]
	var leaves: Array = art["leaves"]
	var left: Vector2 = leaves[0]["quad"][3]
	var right: Vector2 = leaves[-1]["quad"][2]
	if gate:
		var base := sill(key)
		var skew_ := wall - (right.y - left.y) / (right.x - left.x)
		transform = Transform2D(Vector2(1.0, skew_), Vector2(0.0, 1.0), origin - Vector2(base.x, base.y + skew_ * base.x))
		modulate = GATE_TINT * float(GATE_LIFT.get(key, 1.0))
		modulate.a = 1.0
	else:
		position = origin
		var points := PackedVector2Array([leaves[0]["quad"][0], leaves[-1]["quad"][1], right, left])
		_hole = Polygon2D.new()
		_hole.polygon = points
		_hole.vertex_colors = PackedColorArray([Color(0.02, 0.01, 0.04), Color(0.02, 0.01, 0.04), Color(0.13, 0.1, 0.21), Color(0.13, 0.1, 0.21)])
		_layer(_hole, -9)
	if art.has("patch") and not gate:
		_picture("patch", art["patch"], -9)
	_frame.append(_picture("", art["at"], 4 if gate else -7))
	if gate and art.has("fill"):
		_frame.append(_picture("fill", art["fill"], 4))
	_box = Rect2(art["at"], _frame[0].texture.get_size())
	for i in leaves.size():
		var quad: Array = leaves[i]["quad"]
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

## ประตูปลายทางสูงกว่ากำแพงเตี้ย: จางลงเมื่ออลิซอยู่ข้างหลังพอดี
func _process(delta: float) -> void:
	if not is_gate:
		return
	var hidden_ := false
	if player and not get_tree().paused:
		var here := get_global_transform().affine_inverse() * player.global_position
		hidden_ = _box.grow(12.0).intersects(Rect2(here.x - 22.0, here.y - 120.0, 44.0, 120.0))
	modulate.a = move_toward(modulate.a, SEE_THROUGH if hidden_ else 1.0, delta * 5.0)
