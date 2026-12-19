extends CharacterBody2D
## ตัวละครผู้เล่น (อลิซ) เดินแนว isometric
## - เดินลง/ขึ้น: ใช้ท่า down / up
## - เดินซ้าย/ขวา: ใช้ท่า side (ภาพต้นฉบับหันขวา ไปทางซ้ายจะกลับด้านภาพ)
## - หยุดเดิน: เปลี่ยนเป็นท่ายืนค้างทิศล่าสุด
## - ยืนใกล้ของที่โต้ตอบได้ จะมีข้อความ [E] ขึ้นเหนือหัว กด E เพื่อโต้ตอบ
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
var _prompt_home := Vector2.ZERO  # ตำแหน่งป้าย [E] ที่ตั้งไว้ในฉาก

const PROMPT_MARGIN := 6.0  # ระยะห่างจากขอบจอและกล่อง HUD (พิกเซลจอ)

func _ready() -> void:
	process_priority = 1  # ทำงานหลังกล้องขยับ ป้ายจึงไม่ตามหลังหนึ่งเฟรม
	_prompt_home = prompt_label.position
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 12)
	prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	prompt_label.add_theme_constant_override("outline_size", 4)
	prompt_label.hide()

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

func _process(_delta: float) -> void:
	if prompt_label.visible:
		_keep_prompt_on_screen()

## เลื่อนป้าย [E] เท่าที่จำเป็น ไม่ให้ตกขอบจอหรือหลบใต้กล่อง HUD (กลุ่ม hud_block)
func _keep_prompt_on_screen() -> void:
	prompt_label.position = _prompt_home
	var to_screen := prompt_label.get_global_transform_with_canvas()
	var text_size := prompt_label.get_minimum_size()
	var text_pos := Vector2((prompt_label.size.x - text_size.x) / 2.0, 0.0)
	var home := (to_screen * Rect2(text_pos, text_size)).grow(PROMPT_MARGIN)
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
		prompt_label.position = _prompt_home + get_global_transform_with_canvas().affine_inverse().basis_xform(shift)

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
	if _target:
		prompt_label.text = "[E] " + _target.get_prompt()
		prompt_label.show()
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
