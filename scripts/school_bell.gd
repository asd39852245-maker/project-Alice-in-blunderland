extends CanvasLayer
## Bell warning + inspection for the school patrol rooms.
## The bell only exposes is_inspecting(); the shadow decides whether a moving player is caught.
## Real in-world dialogue and battle cancel the phase. Any menu or confirm UI that
## owns the paused tree freezes it, and it resumes on close with a short catch grace.

signal warning_started
signal inspection_started
signal inspection_ended

## The ring loops while Alice must stand still; the last strike says that she may move again.
const RING_SOUND := preload("res://audio/sfx/school_bell_ring.wav")
const END_SOUND := preload("res://audio/sfx/school_bell_end.wav")

const EDGE_SHADER := """
shader_type canvas_item;
uniform vec4 edge_color : source_color = vec4(0.95, 0.80, 0.20, 1.0);
uniform float strength = 0.0;
void fragment() {
	vec2 uv = UV;
	float e = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float a = smoothstep(0.20, 0.0, e) * strength;
	COLOR = vec4(edge_color.rgb, a);
}
"""

@export var cycle_min := 18.0
@export var cycle_max := 22.0
@export var warn_seconds := 1.5
@export var inspect_seconds := 2.5
@export var reentry_grace := 0.3
@export var player_path := NodePath("../Player")
@export var ring_volume_db := -7.0
@export var warn_color := Color(0.95, 0.80, 0.20)
@export var inspect_color := Color(0.90, 0.18, 0.22)

enum Phase { IDLE, WARNING, INSPECTION }

var _phase: int = Phase.IDLE
var _phase_left := 0.0
var _countdown := 0.0
var _phase_clock := 0.0
var _menu_hold := false
var _reentry_left := 0.0
var _grace_used := false
var _edge: ColorRect
var _label: Label
var _material: ShaderMaterial
var _player: CharacterBody2D
var _ring: AudioStreamPlayer
var _ring_tween: Tween

func _ready() -> void:
	# Keep running while the battle pauses the tree so the warning border cannot
	# stay on screen over the battle UI.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = get_node_or_null(player_path) as CharacterBody2D
	_build_ui()
	# Own player, not the shared sound pool: the ring can pause with a menu and ends with the room.
	_ring = AudioStreamPlayer.new()
	_ring.name = "Ring"
	_ring.bus = "SFX"
	add_child(_ring)
	_schedule_next()

func _build_ui() -> void:
	_edge = ColorRect.new()
	_edge.name = "Edge"
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.color = Color.WHITE
	_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = EDGE_SHADER
	_material.shader = shader
	_edge.material = _material
	add_child(_edge)

	_label = Label.new()
	_label.name = "Label"
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_left = -330.0
	_label.offset_right = 330.0
	_label.offset_top = 24.0
	_label.offset_bottom = 58.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.72))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 7)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.hide()
	add_child(_label)
	_apply_edge(Phase.IDLE)

func _process(delta: float) -> void:
	if _battle_is_active():
		if _phase != Phase.IDLE:
			_cancel_phase()
		return
	if not _shadow_alive():
		# The patrol shadow is gone (won or removed): the bell stays silent.
		if _phase != Phase.IDLE:
			var was_inspecting := _phase == Phase.INSPECTION
			_phase = Phase.IDLE
			_label.hide()
			_apply_edge(Phase.IDLE)
			_ring_cut()
			if was_inspecting:
				inspection_ended.emit()
		return
	# A pause menu, save panel, or confirm opened from them owns the tree. While
	# paused, the phase stays frozen instead of being cancelled by the confirm's
	# DialogueBox. Freeze until that confirm has also closed.
	if get_tree().paused:
		_menu_hold = true
		_ring.stream_paused = true
		return
	if _menu_hold:
		if DialogueBox.active:
			return
		_menu_hold = false
		_ring.stream_paused = false
		# One re-entry grace per inspection: a player who keeps tapping the menu
		# open must not be able to refresh the no-catch window.
		if not _grace_used:
			_reentry_left = maxf(_reentry_left, reentry_grace)
			_grace_used = _phase == Phase.INSPECTION
	if _reentry_left > 0.0:
		_reentry_left = maxf(0.0, _reentry_left - delta)
	# Only real in-world dialogue cancels; menu confirm boxes are handled above.
	if DialogueBox.active:
		if _phase != Phase.IDLE:
			_cancel_phase()
		return
	match _phase:
		Phase.IDLE:
			_countdown -= delta
			if _countdown <= 0.0:
				_start_warning()
		Phase.WARNING:
			_phase_left -= delta
			_phase_clock += delta
			_apply_edge(Phase.WARNING)
			if _phase_left <= 0.0:
				_start_inspection()
		Phase.INSPECTION:
			_phase_left -= delta
			_phase_clock += delta
			_apply_edge(Phase.INSPECTION)
			if _phase_left <= 0.0:
				_end_inspection()

