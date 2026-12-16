extends Node2D
## Patrolling school shadow for Chapter 2 Slice 1.
## Sight = red cone + a clear RayCast2D. Bell inspection violations skip the windup.
## Winning the patrol battle sets done_flag so the shadow never respawns.

signal state_changed(state: int)
signal alert_started
signal alert_cancelled
signal battle_started(encounter_id: String)
signal battle_finished(won: bool)

enum State { PATROL, TURN_PAUSE, ALERT, QUESTION, LUNGE, BATTLE, COOLDOWN, DONE }

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"

@export var encounter_id := "school_corridor_shadow"
@export var done_flag := "school_shadow_corridor_1_done"
@export var waypoints := PackedVector2Array([Vector2(260, 590), Vector2(980, 590)])
@export var speed := 65.0
@export var turn_pause := 1.2
@export var cone_range := 190.0
@export var cone_angle_deg := 55.0
@export var alert_time := 0.9
@export var question_time := 1.0
@export var lunge_time := 0.25
@export var player_path := NodePath("../Player")
@export var safe_zone_group := "safe_zone"
@export var spawn_path := NodePath("../Spawns/Spawn_Default")
@export var bell_path := NodePath("../SchoolBell")
@export var spawn_grace := 1.5
@export var grace_after_escape := 3.0
## Map sprite, feet at the node origin: "walk"/"idle" = front view (art faces left),
## optional "walk_side"/"idle_side" = side view (art faces right).
## Empty or missing = the old dark silhouette polygon.
@export var walk_frames: SpriteFrames = preload("res://enemy/school_shadow/shadow_walk_frames.tres")
@export var sprite_offset := Vector2(-38, -102)
@export var sprite_scale := 1.45

var _state: int = State.PATROL
var _waypoint := 0
var _pause_left := 0.0
var _alert_left := 0.0
var _question_left := 0.0
var _grace := 0.0
var _battle_started := false
## Horizontal facing (kept for older callers). Setting it points the cone left or right.
var _face := 1.0:
	set(value):
		_face = value
		_look = Vector2(signf(value) if value != 0.0 else 1.0, 0.0)
## Direction the sight cone points to; follows the walking direction on any axis.
var _look := Vector2.RIGHT
## True while the map sprite shows the side-walk frames (walking mostly left or right).
var _side_view := true
var _player: CharacterBody2D
var _sight: Area2D
var _ray: RayCast2D
var _body: CanvasItem
var _anim_sprite: AnimatedSprite2D
var _alert_label: Label
var _flash_tween: Tween

func _ready() -> void:
	if done_flag != "" and GameState.has_flag(done_flag):
		queue_free()
		return
	add_to_group("school_shadow")
	_player = get_node_or_null(player_path) as CharacterBody2D
	_grace = spawn_grace
	_build_visuals()
	_set_state(State.PATROL)

