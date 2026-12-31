extends CharacterBody2D
## ตัวละครผู้เล่น (อลิซ) เดินแนว isometric
## - เดินลง/ขึ้น: ใช้ท่า down / up
## - เดินซ้าย/ขวา: ใช้ท่า side (ภาพต้นฉบับหันขวา ไปทางซ้ายจะกลับด้านภาพ)
## - หยุดเดิน: เปลี่ยนเป็นท่ายืนค้างทิศล่าสุด
## - ยืนใกล้ของที่โต้ตอบได้ จะมีป้ายปุ่ม E ลอยอยู่ที่ของชิ้นนั้น กด E เพื่อโต้ตอบ
##   จุดที่ป้ายชี้: เมธอด get_prompt_anchor() ของของชิ้นนั้น หรือ metadata "prompt_at" (ระยะจากจุดกลางของ Area2D)
##   metadata "prompt_under": ป้ายอยู่ใต้จุดนั้นและลูกศรชี้ขึ้น (ระยะลงมาจากจุด) ใช้กับขั้นบันไดทางออกด้านหน้าห้องและของเตี้ยบนพื้น
##   ที่จุดนั้นมีประกายทองเล็กๆ (_glint) ให้เห็นว่ากดกับของชิ้นไหน แม้ป้ายจะต้องหลบไปที่อื่น
## - ยืนด้านหน้าคนอื่นจนบังหน้าเขา อลิซจะโปร่งลงชั่วคราว ให้ยังเห็นว่าเป็นใคร (_see_through)
## - ระหว่างอ่านกล่องข้อความ ตัวละครจะหยุดเดิน
## ฮิตบล็อก กล้อง และสไปรต์ อยู่ในโหนดของฉาก แก้ในหน้า 2D ได้เลย

@export var speed := 160.0
@export var iso_squash := 0.5

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var interact_area: Area2D = $InteractArea
@onready var prompt_label: Label = $PromptLabel

var facing := "down"  # down / side / up
var _target: Area2D = null
var _footstep_distance := 0.0
var _prompt_home := Vector2.ZERO  # ตำแหน่งป้าย E ก่อนหลบขอบจอและกล่อง HUD
var _prompt_pointer := true  # ลูกศรใต้ป้าย ซ่อนเมื่อป้ายต้องหลบไปที่อื่น
var _prompt_clock := 0.0
var _prompt_below := false  # ป้ายอยู่ใต้จุดที่ชี้
var _prompt_pop := 0.0  # 0 ถึง 1 ตอนป้ายเด้งขึ้นมา
var _prompt_side := -1  # ช่องหลบที่ใช้อยู่ ไม่สลับข้างไปมาตอนเดิน
var _prompt_shift := Vector2.ZERO  # ระยะหลบบนจอตอนนี้ (ไหลไปหาที่ใหม่ ไม่กระโดด)
var _glint: Node2D
var _glint_tween: Tween
var _covering := false  # อลิซบังหน้าคนอื่นอยู่
var _boxes := {}  # กรอบภาพส่วนที่ไม่โปร่งใส จำไว้ตามท่า
var _glint_burst := 1.0  # 0 ถึง 1 วงแสงตอนกด E

