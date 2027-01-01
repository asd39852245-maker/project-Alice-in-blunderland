extends Area2D
## กระต่าย "The boy" ในห้องว่าง (vacant_room)
## - โผล่มาเฉพาะเมื่อมี flag ที่ต้องการ (อ่านโน้ตแล้ว) และยังไม่เคยคุยกัน
## - กด E คุย: เล่นบทพูดจาก res://data/dialogues.json ตาม Dialogue Id
##   บทพูดแบ่งเป็นช่วง ๆ ("blocks") แต่ละช่วงมีชื่อผู้พูดและรูปของตัวเอง
## - คุยจบ: เดินไปตามจุด Exit Path (พิกัดในห้อง) จนถึงประตู แล้วหายไป
##   จากนั้นเล่นบทพูดช่วง "after_exit" (ถ้ามี) แล้วค่อยตั้ง flag (เซฟกลางทางแล้วโหลด จะได้คุยใหม่ตั้งแต่ต้น)
## - ระหว่างคุยจนจบช่วง after_exit ประตูในห้องจะกดไม่ได้ อลิซจึงออกไปก่อนบทพูดจบไม่ได้
## - ช่วงที่มี "pose" (เช่น "look_watch") จะเล่นท่านั้นพร้อมบทพูด แล้วรอให้เล่นจบก่อนไปต่อ
## โหนดลูกที่ต้องมี: Sprite (AnimatedSprite2D ท่า rabbit_pl_stand / walk_down / walk_left / walk_right), Body (StaticBody2D กันเดินทะลุ)

@export var dialogue_id := "the_boy_meet"
@export var required_flag := "read_note"
@export var done_flag := "met_the_boy"
@export var exit_path := PackedVector2Array()
@export var walk_speed := 120.0
@export var player_path := NodePath("../Player")

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var body: StaticBody2D = $Body

var _player: Node2D
var _busy := false

func _ready() -> void:
	if (required_flag != "" and not GameState.has_flag(required_flag)) or GameState.has_flag(done_flag):
		queue_free()
		return
	_player = get_node_or_null(player_path) as Node2D
	sprite.play("rabbit_pl_stand")

func _process(_delta: float) -> void:
	# วาดทับอลิซเมื่ออลิซอยู่ข้างหลัง (เท้าอลิซสูงกว่าเท้ากระต่าย)
	if _player:
		sprite.z_index = 1 if _player.global_position.y < global_position.y else -1

func get_prompt() -> String:
	return str(DialogueBox.get_entry(dialogue_id).get("prompt", "คุย"))

func interact(_by: Node) -> void:
	if _busy:
		return
	_busy = true
	remove_from_group("interactable")
	var paused_exits := get_tree().get_nodes_in_group("interactable")
	for node in paused_exits:
		node.remove_from_group("interactable")
	# ห้ามออโต้เซฟจนกว่าจะเดินออกและพูดช่วง after_exit จบ (หลุดกลุ่มเองตอน queue_free)
	add_to_group(SaveManager.NO_AUTOSAVE_GROUP)
	var entry := DialogueBox.get_entry(dialogue_id)
	await _play_blocks(entry.get("blocks", []))
	await _walk_out()
	await _play_blocks(entry.get("after_exit", []))
	GameState.set_flag(done_flag)
	for node in paused_exits:
		if is_instance_valid(node):
			node.add_to_group("interactable")
	queue_free()

func _play_blocks(blocks: Array) -> void:
	for block in blocks:
		var pose := str(block.get("pose", ""))
		if pose != "" and sprite.sprite_frames.has_animation(pose):
			sprite.play(pose)
		else:
			pose = ""
		DialogueBox.start(str(block.get("speaker", "")), block.get("lines", []), str(block.get("portrait", "")))
		await DialogueBox.finished
		# กดข้ามบทเร็วก็ยังเห็นท่าจนจบ (ท่าที่วนซ้ำไม่ต้องรอ)
		if pose != "" and sprite.is_playing() and not sprite.sprite_frames.get_animation_loop(pose):
			await sprite.animation_finished

func _walk_out() -> void:
	for shape in body.get_children():
		if shape is CollisionShape2D or shape is CollisionPolygon2D:
			shape.set_deferred("disabled", true)
	# ประตูหน้าห้องเปิดให้ แล้วเดินข้ามธรณีไปยืนบนขั้นบันไดก่อนหายไป
	var far := get_tree().get_first_node_in_group("far_rooms")
	var gate: Array = far.open_gate_near(exit_path[-1]) if far and not exit_path.is_empty() else []
	var stops := exit_path.duplicate()
	if not gate.is_empty():
		stops.append(gate[1])
	for i in stops.size():
		var target := stops[i]
		if i == exit_path.size():
			z_index = 5  # พ้นประตูแล้ว อยู่หน้ากรอบประตู
		var diff := target - global_position
		if absf(diff.x) >= absf(diff.y):
			# แว่นอยู่ข้างเดียว หันซ้ายจึงใช้ภาพของตัวเอง ไม่กลับด้านภาพ
			sprite.play("walk_left" if diff.x < 0.0 else "walk_right")
		else:
			sprite.play("walk_down")
		var tween := create_tween()
		tween.tween_property(self, "global_position", target, diff.length() / walk_speed)
		await tween.finished
	var fade := create_tween()
	fade.tween_property(sprite, "modulate:a", 0.0, 0.35)
	await fade.finished
	if not gate.is_empty():
		gate[0].swing(0.0, 0.42)
	hide()
