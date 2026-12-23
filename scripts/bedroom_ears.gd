extends CanvasLayer
## คนที่อยู่หลังประตู: เดินไปมา หยุดฟัง แล้วเดินต่อ (ใช้ในห้องนอน)
## - เสียงเท้าดัง = ขยับได้ / เสียงเท้าหยุด = เขากำลังฟัง ห้ามขยับ
## - ขยับหรือดันของตอนเขาฟัง จะส่งสัญญาณ noise (หนึ่งครั้งต่อการฟังหนึ่งรอบ)
## - listen_once() = เคาะประตูแล้วต้องยืนนิ่งครั้งเดียว (คืนแรก)
## - caption() = คำพูดหลังประตูที่ไม่หยุดเกม
## ทุกอย่างหยุดเองตอนเปิดเมนู เพราะโหนดนี้หยุดไปพร้อมเกม

signal noise
signal listening_changed(on: bool)

const EDGE_SHADER := """
shader_type canvas_item;
uniform vec4 edge_color : source_color = vec4(0.95, 0.80, 0.20, 1.0);
uniform float strength = 0.0;
void fragment() {
	vec2 uv = UV;
	float e = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	COLOR = vec4(edge_color.rgb, smoothstep(0.20, 0.0, e) * strength);
}
"""
const STEPS := preload("res://audio/sfx/hall_steps.wav")
const WARN_COLOR := Color(0.95, 0.80, 0.20)
const LISTEN_COLOR := Color(0.90, 0.18, 0.22)
const MOVE_SPEED := 5.0  # เร็วกว่านี้ถือว่าขยับ

enum Phase { OFF, CALM, WARN, LISTEN }

@export var player_path := NodePath("../WorldSort/Player")
@export var calm_min := 4.5
@export var calm_max := 7.0
@export var warn_seconds := 1.3
@export var listen_seconds := 2.6
@export var react_seconds := 0.35  ## เผื่อเวลาปล่อยปุ่มหลังเริ่มฟัง

var working := false  # กำลังดันของอยู่ (มีเสียง)

var _phase: int = Phase.OFF
var _left := 0.0
var _clock := 0.0
var _loop := false
var _noisy := false
var _caption_left := 0.0
var _edge: ShaderMaterial
var _label: Label
var _caption: Label
var _steps: AudioStreamPlayer

@onready var _player := get_node(player_path) as CharacterBody2D

func _ready() -> void:
	layer = 89
	var rect := ColorRect.new()
	rect.name = "Edge"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge = ShaderMaterial.new()
	_edge.shader = Shader.new()
	_edge.shader.code = EDGE_SHADER
	rect.material = _edge
	add_child(rect)
	_label = _make_label("Label", 20, Color(1.0, 0.93, 0.72))
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_left = -330.0
	_label.offset_right = 330.0
	_label.offset_top = 24.0
	_label.offset_bottom = 58.0
	_caption = _make_label("Caption", 20, Color(0.93, 0.9, 1.0))
	_caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.offset_left = -400.0
	_caption.offset_right = 400.0
	_caption.offset_top = -120.0
	_caption.offset_bottom = -60.0
	_steps = AudioStreamPlayer.new()
	_steps.name = "Steps"
	_steps.stream = STEPS
	_steps.bus = "SFX"
	_steps.volume_db = -4.0
	add_child(_steps)

func _make_label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.hide()
	add_child(label)
	return label

## เริ่มเดินไปมาหน้าห้องเรื่อย ๆ จนกว่าจะเรียก stop()
func start_loop() -> void:
	_loop = true
	_enter(Phase.CALM)

func stop() -> void:
	_loop = false
	working = false
	_enter(Phase.OFF)

func is_listening() -> bool:
	return _phase == Phase.LISTEN

func is_active() -> bool:
	return _phase != Phase.OFF

## ฟังครั้งเดียว: คืน true ถ้าผู้เล่นยืนนิ่งจนครบ
func listen_once(seconds: float) -> bool:
	_loop = false
	listen_seconds = seconds
	_enter(Phase.WARN)
	while _phase == Phase.WARN or _phase == Phase.LISTEN:
		await get_tree().process_frame
		if not is_inside_tree():
			return false
		if _noisy:
			_enter(Phase.OFF)
			return false
	return true

func caption(text: String, seconds := 2.6) -> void:
	_caption.text = text
	_caption.show()
	_caption_left = seconds

func caption_done() -> void:
	while _caption_left > 0.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return

func _process(delta: float) -> void:
	if _caption_left > 0.0:
		_caption_left -= delta
		if _caption_left <= 0.0:
			_caption.hide()
	if _phase == Phase.OFF:
		return
	if DialogueBox.active and _phase != Phase.LISTEN:  # กำลังอ่านบท ยังไม่เริ่มฟัง
		return
	_clock += delta
	_left -= delta
	match _phase:
		Phase.CALM:
			if not _steps.playing:
				_steps.play()
			if _left <= 0.0:
				_enter(Phase.WARN)
		Phase.WARN:
			_edge.set_shader_parameter("strength", 0.22 + 0.18 * (0.5 + 0.5 * sin(_clock * 10.0)))
			if _left <= 0.0:
				_enter(Phase.LISTEN)
		Phase.LISTEN:
			_edge.set_shader_parameter("strength", 0.42 + 0.16 * (0.5 + 0.5 * sin(_clock * 14.0)))
			if not _noisy and _clock > react_seconds and (working or _player.velocity.length() > MOVE_SPEED):
				_noisy = true
				noise.emit()
				if _phase != Phase.LISTEN:
					return
			if _left <= 0.0:
				_enter(Phase.CALM if _loop else Phase.OFF)

func _enter(phase: int) -> void:
	var was_listening := _phase == Phase.LISTEN
	_phase = phase
	_clock = 0.0
	match phase:
		Phase.CALM:
			_left = randf_range(calm_min, calm_max)
			_label.hide()
			_edge.set_shader_parameter("strength", 0.0)
			_steps.play()
		Phase.WARN:
			_noisy = false
			_left = warn_seconds
			_label.text = "เสียงเท้าหยุดหน้าประตู" if _loop else "มีคนอยู่หน้าประตู"
			_label.show()
			_edge.set_shader_parameter("edge_color", WARN_COLOR)
			_steps.stop()
		Phase.LISTEN:
			_left = listen_seconds
			_label.text = "เขากำลังฟัง ห้ามขยับ"
			_label.show()
			_edge.set_shader_parameter("edge_color", LISTEN_COLOR)
		_:
			_label.hide()
			_edge.set_shader_parameter("strength", 0.0)
			_steps.stop()
	if was_listening != (phase == Phase.LISTEN):
		listening_changed.emit(phase == Phase.LISTEN)