func _battle_is_active() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get_node_or_null("Battle") != null

func _shadow_alive() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	for node in get_tree().get_nodes_in_group("school_shadow"):
		if is_instance_valid(node) and node.is_inside_tree() and scene.is_ancestor_of(node):
			return true
	return false

func is_inspecting() -> bool:
	return _phase == Phase.INSPECTION and not _menu_hold and _reentry_left <= 0.0

## กริ่งยังไม่จบ รวมช่วงเปิดเมนูและช่วงผ่อนผันหลังปิดเมนู
func is_ringing() -> bool:
	return _phase != Phase.IDLE

func is_warning() -> bool:
	return _phase == Phase.WARNING

func force_warning() -> void:
	if not _shadow_alive() or _battle_is_active():
		return
	_start_warning()

func force_inspection() -> void:
	if not _shadow_alive() or _battle_is_active():
		return
	_start_inspection()

func _schedule_next() -> void:
	_countdown = randf_range(cycle_min, cycle_max)

func _start_warning() -> void:
	_phase = Phase.WARNING
	_phase_left = warn_seconds
	_phase_clock = 0.0
	_label.text = "เสียงกริ่งตรวจตรา — หยุดเดิน!"
	_label.show()
	_ring_play(RING_SOUND)
	warning_started.emit()

func _start_inspection() -> void:
	_grace_used = false
	_phase = Phase.INSPECTION
	_phase_left = inspect_seconds
	_phase_clock = 0.0
	_label.text = "ตรวจตรา! ห้ามขยับ"
	_label.show()
	if not _ring.playing or _ring.stream != RING_SOUND:
		_ring_play(RING_SOUND)
	inspection_started.emit()

func _end_inspection() -> void:
	_phase = Phase.IDLE
	_label.hide()
	_apply_edge(Phase.IDLE)
	_ring_play(END_SOUND)
	inspection_ended.emit()
	_schedule_next()

func _cancel_phase() -> void:
	var was_inspecting := _phase == Phase.INSPECTION
	_phase = Phase.IDLE
	_label.hide()
	_apply_edge(Phase.IDLE)
	_ring_cut()
	if was_inspecting:
		inspection_ended.emit()
	_schedule_next()

func _ring_play(sound: AudioStream) -> void:
	if _ring_tween and _ring_tween.is_valid():
		_ring_tween.kill()
	_ring.stream_paused = false
	_ring.stream = sound
	_ring.volume_db = ring_volume_db
	_ring.play()

## Battle, dialogue or no guard left: fade quickly, with no "safe" strike.
func _ring_cut() -> void:
	_ring.stream_paused = false
	if not _ring.playing:
		return
	if _ring_tween and _ring_tween.is_valid():
		_ring_tween.kill()
	_ring_tween = create_tween()
	_ring_tween.tween_property(_ring, "volume_db", -60.0, 0.15)
	_ring_tween.tween_callback(_ring.stop)

func _apply_edge(phase: int) -> void:
	if _material == null:
		return
	var kick := 0.0
	match phase:
		Phase.WARNING:
			kick = 0.22 + 0.18 * (0.5 + 0.5 * sin(_phase_clock * 10.0))
			_material.set_shader_parameter("edge_color", warn_color)
		Phase.INSPECTION:
			kick = 0.42 + 0.16 * (0.5 + 0.5 * sin(_phase_clock * 14.0))
			_material.set_shader_parameter("edge_color", inspect_color)
		_:
			kick = 0.0
	_material.set_shader_parameter("strength", kick)

func _exit_tree() -> void:
	# Never leave a red/yellow border on screen after a scene change.
	if _material:
		_material.set_shader_parameter("strength", 0.0)
