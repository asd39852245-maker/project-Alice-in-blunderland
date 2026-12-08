extends Node2D
## ของในฉากที่หายไปเมื่อมี flag (เช่น ไม้ถูพื้นในโถงทางเข้าที่หายไปหลังหยิบ)
## Hide Flag = ชื่อ flag ใน GameState ถ้ามีอยู่แล้วตอนเข้าห้องจะไม่แสดงเลย ถ้าได้ระหว่างอยู่ในห้องจะค่อย ๆ จางหาย

@export var hide_flag := ""
@export var fade_seconds := 0.4

func _ready() -> void:
	if hide_flag == "":
		return
	if GameState.has_flag(hide_flag):
		queue_free()
		return
	GameState.flag_changed.connect(_on_flag_changed)

func _on_flag_changed(flag: String, value: bool) -> void:
	if flag != hide_flag or not value:
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_seconds)
	await tween.finished
	if is_inside_tree():
		queue_free()