const PROMPT_MARGIN := 6.0  # ระยะห่างจากขอบจอและกล่อง HUD (พิกเซลจอ)
const PROMPT_DEFAULT := Vector2(0, -56)
const PROMPT_TIP := 7.0  # ความสูงของลูกศรใต้ป้าย
const PROMPT_KEY := 17.0  # ขนาดปุ่ม E ในป้าย
const PROMPT_GOLD := Color(0.86, 0.69, 0.36)
const PROMPT_DARK := Color(0.07, 0.05, 0.11)
const PROMPT_GAP := 9.0  # ระยะจากปลายลูกศรถึงประกาย
const PROMPT_POP_TIME := 0.16
const PROMPT_KEEP := 30.0  # อยู่ช่องหลบเดิมต่อ ถ้าช่องใหม่ใกล้กว่าไม่ถึงเท่านี้ (พิกเซลจอ)
const BODY_RECT := Rect2(-10, -17, 20, 31)  # หัวถึงเท้าของตัวละครในเฟรม 64x64 วัดจากกลางเฟรม
const SEE_ALPHA := 0.4  # ความทึบของอลิซตอนบังหน้าคนอื่น
const SEE_ON := 0.1  # เริ่มโปร่งเมื่อบังหน้าเกินสัดส่วนนี้
const SEE_OFF := 0.03  # กลับมาทึบเมื่อบังน้อยกว่านี้ (ห่างจาก SEE_ON ไม่ให้กะพริบ)
const GLINT_GOLD := Color(1.0, 0.82, 0.45)

func _ready() -> void:
	process_priority = 1  # ทำงานหลังกล้องขยับ ป้ายจึงไม่ตามหลังหนึ่งเฟรม
	_style_prompt()
	prompt_label.hide()
	_make_glint()
	_ink_hands()

## ฆ่าเงาในโรงละครแล้ว สีดำติดมือไปทุกห้อง (โรงละครใส่ของตัวเองทับอีกที)
func _ink_hands() -> void:
	if GameState.get_value("choice_theatre", "") != "killed":
		return
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/swallow.gdshader")
	ink.set_shader_parameter("hands", 1.0)
	($Sprite as CanvasItem).material = ink

## ป้ายอยู่ในพิกัดห้อง (top_level) ไม่ติดหัวอลิซ และไม่มืดตามห้อง
func _style_prompt() -> void:
	prompt_label.top_level = true
	prompt_label.z_index = 100
	prompt_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	prompt_label.material = bright
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.05, 0.11, 0.92)
	box.border_color = PROMPT_GOLD
	box.set_border_width_all(1)
	box.set_corner_radius_all(7)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	box.shadow_size = 4
	box.content_margin_left = PROMPT_KEY + 14.0
	box.content_margin_right = 13.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	prompt_label.add_theme_stylebox_override("normal", box)
	prompt_label.add_theme_font_size_override("font_size", 13)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	prompt_label.add_theme_constant_override("outline_size", 0)
	prompt_label.draw.connect(_draw_prompt)

## วาดขอบใน ปุ่ม E และลูกศรบนป้าย
func _draw_prompt() -> void:
	var box := prompt_label.size
	var dim := Color(PROMPT_GOLD, 0.28)
	prompt_label.draw_line(Vector2(8, 3.5), Vector2(box.x - 8, 3.5), dim)
	prompt_label.draw_line(Vector2(8, box.y - 3.5), Vector2(box.x - 8, box.y - 3.5), dim)
	for x: float in [0.5, box.x - 0.5]:  # หมุดทองสองข้าง
		prompt_label.draw_colored_polygon(_diamond(Vector2(x, box.y / 2.0), 3.5), PROMPT_GOLD)
	var key := Rect2(8.0, roundf((box.y - PROMPT_KEY) / 2.0) - 1.0, PROMPT_KEY, PROMPT_KEY)
	_draw_cap(Rect2(key.position + Vector2(0, 3), key.size), Color(0.42, 0.29, 0.18))
	_draw_cap(key, Color(0.93, 0.84, 0.66))
	_draw_cap(Rect2(key.position + Vector2(1, 1), key.size - Vector2(2, 4)), Color(0.99, 0.94, 0.81))
	var font := prompt_label.get_theme_font("font")
	var letter := font.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var base := key.position.y - 0.5 + (PROMPT_KEY - letter.y) / 2.0 + font.get_ascent(13)
	prompt_label.draw_string(font, Vector2(key.get_center().x - letter.x / 2.0, base), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.13, 0.08, 0.16))
	if _prompt_pointer:
		var mid := box.x / 2.0
		var edge := 1.0 if _prompt_below else box.y - 1.0
		var point := -PROMPT_TIP if _prompt_below else box.y + PROMPT_TIP
		var tip := PackedVector2Array([Vector2(mid - 7, edge), Vector2(mid + 7, edge), Vector2(mid, point)])
		prompt_label.draw_colored_polygon(tip, PROMPT_DARK)
		prompt_label.draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), PROMPT_GOLD, 1.0)

