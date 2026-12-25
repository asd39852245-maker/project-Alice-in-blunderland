extends "res://scripts/room_base.gd"
## Controller for the South Arc's Memory Parlor.

const BACKGROUND_PATH := "res://assets/maps/memory_parlor_iso.png"
const PANDORA_BOX_PATH := "res://assets/props/parlor/pandora_box.png"
const PHOTO_PATH := "res://assets/props/parlor/scratched_photo.png"
const DRAWER_PATH := "res://assets/props/parlor/drawer_cabinet.png"
const MIRROR_PATH := "res://assets/props/parlor/return_mirror.png"
const TABLE_PATH := "res://assets/props/vacant/tea_table.png"
const RUG_PATH := "res://assets/props/vacant/rug.png"
const CLOCK_PATH := "res://assets/props/vacant/clock.png"
const CHAIR_LEFT_PATH := "res://assets/props/vacant/chair_left.png"
const CHAIR_RIGHT_PATH := "res://assets/props/vacant/chair_right.png"
const BATTLE_SCENE := "res://scenes/battle/battle.tscn"

const PORTAL_SHADER_CODE := """
shader_type canvas_item;
uniform float glow_strength = 0.22;
void fragment() {
	vec2 center = vec2(0.5, 0.48);
	vec2 delta = UV - center;
	float radius = length(delta * vec2(2.25, 0.95));
	float mask = 1.0 - smoothstep(0.34, 0.48, radius);
	float angle = TIME * 0.42 + (1.0 - clamp(radius, 0.0, 1.0)) * 0.75;
	vec2 rotated = vec2(cos(angle) * delta.x - sin(angle) * delta.y,
		sin(angle) * delta.x + cos(angle) * delta.y);
	vec2 swirl_uv = clamp(center + rotated + vec2(0.018 * sin(TIME + radius * 9.0), 0.0), vec2(0.0), vec2(1.0));
	vec4 frame = texture(TEXTURE, UV);
	vec4 portal = texture(TEXTURE, swirl_uv);
	float pulse = (0.5 + 0.5 * sin(TIME * 2.8)) * glow_strength * mask;
	COLOR = vec4(mix(frame.rgb, portal.rgb, mask) + vec3(0.28, 0.46, 0.72) * pulse * frame.a,
		frame.a);
}
"""

