extends Area2D
## ทางออกของห้อง (กด E เพื่อไปห้องถัดไป) ใช้กับประตูที่ไม่ต้องมีกุญแจ
## ใช้งาน: Area2D ที่อยู่ในกลุ่ม "interactable" แล้วตั้งค่า 3 ช่อง
##   Destination  ไฟล์ฉากปลายทาง
##   Spawn Name   ชื่อจุดเกิดในห้องปลายทาง (Marker2D ใน Spawns/) เว้นว่าง = จุดเริ่มต้นของห้อง
##   Exit Name    ชื่อห้องที่แสดงในป้าย เช่น "ห้องครัว"

@export_file("*.tscn") var destination := ""
@export var spawn_name := ""
@export var exit_name := "ห้องถัดไป"

func get_prompt() -> String:
	return "ไป" + exit_name

func interact(_player: Node) -> void:
	if destination == "" or not ResourceLoader.exists(destination):
		DialogueBox.start("", ["ทางนี้ยังไปไม่ได้"])
		await DialogueBox.finished
		return
	GameState.set_value("spawn", spawn_name)
	get_tree().change_scene_to_file(destination)