## ปุ่มมุมมน (ตัดมุม 2 พิกเซล)
func _draw_cap(cap: Rect2, color: Color) -> void:
	prompt_label.draw_rect(cap.grow_individual(-2, 0, -2, 0), color)
	prompt_label.draw_rect(cap.grow_individual(0, -2, 0, -2), color)
	prompt_label.draw_rect(cap.grow(-1), color)

func _diamond(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])

## ประกายทองที่ของชิ้นที่กดได้ อยู่ในพิกัดห้องเหมือนป้าย
func _make_glint() -> void:
	_glint = Node2D.new()
	_glint.name = "PromptGlint"
	_glint.top_level = true
	_glint.z_index = 99
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glint.material = glow
	_glint.modulate.a = 0.0
	_glint.hide()
	_glint.draw.connect(_draw_glint)
	add_child(_glint)
	prompt_label.visibility_changed.connect(_fade_glint)

func _fade_glint() -> void:
	if not is_inside_tree():
		return
	if _glint_tween:
		_glint_tween.kill()
	_glint_tween = create_tween()
	if prompt_label.visible:
		_prompt_pop = 0.0
		_glint.show()
		_glint_tween.tween_property(_glint, "modulate:a", 1.0, 0.2)
	else:
		_glint_tween.tween_property(_glint, "modulate:a", 0.0, 0.25)
		_glint_tween.tween_callback(_glint.hide)

## ดาวสี่แฉกเต้นช้าๆ ละอองลอยขึ้น และวงแสงตอนกด E
func _draw_glint() -> void:
	var beat := 0.5 + 0.5 * sin(_prompt_clock * 3.2)
	for i in 5:
		_glint.draw_circle(Vector2.ZERO, 15.0 - i * 2.6 + beat * 2.0, Color(GLINT_GOLD, 0.045))
	var arm := 7.0 + beat * 3.0
	for turn: float in [0.0, PI / 2.0, PI, -PI / 2.0]:
		var out := Vector2.RIGHT.rotated(turn)
		var side := out.orthogonal() * 1.7
		_glint.draw_colored_polygon(PackedVector2Array([side, out * arm, -side]), Color(GLINT_GOLD, 0.75))
	_glint.draw_colored_polygon(_diamond(Vector2.ZERO, 2.6), Color(1.0, 0.96, 0.82))
	for i in 3:
		var life := fposmod(_prompt_clock * 0.45 + i / 3.0, 1.0)
		var at := Vector2(sin(i * 2.4 + _prompt_clock * 0.9) * (7.0 + i * 2.0), 6.0 - life * 22.0)
		_glint.draw_rect(Rect2(at.round(), Vector2(2, 2)), Color(GLINT_GOLD, 0.8 * sin(life * PI)))
	if _glint_burst < 1.0:
		_glint.draw_arc(Vector2.ZERO, 6.0 + 20.0 * _glint_burst, 0.0, TAU, 28, Color(GLINT_GOLD, 1.0 - _glint_burst), 2.0)

## จุดในห้องที่ลูกศรของป้ายชี้
func _prompt_anchor() -> Vector2:
	if not is_instance_valid(_target):
		return global_position + PROMPT_DEFAULT
	if _target.has_method("get_prompt_anchor"):
		return _target.call("get_prompt_anchor")
	var at: Vector2 = _target.get_meta("prompt_at", PROMPT_DEFAULT)
	return _target.global_position + at

