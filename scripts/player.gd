extends CharacterBody2D
## ตัวละครผู้เล่น (อลิซ) เดินแนว isometric
## - เดินลง/ขึ้น: ใช้ท่า down / up
## - เดินซ้าย/ขวา: ใช้ท่า side (ภาพต้นฉบับหันขวา ไปทางซ้ายจะกลับด้านภาพ)
## - หยุดเดิน: เปลี่ยนเป็นท่ายืนค้างทิศล่าสุด
## - ยืนใกล้ของที่โต้ตอบได้ จะมีป้ายปุ่ม E ลอยอยู่ที่ของชิ้นนั้น กด E เพื่อโต้ตอบ
##   จุดที่ป้ายชี้: เมธอด get_prompt_anchor() ของของชิ้นนั้น หรือ metadata "prompt_at" (ระยะจากจุดกลางของ Area2D)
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

const PROMPT_MARGIN := 6.0  # ระยะห่างจากขอบจอและกล่อง HUD (พิกเซลจอ)
const PROMPT_DEFAULT := Vector2(0, -56)
const PROMPT_TIP := 7.0  # ความสูงของลูกศรใต้ป้าย
const PROMPT_KEY := 17.0  # ขนาดปุ่ม E ในป้าย
const PROMPT_GOLD := Color(0.86, 0.69, 0.36)

func _ready() -> void:
	process_priority = 1  # ทำงานหลังกล้องขยับ ป้ายจึงไม่ตามหลังหนึ่งเฟรม
	_style_prompt()
	prompt_label.hide()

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
	box.set_corner_radius_all(6)
	box.content_margin_left = PROMPT_KEY + 12.0
	box.content_margin_right = 10.0
	box.content_margin_top = 3.0
	box.content_margin_bottom = 3.0
	prompt_label.add_theme_stylebox_override("normal", box)
	prompt_label.add_theme_font_size_override("font_size", 13)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	prompt_label.add_theme_constant_override("outline_size", 0)
	prompt_label.draw.connect(_draw_prompt)

## วาดปุ่ม E และลูกศรชี้ลงบนป้าย
func _draw_prompt() -> void:
	var box := prompt_label.size
	var key := Rect2(6.0, roundf((box.y - PROMPT_KEY) / 2.0), PROMPT_KEY, PROMPT_KEY)
	prompt_label.draw_rect(Rect2(key.position + Vector2(0, 2), key.size), Color(0.45, 0.33, 0.2))
	prompt_label.draw_rect(key, Color(0.97, 0.9, 0.74))
	var font := prompt_label.get_theme_font("font")
	var letter := font.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var base := key.position.y + (PROMPT_KEY - letter.y) / 2.0 + font.get_ascent(13)
	prompt_label.draw_string(font, Vector2(key.get_center().x - letter.x / 2.0, base), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.13, 0.08, 0.16))
	if _prompt_pointer:
		var mid := box.x / 2.0
		var tip := PackedVector2Array([Vector2(mid - 7, box.y - 1), Vector2(mid + 7, box.y - 1), Vector2(mid, box.y + PROMPT_TIP)])
		prompt_label.draw_colored_polygon(tip, Color(0.07, 0.05, 0.11))
		prompt_label.draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), PROMPT_GOLD, 1.0)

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
	if prompt_label.visible:
		_keep_prompt_on_screen()

## วางป้ายที่ของ แล้วเลื่อนเท่าที่จำเป็น ไม่ให้ตกขอบจอหรือหลบใต้กล่อง HUD (กลุ่ม hud_block)
## ขนาดบนจอคงที่ทุกห้อง ไม่ขึ้นกับระยะซูมของกล้อง
func _keep_prompt_on_screen() -> void:
	var canvas := get_viewport().get_canvas_transform()
	prompt_label.scale = Vector2.ONE / canvas.get_scale()
	prompt_label.reset_size()
	var box_size := prompt_label.size * prompt_label.scale
	var bob := 2.0 * sin(_prompt_clock * 3.6)
	_prompt_home = _prompt_anchor() - Vector2(box_size.x / 2.0, box_size.y + (PROMPT_TIP + bob) * prompt_label.scale.y)
	prompt_label.position = _prompt_home
	var home := (canvas * Rect2(_prompt_home, box_size)).grow(PROMPT_MARGIN)
	var screen := get_viewport_rect()
	var blocks: Array[Rect2] = []
	for node in get_tree().get_nodes_in_group("hud_block"):
		var box := node as Control
		if box and box.is_visible_in_tree():
			blocks.append(box.get_global_rect())
	# จุดที่ลองวาง: ที่เดิม และชิดข้าง/ใต้กล่องแต่ละอัน แล้วเลือกที่ว่างที่ใกล้ที่เดิมที่สุด
	var start := _fit(home, screen)
	var spots: Array[Rect2] = [start]
	for box in blocks:
		spots.append(_fit(Rect2(Vector2(box.end.x, start.position.y), home.size), screen))
		spots.append(_fit(Rect2(Vector2(box.position.x - home.size.x, start.position.y), home.size), screen))
		spots.append(_fit(Rect2(Vector2(start.position.x, box.end.y), home.size), screen))
	var best := start
	var best_dist := INF
	for spot in spots:
		var dist := spot.position.distance_squared_to(home.position)
		if dist < best_dist and not blocks.any(func(b: Rect2) -> bool: return b.intersects(spot)):
			best = spot
			best_dist = dist
	var shift := best.position - home.position
	if not shift.is_zero_approx():
		prompt_label.position = _prompt_home + canvas.affine_inverse().basis_xform(shift)
	if _prompt_pointer != shift.is_zero_approx():
		_prompt_pointer = shift.is_zero_approx()
		prompt_label.queue_redraw()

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
		_target.interact(self)