func _build_visuals() -> void:
	var head_y := -84.0
	if walk_frames != null and walk_frames.has_animation("walk") and walk_frames.get_frame_count("walk") > 0:
		_anim_sprite = AnimatedSprite2D.new()
		_anim_sprite.name = "Body"
		_anim_sprite.sprite_frames = walk_frames
		_anim_sprite.centered = false
		_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_anim_sprite.offset = sprite_offset
		_anim_sprite.scale = Vector2.ONE * sprite_scale
		_anim_sprite.play("idle" if walk_frames.has_animation("idle") else "walk")
		add_child(_anim_sprite)
		_body = _anim_sprite
		head_y = sprite_offset.y * sprite_scale
	else:
		var poly := Polygon2D.new()
		poly.name = "Body"
		poly.color = Color("#1a1422")
		poly.polygon = PackedVector2Array([
			Vector2(-22, -84), Vector2(22, -84), Vector2(30, -12),
			Vector2(18, 12), Vector2(-18, 12), Vector2(-30, -12),
		])
		add_child(poly)
		_body = poly

		var eyes := Polygon2D.new()
		eyes.name = "Eyes"
		eyes.color = Color(0.82, 0.86, 0.95, 0.9)
		eyes.polygon = PackedVector2Array([
			Vector2(-11, -66), Vector2(-3, -66), Vector2(-3, -62), Vector2(-11, -62),
			Vector2(3, -66), Vector2(11, -66), Vector2(11, -62), Vector2(3, -62),
		])
		add_child(eyes)

	_sight = Area2D.new()
	_sight.name = "SightCone"
	_sight.collision_layer = 0
	_sight.collision_mask = 1
	_sight.monitoring = true
	_sight.monitorable = false
	add_child(_sight)

	var half := tan(deg_to_rad(cone_angle_deg * 0.5)) * cone_range
	var cone := PackedVector2Array([
		Vector2(0, 0), Vector2(cone_range, -half), Vector2(cone_range, half),
	])
	var shape := CollisionPolygon2D.new()
	shape.name = "Shape"
	shape.polygon = cone
	_sight.add_child(shape)

	var visual := Polygon2D.new()
	visual.name = "Visual"
	visual.color = Color(0.85, 0.12, 0.18, 0.16)
	visual.polygon = cone
	visual.z_index = -1
	_sight.add_child(visual)

	_ray = RayCast2D.new()
	_ray.name = "Ray"
	_ray.enabled = true
	_ray.collision_mask = 3  # walls/props (1) + sight-only blockers (2)
	_ray.collide_with_areas = false
	_ray.hit_from_inside = false
	add_child(_ray)

	_alert_label = Label.new()
	_alert_label.name = "AlertLabel"
	_alert_label.text = "!"
	_alert_label.position = Vector2(-10, head_y - 48.0)
	_alert_label.add_theme_font_size_override("font_size", 34)
	_alert_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.26))
	_alert_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_alert_label.add_theme_constant_override("outline_size", 7)
	_alert_label.hide()
	add_child(_alert_label)

func _process(delta: float) -> void:
	if _sight == null:
		return
	var target_rotation := _look.angle()
	_sight.rotation = lerp_angle(_sight.rotation, target_rotation, 1.0 - exp(-12.0 * delta))
	_update_sprite()

## Walk while moving, stand still otherwise.
## Moving mostly left/right uses the side frames ("walk_side"/"idle_side", art faces right);
## moving mostly up/down uses the front frames ("walk"/"idle", art faces left). Both flip by facing.
func _update_sprite() -> void:
	if _anim_sprite == null:
		return
	var has_side := walk_frames.has_animation("walk_side")
	# Small dead band so a diagonal step does not flicker between the two views.
	if absf(_look.x) > absf(_look.y) * 1.2:
		_side_view = has_side
	elif absf(_look.y) > absf(_look.x) * 1.2:
		_side_view = false
	var moving := _state == State.PATROL or _state == State.LUNGE
	var want := ""
	if _side_view:
		want = "walk_side" if moving else "idle_side"
		if not walk_frames.has_animation(want):
			want = "walk_side"
		_anim_sprite.flip_h = _face < 0.0
	else:
		want = "walk" if moving else "idle"
		if not walk_frames.has_animation(want):
			want = "walk"
		_anim_sprite.flip_h = _face > 0.0
	if _anim_sprite.animation != want:
		_anim_sprite.play(want)

