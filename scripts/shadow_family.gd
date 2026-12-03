extends Node2D
## เงาโต๊ะกินข้าวและเงาพ่อแม่ในห้องครัว (ตัวแทนชั่วคราว ใส่รูปจริงแทนทีหลังได้)
## - เงาจางเข้า-ออกช้าๆ ให้ดูเหมือนไม่ใช่ของจริง
## - ชนะการต่อสู้ (Done Flag) แล้วเงาจะหายไป
## - vanish(): ค่อย ๆ จางหายแล้วลบตัวเอง (เรียกจากบทพูดหลังชนะ)
## ปรับสี รูปร่าง ตำแหน่ง ได้ที่โหนด Polygon2D ข้างใต้ในหน้า 2D

@export var done_flag := "kitchen_battle_done"
@export var pulse := true

var _pulse_tween: Tween

func _ready() -> void:
	if done_flag != "" and GameState.has_flag(done_flag):
		queue_free()
		return
	if pulse:
		_pulse_tween = create_tween().set_loops()
		_pulse_tween.tween_property(self, "modulate:a", 0.6, 1.8).set_trans(Tween.TRANS_SINE)
		_pulse_tween.tween_property(self, "modulate:a", 1.0, 1.8).set_trans(Tween.TRANS_SINE)

func vanish() -> void:
	if _pulse_tween:
		_pulse_tween.kill()
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(0.4, 0.3, 0.6, 0.0), 1.6).set_trans(Tween.TRANS_SINE)
	await tw.finished
	queue_free()