func _physics_process(_delta: float) -> void:
	if DialogueBox.active:
		velocity = Vector2.ZERO
		move_and_slide()
		_footstep_distance = 0.0
		_update_animation(Vector2.ZERO)
		prompt_label.hide()
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector2(input.x, input.y * iso_squash) * speed
	move_and_slide()
	var moved := get_position_delta().length()
	if moved > 0.5:
		_footstep_distance += moved
		if _footstep_distance >= 30.0:
			_footstep_distance = 0.0
			AudioManager.play_sfx("footstep")
	else:
		_footstep_distance = 0.0
	_update_animation(input)
	_update_target()

func _process(delta: float) -> void:
	_prompt_clock += delta
	_glint_burst = minf(_glint_burst + delta / 0.25, 1.0)
	if prompt_label.visible:
		_prompt_pop = minf(_prompt_pop + delta / PROMPT_POP_TIME, 1.0)
		_keep_prompt_on_screen(delta)
	_clear_hud_over_glint(delta)
	_see_through(delta)
	if _glint.visible:
		_glint.queue_redraw()

## วางป้ายที่ของ แล้วเลื่อนเท่าที่จำเป็น ไม่ให้ตกขอบจอ หลบใต้กล่อง HUD (กลุ่ม hud_block) หรือทับตัวละครผู้เล่น
## ขนาดบนจอคงที่ทุกห้อง ไม่ขึ้นกับระยะซูมของกล้อง (ไม่ใส่ delta = ไปที่ใหม่ทันที)
func _keep_prompt_on_screen(delta := INF) -> void:
	var canvas := get_viewport().get_canvas_transform()
	var unit := Vector2.ONE / canvas.get_scale()
	prompt_label.scale = unit
	prompt_label.reset_size()
	var box_size := prompt_label.size * unit
	var away := (PROMPT_TIP + PROMPT_GAP) * unit.y
	var bob := Vector2(0, 2.0 * sin(_prompt_clock * 3.6) * unit.y)
	var anchor := _prompt_anchor()
	var under := float(_target.get_meta("prompt_under", 0.0)) if is_instance_valid(_target) else 0.0
	if under > 0.0: # ของเตี้ยบนพื้น: ป้ายอยู่ใต้เท้าเสมอ ไม่ทับตัวอลิซ
		under = maxf(under, global_position.y - anchor.y + 16.0)
	_glint.position = anchor
	_glint.scale = unit
	if _prompt_below != (under > 0.0):
		_prompt_below = under > 0.0
		prompt_label.queue_redraw()
	if _prompt_below:
		_prompt_home = anchor + Vector2(-box_size.x / 2.0, under + away - PROMPT_GAP * unit.y)
	else:
		_prompt_home = anchor - Vector2(box_size.x / 2.0, box_size.y + away)
	var home := (canvas * Rect2(_prompt_home, box_size)).grow(PROMPT_MARGIN)
	var screen := get_viewport_rect()
	var blocks: Array[Rect2] = []
	for node in get_tree().get_nodes_in_group("hud_block"):
		var box := node as Control
		if box and box.is_visible_in_tree():
			blocks.append(box.get_global_rect())
	var start := _fit(home, screen)
	var walls := blocks.duplicate()
	if sprite.is_visible_in_tree():
		walls.append(canvas * (sprite.global_transform * BODY_RECT))
	var best := _free_spot(start, home, screen, walls)
	if best.size == Vector2.ZERO: # จอแน่นจริงๆ: ยอมทับตัวละคร แต่ไม่หลบใต้กล่อง HUD
		best = _free_spot(start, home, screen, blocks)
	var shift := best.position - home.position if best.size != Vector2.ZERO else start.position - home.position
	if _prompt_pop <= 0.0 or delta == INF:
		_prompt_shift = shift
	else:
		_prompt_shift = _prompt_shift.lerp(shift, 1.0 - exp(-16.0 * delta))
		if _prompt_shift.distance_squared_to(shift) < 0.25:
			_prompt_shift = shift
	_prompt_home += bob if _prompt_below else -bob
	prompt_label.position = _prompt_home
	if not _prompt_shift.is_zero_approx():
		prompt_label.position += canvas.affine_inverse().basis_xform(_prompt_shift)
	# ลูกศรยังชี้ถูกที่ ถ้าป้ายแค่เลื่อนห่างออกไปในแนวตรงนิดเดียว
	var out := shift.y if _prompt_below else -shift.y
	var points := absf(shift.x) < 1.0 and out > -1.0 and out < 24.0
	if _prompt_pointer != points:
		_prompt_pointer = points
		prompt_label.queue_redraw()
	# เด้งขึ้นจากจุดที่ชี้
	prompt_label.modulate.a = _prompt_pop
	if _prompt_pop < 1.0:
		var grow := lerpf(0.7, 1.0, ease(_prompt_pop, 0.35))
		prompt_label.scale = unit * grow
		prompt_label.position += box_size * (1.0 - grow) * Vector2(0.5, 0.0 if _prompt_below else 1.0)