func _physics_process(delta: float) -> void:
	if _state == State.DONE or _state == State.BATTLE:
		return
	if _other_in_battle():
		# Another guard in this room is fighting Alice: freeze and forget her.
		if _state == State.ALERT or _state == State.QUESTION:
			_set_state(State.PATROL)
		_grace = maxf(_grace, grace_after_escape)
		return
	if DialogueBox.active:
		# Reading a board or picking up a piece must never be punished.
		if _state == State.ALERT or _state == State.LUNGE:
			_grace = maxf(_grace, 0.6)
			_set_state(State.PATROL)
		return
	if _grace > 0.0:
		_grace -= delta

	match _state:
		State.PATROL:
			_patrol(delta)
		State.TURN_PAUSE:
			# A turning shadow still watches: sight and bell catch work here too.
			if _try_detect():
				return
			_pause_left -= delta
			if _pause_left <= 0.0:
				_face_next_waypoint()
				_set_state(State.PATROL)
		State.ALERT:
			_alert_left -= delta
			if _can_see_player():
				if _alert_left <= 0.0:
					_begin_lunge()
			else:
				_set_state(State.QUESTION)
				_question_left = question_time
		State.QUESTION:
			# A bell violation still catches while the shadow is looking around.
			if _try_detect():
				return
			_question_left -= delta
			if _question_left <= 0.0:
				_set_state(State.PATROL)
		State.COOLDOWN:
			if _grace <= 0.0:
				_set_state(State.PATROL)

func _patrol(delta: float) -> void:
	if waypoints.size() < 2:
		return
	var target := waypoints[_waypoint]
	var to_target := target - global_position
	# Snap when this frame's step would reach or pass the waypoint (no overshoot jitter at low FPS).
	if to_target.length() <= maxf(2.0, speed * delta):
		global_position = target
		_waypoint = (_waypoint + 1) % waypoints.size()
		_pause_left = turn_pause
		_set_state(State.TURN_PAUSE)
		return
	var direction := to_target.normalized()
	global_position += direction * speed * delta
	if absf(direction.x) > 0.01:
		_face = signf(direction.x)
	_look = direction
	if _try_detect():
		return

## Turn toward the next waypoint when the pause ends, so the first walking frame already
## shows the new direction.
func _face_next_waypoint() -> void:
	if waypoints.size() < 2:
		return
	var to_next := waypoints[_waypoint] - global_position
	if to_next.length() < 0.5:
		return
	var direction := to_next.normalized()
	if absf(direction.x) > 0.01:
		_face = signf(direction.x)
	_look = direction

func _try_detect() -> bool:
	if _grace > 0.0 or _battle_started or DialogueBox.active or get_tree().paused:
		return false
	if _other_in_battle():
		return false
	if not is_instance_valid(_player):
		return false
	if _bell_violation():
		_begin_lunge()
		return true
	if _can_see_player():
		_begin_alert()
		return true
	return false

func _can_see_player() -> bool:
	if not is_instance_valid(_player) or _sight == null:
		return false
	if not _sight.overlaps_body(_player) or _inside_safe_zone():
		return false
	_ray.target_position = _ray.to_local(_player.global_position)
	_ray.force_raycast_update()
	if not _ray.is_colliding():
		return true
	return _ray.get_collider() == _player

func _bell_violation() -> bool:
	var bell := get_node_or_null(bell_path)
	if bell == null or not bell.has_method("is_inspecting") or not bell.is_inspecting():
		return false
	if not is_instance_valid(_player):
		return false
	if _player.velocity.length() <= 1.0:
		return false
	return not _inside_safe_zone()

func _inside_safe_zone() -> bool:
	for area in get_tree().get_nodes_in_group(safe_zone_group):
		if area is Area2D and area.overlaps_body(_player):
			return true
	return false

func _begin_alert() -> void:
	if _state == State.ALERT or _state == State.LUNGE or _state == State.BATTLE:
		return
	_set_state(State.ALERT)
	_alert_left = alert_time
	AudioManager.play_sfx("horror_reveal")
	alert_started.emit()
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_body.modulate = Color(1.55, 0.72, 0.72)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_body, "modulate", Color.WHITE, 0.35)

