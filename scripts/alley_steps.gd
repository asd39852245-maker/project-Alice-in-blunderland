extends CanvasLayer
## คนที่เดินตามหลังในซอย: เดินเข้าหาแสงไฟไปเรื่อย ๆ จะปลอดภัย
## - ถอยห่างจากไฟเกิน TURN_ROOM = หันกลับ -> caught(true)
## - ยืนนิ่งนาน เขาเข้ามาใกล้ขึ้น ขอบจอแดงขึ้น จนถึงตัว -> caught(false)
## ข้อความกับขอบจอบอกทุกอย่าง เล่นได้โดยไม่ต้องได้ยินเสียง

signal caught(turned: bool)

const EDGE_SHADER := """
shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 uv = UV;
	float e = min(min(uv.x, 1.0 - uv.x), 1.0 - uv.y);
	COLOR = vec4(0.72, 0.08, 0.14, smoothstep(0.26, 0.0, e) * strength);
}
"""
const STEPS := preload("res://audio/sfx/hall_steps.wav")
const TURN_ROOM := 46.0
## ระยะเวลาที่ยืนนิ่งได้ (วินาที) และความเร็วเสียงเท้า ตามรอบที่ 1-3
const GAP: Array[float] = [0.0, 4.5, 3.0]
const PITCH: Array[float] = [1.0, 1.0, 1.3]

@export var player_path := NodePath("../WorldSort/Player")

var _on := false
var _lap := 1
var _goal := Vector2.ZERO
var _best := 0.0
var _gap := 0.0
var _clock := 0.0
var _caption_left := 0.0
var _edge: ShaderMaterial
var _label: Label
var _caption: Label
var _sound: AudioStreamPlayer

@onready var _player := get_node(player_path) as CharacterBody2D

func _ready() -> void:
	var rect := ColorRect.new()
	rect.name = "Edge"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge = ShaderMaterial.new()
	_edge.shader = Shader.new()
	_edge.shader.code = EDGE_SHADER
	rect.material = _edge
	add_child(rect)
	_label = _make_label("Label", Control.PRESET_CENTER_TOP, 24.0, Color(1.0, 0.82, 0.78))
	_caption = _make_label("Caption", Control.PRESET_CENTER_BOTTOM, -110.0, Color(0.95, 0.92, 1.0))
	_sound = AudioStreamPlayer.new()
	_sound.name = "Sound"
	_sound.stream = STEPS
	_sound.bus = "SFX"
	add_child(_sound)

func _make_label(label_name: String, preset: int, top: float, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.set_anchors_preset(preset)
	label.offset_left = -400.0
	label.offset_right = 400.0
	label.offset_top = top
	label.offset_bottom = top + 40.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.hide()
	add_child(label)
	return label

## ระยะถึงแสงไฟแบบพื้นเอียง (แนวตั้งนับสองเท่า)
func distance() -> float:
	var d := _player.global_position - _goal
	return Vector2(d.x, d.y * 2.0).length()

func begin(lap: int, goal: Vector2) -> void:
	_lap = clampi(lap, 1, GAP.size())
	_goal = goal
	_best = distance()
	_gap = GAP[_lap - 1]
	_on = _gap > 0.0
	if _on:
		_label.text = "มีคนเดินตามมา อย่าหัน เดินไปหาแสงไฟ"
		_label.show()

func stop() -> void:
	_on = false
	_label.hide()
	_sound.stop()
	_edge.set_shader_parameter("strength", 0.0)

func caption(text: String, seconds := 2.0) -> void:
	_caption.text = text
	_caption.show()
	_caption_left = seconds

func _process(delta: float) -> void:
	if _caption_left > 0.0:
		_caption_left -= delta
		if _caption_left <= 0.0:
			_caption.hide()
	if not _on or DialogueBox.active:
		return
	_clock += delta
	var most := GAP[_lap - 1]
	if _player.velocity.length() > 5.0:
		_gap = minf(most, _gap + delta * 0.7)
	else:
		_gap -= delta
	var near := clampf(1.0 - _gap / most, 0.0, 1.0)
	if not _sound.playing:
		_sound.play()
	_sound.pitch_scale = PITCH[_lap - 1]
	_sound.volume_db = lerpf(-14.0, 0.0, near) + (3.0 if _lap == 3 else 0.0)
	_edge.set_shader_parameter("strength", 0.16 + 0.62 * near + 0.08 * sin(_clock * (6.0 + 8.0 * near)))
	var now := distance()
	_best = minf(_best, now)
	if now > _best + TURN_ROOM:
		caught.emit(true)
	elif _gap <= 0.0:
		caught.emit(false)