## ที่ว่างที่ใกล้ที่เดิมที่สุด: ที่เดิม หรือชิดซ้าย ขวา บน ใต้ ของกล่องแต่ละอัน (รวมมุม) คืน Rect2() ถ้าไม่มี
func _free_spot(start: Rect2, home: Rect2, screen: Rect2, walls: Array[Rect2]) -> Rect2:
	var free := func(spot: Rect2) -> bool: return not walls.any(func(b: Rect2) -> bool: return b.intersects(spot))
	if free.call(start):
		_prompt_side = -1
		return start
	var xs: Array[float] = [start.position.x]
	var ys: Array[float] = [start.position.y]
	for box in walls:
		xs.append_array([box.end.x, box.position.x - home.size.x])
		ys.append_array([box.position.y - home.size.y, box.end.y])
	var best := Rect2()
	var best_dist := INF
	var side := -1
	for i in xs.size() * ys.size():
		@warning_ignore("integer_division")
		var spot := _fit(Rect2(Vector2(xs[i % xs.size()], ys[i / xs.size()]), home.size), screen)
		var dist := spot.position.distance_to(home.position) - (PROMPT_KEEP if i == _prompt_side else 0.0)
		if dist < best_dist and free.call(spot):
			best = spot
			best_dist = dist
			side = i
	_prompt_side = side
	return best

## อลิซวาดทับหน้าคนอื่น: โปร่งลงทีละนิด พ้นแล้วกลับมาทึบ (ใช้ self_modulate จึงไม่ชนกับฉากที่ปรับ modulate)
## ตอนฉากคุมตัวอลิซเองและไม่มีใครพูด จะไม่เริ่มโปร่งใหม่ แต่ที่โปร่งอยู่ยังโปร่งต่อจนพ้น
func _see_through(delta: float) -> void:
	var limit := SEE_OFF if _covering else SEE_ON
	_covering = (_covering or is_physics_processing() or DialogueBox.active) and _most_covered_face() > limit
	sprite.self_modulate.a = move_toward(sprite.self_modulate.a, SEE_ALPHA if _covering else 1.0, delta * 4.0)
	for held in sprite.get_children(): # มีดกับหน้ากากในโรงละครจางตามตัว
		if held is CanvasItem:
			(held as CanvasItem).self_modulate.a = sprite.self_modulate.a

## สัดส่วนหน้าที่อลิซบังมากที่สุด (0 ถึง 1) นับเฉพาะคนที่อยู่หลังอลิซในห้องเดียวกัน
func _most_covered_face() -> float:
	if not sprite.is_visible_in_tree():
		return 0.0
	var own := sprite.global_transform * _body_box(sprite)
	var most := 0.0
	for other in get_parent().get_children():
		var body := other.get_node_or_null("Sprite") as Node2D
		if other == self or not other is Node2D or body == null or not body.is_visible_in_tree():
			continue
		if not (body is AnimatedSprite2D or other.has_node("FootShadow")): # ของตกแต่ง ไม่ใช่คน
			continue
		if (other as Node2D).global_position.y > global_position.y or (other as Node2D).modulate.a * body.modulate.a < 0.3:
			continue
		var box := _body_box(body)
		var face := body.global_transform * Rect2(box.position + box.size * Vector2(0.2, 0.0), box.size * Vector2(0.6, 0.6))
		if face.has_area():
			most = maxf(most, face.intersection(own).get_area() / face.get_area())
	return most