func _begin_lunge() -> void:
	if _state == State.LUNGE or _state == State.BATTLE:
		return
	_set_state(State.LUNGE)
	var target := _player.global_position if is_instance_valid(_player) else global_position
	var direction := (target - global_position).normalized()
	var tween := create_tween()
	tween.tween_property(self, "global_position", global_position + direction * 28.0, lunge_time)
	await tween.finished
	if not is_inside_tree():
		return
	# Something reset this guard while the lunge was in flight (another guard's fight began).
	if _state != State.LUNGE:
		return
	if DialogueBox.active or get_tree().paused:
		_grace = maxf(_grace, 0.6)
		_set_state(State.PATROL)
		return
	# Another guard's fight started (or just ended) while this lunge was frozen:
	# Alice is already back at the spawn with a head start, so this lunge is void.
	if _grace > 0.0 or _other_in_battle():
		_grace = maxf(_grace, 0.6)
		_set_state(State.PATROL)
		return
	_start_battle()

## True while another guard in the same room is already in a battle with Alice.
func _other_in_battle() -> bool:
	if not is_inside_tree():
		return false
	for other in get_tree().get_nodes_in_group("school_shadow"):
		if other != self and other.get("_battle_started") == true:
			return true
	return false

## After a fight ends, every other guard gives Alice the same head start.
func _grace_others() -> void:
	for other in get_tree().get_nodes_in_group("school_shadow"):
		if other != self and is_instance_valid(other):
			other._grace = maxf(other._grace, grace_after_escape)

func _start_battle() -> void:
	if _battle_started or encounter_id == "":
		return
	if _other_in_battle():
		_grace = maxf(_grace, grace_after_escape)
		_set_state(State.PATROL)
		return
	_battle_started = true
	_set_state(State.BATTLE)
	# The other guards drop their own alert/lunge: one catch = one battle.
	for other in get_tree().get_nodes_in_group("school_shadow"):
		if other != self and is_instance_valid(other) and other._state in [State.ALERT, State.QUESTION, State.LUNGE]:
			other._grace = maxf(other._grace, grace_after_escape)
			other._set_state(State.PATROL)
	if is_instance_valid(_player):
		_player.set_physics_process(false)

	var packed := load(BATTLE_SCENE) as PackedScene
	if packed == null:
		push_error("school_shadow: missing battle scene")
		_battle_started = false
		_grace = grace_after_escape
		_set_state(State.COOLDOWN)
		if is_instance_valid(_player):
			_player.set_physics_process(true)
		return

	var battle := packed.instantiate()
	get_tree().current_scene.add_child(battle)
	battle.start(encounter_id)
	battle_started.emit(encounter_id)
	var won: bool = await battle.finished
	if not is_inside_tree():
		return

	battle_finished.emit(won)
	_grace_others()
	if won:
		GameState.set_flag(done_flag)
		_set_state(State.DONE)
		if is_instance_valid(_player):
			_player.set_physics_process(true)
		await _fade_out_and_remove()
	else:
		if is_instance_valid(_player):
			_teleport_player_to_spawn()
			_player.set_physics_process(true)
		_grace = grace_after_escape
		_set_state(State.COOLDOWN)
	_battle_started = false

func _teleport_player_to_spawn() -> void:
	var marker := get_node_or_null(spawn_path) as Node2D
	if marker == null or not is_instance_valid(_player):
		return
	_player.global_position = marker.global_position
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.reset_smoothing()

func _fade_out_and_remove() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	await tween.finished
	if is_inside_tree():
		queue_free()

func _set_state(next_state: int) -> void:
	_state = next_state
	if next_state == State.DONE:
		remove_from_group("school_shadow")
	if _alert_label:
		match next_state:
			State.ALERT, State.LUNGE:
				_alert_label.text = "!"
				_alert_label.show()
			State.QUESTION:
				_alert_label.text = "?"
				_alert_label.show()
			_:
				_alert_label.hide()
	if _sight:
		_sight.visible = next_state != State.BATTLE and next_state != State.DONE
	state_changed.emit(next_state)
	if next_state == State.QUESTION:
		alert_cancelled.emit()