const SWIRL_SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float progress = 0.0;
void fragment() {
	vec2 center = SCREEN_UV - vec2(0.5);
	float radius = length(center);
	float falloff = 1.0 - smoothstep(0.0, 0.95, radius);
	float angle = progress * 12.0 * falloff;
	float cs = cos(angle);
	float sn = sin(angle);
	vec2 spun = vec2(cs * center.x - sn * center.y, sn * center.x + cs * center.y);
	float zoom = 1.0 + 0.13 * sin(progress * 3.14159265);
	vec2 sample_uv = spun / zoom + vec2(0.5);
	vec4 scene = texture(screen_texture, sample_uv);
	float flash = smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.58, 1.0, progress));
	vec3 flash_color = mix(vec3(0.64, 0.48, 0.82), vec3(0.96, 0.91, 1.0), progress);
	COLOR = vec4(mix(scene.rgb, flash_color, flash * 0.58), scene.a);
}
"""

var _busy := false
var _battle_started := false
var _portal_enabled := false
var _shadow_texture: Texture2D
var _particle_texture: Texture2D
var _box_glow: Tween

func _ready() -> void:
	var background := $Background as Sprite2D
	if background.texture == null and ResourceLoader.exists(BACKGROUND_PATH):
		background.texture = load(BACKGROUND_PATH) as Texture2D
	super._ready()
	_load_prop_textures()
	_anchor_world_sprites()
	_create_contact_shadows()
	if not GameState.has_flag("parlor_boss_done"):
		_start_box_glow()
	else:
		_box().modulate = BOX_DEAD
		_complete_south_arc()
		$Interactables/MemoryAltar.remove_from_group("interactable")
	_refresh_unlocks()
	if not GameState.has_flag("parlor_entered"):
		var entry := DialogueBox.get_entry("parlor_enter_first")
		DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
		await DialogueBox.finished
		GameState.set_flag("parlor_entered")

func _load_prop_textures() -> void:
	_set_optional_texture("WorldSort/Rug", RUG_PATH)
	_set_optional_texture("WorldSort/CenterTableAnchor/CenterTable", TABLE_PATH)
	_set_optional_texture("WorldSort/CenterTableAnchor/PandoraBox", PANDORA_BOX_PATH)
	_set_optional_texture("WorldSort/PhotoTableAnchor/PhotoTable", TABLE_PATH)
	_set_optional_texture("WorldSort/PhotoTableAnchor/ScratchedPhoto", PHOTO_PATH)
	_set_optional_texture("WorldSort/SupplyDrawer", DRAWER_PATH)
	_set_optional_texture("WorldSort/Clock", CLOCK_PATH)
	_set_optional_texture("WorldSort/ChairLeft", CHAIR_LEFT_PATH)
	_set_optional_texture("WorldSort/ChairRight", CHAIR_RIGHT_PATH)
	_set_optional_texture("WorldSort/ReturnMirror", MIRROR_PATH)

func _set_optional_texture(node_path: String, texture_path: String) -> void:
	var sprite := get_node_or_null(node_path) as Sprite2D
	if sprite and sprite.texture == null and ResourceLoader.exists(texture_path):
		sprite.texture = load(texture_path) as Texture2D

func _anchor_world_sprites() -> void:
	for node_path in [
		"WorldSort/CenterTableAnchor/CenterTable",
		"WorldSort/CenterTableAnchor/PandoraBox",
		"WorldSort/PhotoTableAnchor/PhotoTable",
		"WorldSort/PhotoTableAnchor/ScratchedPhoto",
		"WorldSort/SupplyDrawer",
		"WorldSort/Clock",
		"WorldSort/ChairLeft",
		"WorldSort/ChairRight",
		"WorldSort/ReturnMirror",
	]:
		var sprite := get_node_or_null(node_path) as Sprite2D
		if sprite and sprite.texture:
			sprite.centered = true
			sprite.offset = Vector2(0.0, -float(sprite.texture.get_height()) * 0.5)

func _create_contact_shadows() -> void:
	_shadow_texture = _make_radial_texture(Color(0.018, 0.008, 0.025, 0.40), Color(0.018, 0.008, 0.025, 0.0))
	_particle_texture = _make_radial_texture(Color(0.78, 0.84, 1.0, 0.9), Color(0.45, 0.63, 1.0, 0.0))
	# Furniture shadows are already painted into the isometric background; only separate sprites need one.
	for entry: Array in [
		["WorldSort/CenterTableAnchor/PandoraBox", Vector2(60, 16)],
		["WorldSort/PhotoTableAnchor/ScratchedPhoto", Vector2(40, 12)],
		["WorldSort/ReturnMirror", Vector2(76, 20)],
	]:
		var sprite := get_node_or_null(str(entry[0])) as Sprite2D
		if sprite:
			_add_shadow(sprite, entry[1])

func _start_box_glow() -> void:
	var box := $WorldSort/CenterTableAnchor/PandoraBox as Sprite2D
	_box_glow = create_tween().set_loops()
	_box_glow.tween_property(box, "modulate", Color(1.12, 0.92, 1.24, 1.0), 0.9).set_trans(Tween.TRANS_SINE)
	_box_glow.tween_property(box, "modulate", Color.WHITE, 0.9).set_trans(Tween.TRANS_SINE)

func _box() -> Sprite2D:
	return $WorldSort/CenterTableAnchor/PandoraBox as Sprite2D

## กล่องแพนโดราพังหลังชนะ: เพลงยังเล่นอยู่แล้วสปริงขาด แสงวาบ กล่องสั่นแล้วดับ (ระหว่างนี้อลิซขยับไม่ได้)
const BOX_DEAD := Color(0.66, 0.62, 0.74, 1.0)
const BOX_LIT := Color(1.5, 1.12, 1.85, 1.0)
const BOX_FLASH := Color(2.3, 1.9, 2.6, 1.0)
# จังหวะในไฟล์ box_stop.wav (วินาที): สปริงขาด, ชิ้นส่วนหล่น
const BOX_SNAP := 2.19
const BOX_DROP := 3.74

func _break_box(sfx: String) -> void:
	if _box_glow and _box_glow.is_running():
		_box_glow.kill()
	_freeze_player(true)
	# ให้ได้ยินแต่กล่อง: ปิดเพลงห้อง เมนู การเซฟ และพักป้ายภารกิจไว้ก่อน (เซฟตรงนี้แล้วบทเลือกหลังบอสจะหาย)
	add_to_group("no_hud")
	add_to_group("hold_toasts")
	AudioManager.stop_music(0.3)
	AudioManager.play_sfx(sfx)
	var box := _box()
	var rest := box.position
	var t := create_tween()
	# เพลงยังเล่น แสงยังเต้นเป็นปกติ
	for i in 2:
		t.tween_property(box, "modulate", BOX_LIT, BOX_SNAP * 0.25)
		t.tween_property(box, "modulate", Color.WHITE, BOX_SNAP * 0.25)
	# สปริงขาด: วาบแล้วสั่นแรง ก่อนจะอ่อนลงเรื่อย ๆ
	t.tween_property(box, "modulate", BOX_FLASH, 0.05)
	t.parallel().tween_property(box, "position", rest + Vector2(4.0, -3.0), 0.05)
	var shakes := 14
	var step := (BOX_DROP - BOX_SNAP - 0.05) / shakes
	for i in shakes:
		var left := 1.0 - (i + 1) / float(shakes)
		var side := -1.0 if i % 2 == 0 else 1.0
		var glow := BOX_DEAD.lerp(BOX_LIT, left) if i % 2 == 1 else BOX_DEAD
		t.tween_property(box, "position", rest + Vector2(4.0 * left * side, 0.0), step)
		t.parallel().tween_property(box, "modulate", glow, step)
	# ชิ้นส่วนหล่น: กระตุกครั้งสุดท้าย แล้วนิ่งสนิท
	t.tween_property(box, "position", rest + Vector2(0.0, 2.0), 0.04)
	t.tween_property(box, "position", rest, 0.12)
	t.tween_interval(1.0)
	await t.finished
	remove_from_group("no_hud")
	remove_from_group("hold_toasts")
	AudioManager.play_scene_music(scene_file_path, 1.6)
	_freeze_player(false)

func _freeze_player(on: bool) -> void:
	var alice := get_node_or_null("WorldSort/Player")
	if alice == null:
		return
	alice.velocity = Vector2.ZERO
	alice.set_physics_process(not on)
	alice.set_process_unhandled_input(not on)
	if on:
		alice.prompt_label.hide()

func _make_radial_texture(center_color: Color, edge_color: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	gradient.colors = PackedColorArray([
		center_color,
		center_color.lerp(edge_color, 0.6),
		edge_color,
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture

func _add_shadow(parent: Node2D, size: Vector2) -> void:
	var shadow := Sprite2D.new()
	shadow.name = "ContactShadow"
	shadow.texture = _shadow_texture
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow.scale = size / Vector2(128.0, 128.0)
	shadow.show_behind_parent = true
	shadow.position = Vector2.ZERO
	parent.add_child(shadow)

func _refresh_unlocks() -> void:
	var unlocked := GameState.has_flag("parlor_boss_done")
	var mirror := $WorldSort/ReturnMirror as Sprite2D
	var shortcut := get_node_or_null("Exits/Exit_ToCheckerShortcut") as Area2D
	if mirror:
		mirror.visible = unlocked
	if shortcut:
		shortcut.visible = unlocked
		shortcut.monitoring = unlocked
		if unlocked:  # ใช้กลุ่ม ไม่ใช้ monitorable: อลิซอาจยืนอยู่ตรงนั้นพอดีตอนเปิด
			shortcut.add_to_group("interactable")
		else:
			shortcut.remove_from_group("interactable")
	if unlocked:
		_enable_mirror_portal()

func _enable_mirror_portal() -> void:
	if _portal_enabled:
		return
	_portal_enabled = true
	var mirror := $WorldSort/ReturnMirror as Sprite2D
	var shader := Shader.new()
	shader.code = PORTAL_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = shader
	mirror.material = material
	var particles := CPUParticles2D.new()
	particles.name = "PortalLightParticles"
	particles.process_mode = Node.PROCESS_MODE_ALWAYS
	particles.position = Vector2(0, -82)
	particles.amount = 10
	particles.lifetime = 3.5
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(32, 58)
	particles.direction = Vector2(0, -1)
	particles.spread = 120.0
	particles.gravity = Vector2(0, -5)
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 8.0
	particles.scale_amount_min = 0.08
	particles.scale_amount_max = 0.18
	particles.texture = _particle_texture
	particles.z_index = 2
	mirror.add_child(particles)

func _append_opened_door(door_id: String) -> void:
	var saved: Variant = GameState.get_value("opened_doors", [])
	var opened: Array = saved.duplicate() if saved is Array else []
	var chosen := str(GameState.get_value("chosen_door", ""))
	if chosen != "" and chosen not in opened:
		opened.append(chosen)
	if door_id not in opened:
		opened.append(door_id)
	GameState.set_value("opened_doors", opened)

func _complete_south_arc() -> void:
	_append_opened_door("south")
	GameState.set_value("chosen_door", "")
	GameState.set_flag("south_arc_cleared")
	if not GameState.has_flag("parlor_reward_granted"):
		GameState.add_item("key")
		GameState.set_flag("parlor_reward_granted")
	_refresh_unlocks()
	$Interactables/MemoryAltar.remove_from_group("interactable")

func handle_action(action_id: String, _player: Node) -> void:
	if _busy:
		return
	if action_id == "supply":
		await _open_supply()
	elif action_id == "altar" and not GameState.has_flag("parlor_boss_done") and not _battle_started:
		_busy = true
		await _confront_altar()
		_busy = false

func _open_supply() -> void:
	_busy = true
	var entry := DialogueBox.get_entry("parlor_supply_drawer")
	var already_taken := GameState.has_flag("parlor_supply_taken")
	var lines: Array = entry.get("lines_after", []) if already_taken else entry.get("lines", [])
	if not already_taken:
		AudioManager.play_sfx("note_read")
	DialogueBox.start(str(entry.get("speaker", "")), lines, str(entry.get("portrait", "")))
	await DialogueBox.finished
	if not already_taken:
		GameState.set_value("hp", 80)
		GameState.set_value("mp", 12)
		# ลิ้นชักยาที่บ้าน: ยาแก้ปวด 2 แผง + ยาต้านเศร้า 1 กระปุก
		GameState.set_value("item_painkiller", int(GameState.get_value("item_painkiller", 0)) + 2)
		GameState.set_value("item_antidepressant", int(GameState.get_value("item_antidepressant", 0)) + 1)
		GameState.set_flag("parlor_supply_taken")
	_busy = false

func _confront_altar() -> void:
	if GameState.has_flag("parlor_boss_done") or _battle_started:
		return
	var all_clues := GameState.has_flag("parlor_saw_window") and GameState.has_flag("parlor_saw_photo") and GameState.has_flag("parlor_saw_clock")
	var encounter_id := "parlor_illusion"
	if all_clues:
		var exposed := DialogueBox.get_entry("parlor_altar_expose")
		await DialogueBox.play_blocks(exposed.get("blocks", []))
		encounter_id = "parlor_illusion_exposed"
	else:
		var tempt := DialogueBox.get_entry("parlor_altar_tempt")
		var choice: int = await DialogueBox.ask(str(tempt.get("speaker", "")), str(tempt.get("question", "")), tempt.get("options", ["เอื้อมมือไปแตะ", "ถอยออกมาก่อน"]))
		if choice != 0:
			return
		await DialogueBox.play_blocks(tempt.get("ambush_blocks", []))
	if GameState.has_flag("parlor_boss_done"):
		return
	_battle_started = true
	$Interactables/MemoryAltar.remove_from_group("interactable")
	get_tree().paused = true
	await _play_swirl_transition()
	var packed := load(BATTLE_SCENE) as PackedScene
	if packed == null:
		push_error("Memory Parlor battle scene is missing")
		get_tree().paused = false
		_battle_started = false
		$Interactables/MemoryAltar.add_to_group("interactable")
		return
	var battle := packed.instantiate()
	get_tree().current_scene.add_child(battle)
	battle.start(encounter_id)
	if battle.is_queued_for_deletion():
		get_tree().paused = false
		_battle_started = false
		$Interactables/MemoryAltar.add_to_group("interactable")
		return
	var won: bool = await battle.finished
	if won and GameState.has_flag("parlor_boss_done"):
		_complete_south_arc()
		var after: Array = DialogueBox.get_entry("parlor_boss_after").get("blocks", [])
		await DialogueBox.play_blocks(after.slice(0, 2), _on_parlor_effect)
		await _choose_side()
		if is_inside_tree():
			await DialogueBox.play_blocks(after.slice(2), _on_parlor_effect)

## เก็บคำที่เกรซเคยบอกพ่อแม่ไว้ หรือลบมันทิ้ง (มีผลกับฉากจบ ดู endings.gd)
func _choose_side() -> void:
	await DialogueBox.play_blocks(DialogueBox.get_entry("south_choice_before").get("blocks", []))
	var ask := DialogueBox.get_entry("south_choice")
	var pick := -1
	while pick < 0 and is_inside_tree():
		pick = await DialogueBox.ask(str(ask.get("speaker", "")), str(ask.get("question", "")), ask.get("options", []))
	if not is_inside_tree():
		return
	GameState.set_value("choice_south", "keep" if pick == 0 else "forget")
	GameState.set_flag("truth_south_lost", pick != 0)
	await DialogueBox.play_blocks(DialogueBox.get_entry("south_choice_keep" if pick == 0 else "south_choice_forget").get("blocks", []))

func _play_swirl_transition() -> void:
	var overlay := CanvasLayer.new()
	overlay.name = "ParlorSwirlTransition"
	overlay.layer = 120
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)
	var rect := ColorRect.new()
	rect.name = "SwirlScreen"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SWIRL_SHADER_CODE
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	overlay.add_child(rect)
	_add_glass_shards(overlay)
	AudioManager.play_sfx("illusion_crack")
	var camera := get_node_or_null("WorldSort/Player/Camera2D") as Camera2D
	var original_offset := camera.offset if camera else Vector2.ZERO
	var original_mode := camera.process_mode if camera else Node.PROCESS_MODE_INHERIT
	if camera:
		camera.process_mode = Node.PROCESS_MODE_ALWAYS
	var tween := overlay.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(func(progress: float) -> void: material.set_shader_parameter("progress", progress), 0.0, 1.0, 1.35)
	var shake := overlay.create_tween()
	shake.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if camera:
		for i in 12:
			shake.tween_property(camera, "offset", original_offset + Vector2(randf_range(-8, 8), randf_range(-6, 6)), 0.045)
		shake.tween_property(camera, "offset", original_offset, 0.08)
	await tween.finished
	if camera and is_instance_valid(camera):
		camera.offset = original_offset
		camera.process_mode = original_mode
	overlay.free()

func _add_glass_shards(parent: CanvasLayer) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var shard_tween := parent.create_tween()
	shard_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for i in 12:
		var shard := Polygon2D.new()
		shard.name = "GlassShard%d" % i
		shard.polygon = PackedVector2Array([Vector2(0, -5), Vector2(3, 4), Vector2(-2, 2)])
		shard.color = Color(0.82, 0.78, 1.0, randf_range(0.4, 0.85))
		var start := Vector2(randf_range(0.0, viewport_size.x), randf_range(0.0, viewport_size.y))
		shard.position = start
		shard.rotation = randf_range(0.0, TAU)
		parent.add_child(shard)
		shard_tween.parallel().tween_property(shard, "position", start + Vector2(randf_range(-95, 95), randf_range(-145, 145)), 1.2)
		shard_tween.parallel().tween_property(shard, "rotation", shard.rotation + randf_range(-3.0, 3.0), 1.2)
		shard_tween.parallel().tween_property(shard, "modulate:a", 0.0, 1.2)

func _on_parlor_effect(effect: String, data: Dictionary) -> void:
	if effect == "box_stop":
		await _break_box(str(data.get("sfx", "box_stop")))