## กรอบของตัวละครในภาพ ไม่รวมที่ว่างรอบตัว
func _body_box(body: Node2D) -> Rect2:
	var still := body as Sprite2D
	var moving := body as AnimatedSprite2D
	var picture: Texture2D
	var key: Array
	if still:
		picture = still.texture
		key = [picture, still.hframes, still.vframes]
	elif moving and moving.sprite_frames and moving.sprite_frames.has_animation(moving.animation):
		picture = moving.sprite_frames.get_frame_texture(moving.animation, 0)
		key = [moving.sprite_frames, moving.animation]
	if picture == null:
		return Rect2()
	var cell := picture.get_size()
	if still:
		cell /= Vector2(still.hframes, still.vframes)
	if not _boxes.has(key):
		var image := picture.get_image()
		if image and image.is_compressed():
			image.decompress()
		_boxes[key] = Rect2(image.get_region(Rect2i(Vector2i.ZERO, Vector2i(cell))).get_used_rect()) if image else Rect2(Vector2.ZERO, cell)
	var box: Rect2 = _boxes[key]
	if body.get("flip_h"):
		box.position.x = cell.x - box.end.x
	box.position += body.get("offset")
	if body.get("centered"):
		box.position -= cell / 2.0
	return box

## กล่อง HUD ที่บังจุดกด E จะจางลงชั่วคราว ให้เห็นของชิ้นนั้น
func _clear_hud_over_glint(delta: float) -> void:
	var at := get_viewport().get_canvas_transform() * _glint.position
	for node in get_tree().get_nodes_in_group("hud_block"):
		var box := node as Control
		if box:
			var over := prompt_label.visible and box.get_global_rect().grow(8.0).has_point(at)
			box.modulate.a = move_toward(box.modulate.a, 0.25 if over else 1.0, delta * 5.0)

func _exit_tree() -> void:
	for node in get_tree().get_nodes_in_group("hud_block"):
		if node is Control:
			(node as Control).modulate.a = 1.0

func _fit(rect: Rect2, screen: Rect2) -> Rect2:
	var top_left := rect.position.min(screen.end - rect.size).max(screen.position)
	return Rect2(top_left, rect.size)

func _update_target() -> void:
	var best: Area2D = null
	var best_dist := INF
	for area in interact_area.get_overlapping_areas():
		if area.is_in_group("interactable") and area.has_method("interact"):
			var d := global_position.distance_squared_to(area.global_position)
			if d < best_dist:
				best_dist = d
				best = area
	_target = best
	var text := str(_target.get_prompt()) if _target else ""
	if text != "":
		prompt_label.text = text
		if not prompt_label.visible:
			prompt_label.show()
			_keep_prompt_on_screen()
	else:
		prompt_label.hide()

func _update_animation(input: Vector2) -> void:
	var moving := input.length() > 0.1
	if moving:
		if absf(input.x) >= absf(input.y):
			facing = "side"
			sprite.flip_h = input.x < 0.0
		elif input.y > 0.0:
			facing = "down"
			sprite.flip_h = false
		else:
			facing = "up"
			sprite.flip_h = false
	var anim := ("walk_" if moving else "stand_") + facing
	if sprite.animation != anim:
		sprite.play(anim)

func _unhandled_input(event: InputEvent) -> void:
	if DialogueBox.active:
		return
	if event.is_action_pressed("interact") and _target:
		_glint_burst = 0.0
		_target.interact(self)
