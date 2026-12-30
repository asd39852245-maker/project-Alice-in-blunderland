extends Area2D
## กระต่ายที่รอในห้องหมากรุก หลังจากประตูครบสี่บานแล้ว พาไปที่บ้านกลางเขาวงกตได้ทุกเมื่อ
## (เซฟเก่าที่เคยไปบทตรอกแล้วกลับมาที่ห้องหมากรุก ก็เข้าบทบ้านจากตรงนี้)

const HOUSE_SCENE := "res://scenes/rooms/house_maze.tscn"
const HOUSE_END := "res://scenes/rooms/house_front_red.tscn"

@onready var _alice := get_node_or_null("../Player") as Node2D

func _process(_delta: float) -> void:
	# วาดทับอลิซเมื่ออลิซอยู่ข้างหลัง (เท้าอลิซสูงกว่าเท้ากระต่าย)
	if _alice:
		z_index = 1 if _alice.global_position.y < global_position.y else -1

func get_prompt() -> String:
	return "คุยกับกระต่าย"

func interact(_player: Node) -> void:
	await DialogueBox.play_blocks(DialogueBox.get_entry("hub_boy_alley").get("blocks", []), Callable())
	if not is_inside_tree():
		return
	if await DialogueBox.ask("", "ไปที่บ้านหลังนั้นเลยไหม", ["ไปเลย", "ยังก่อน"]) == 0 and is_inside_tree():
		var done := GameState.has_flag("house_done")
		GameState.set_value("house_stage", "end" if done else "")
		GameState.set_value("house_seen", [])
		GameState.set_value("house_maze", [0, 0])
		GameState.set_value("spawn", "Spawn_Door" if done else "Spawn_Default")
		get_tree().change_scene_to_file(HOUSE_END if done else HOUSE_SCENE)
