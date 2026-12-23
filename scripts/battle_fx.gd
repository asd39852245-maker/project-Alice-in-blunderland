extends Sprite2D
## เอฟเฟกต์ภาพสั้น ๆ ในฉากต่อสู้ (แผ่นภาพแถวเดียว เล่นจบครั้งเดียวแล้วลบตัวเอง)
## slash / slash_low = รอยฟาดหมึกแดงของครู, scream = คลื่นเสียงกับปากลอยของเสียงกระซิบ
## snip = กรรไกรของช่างตัดผมงับลง เส้นผมร่วง
## *_hit = รอยที่โดนตัวอลิซ (วางทับรูปหน้าในช่องสถานะ)

const SHEETS := {
	"slash": {"texture": preload("res://assets/battle_fx/fx_slash.png"), "frames": 8, "fps": 20.0},
	"slash_low": {"texture": preload("res://assets/battle_fx/fx_slash_low.png"), "frames": 10, "fps": 20.0},
	"scream": {"texture": preload("res://assets/battle_fx/fx_scream.png"), "frames": 10, "fps": 18.0},
	"snip": {"texture": preload("res://assets/battle_fx/fx_snip.png"), "frames": 8, "fps": 18.0},
	"snip_hit": {"texture": preload("res://assets/battle_fx/fx_snip_hit.png"), "frames": 6, "fps": 14.0},
	"slash_hit": {"texture": preload("res://assets/battle_fx/fx_slash_hit.png"), "frames": 6, "fps": 16.0},
	"scream_hit": {"texture": preload("res://assets/battle_fx/fx_scream_hit.png"), "frames": 6, "fps": 16.0},
}
## 1 พิกเซลของภาพ = 2 หน่วยบนจอ ใกล้เคียงพิกเซลของตัวศัตรู
const PIXEL_SCALE := 2.0

func play(kind: String) -> void:
	if not SHEETS.has(kind):
		push_warning("battle_fx: ไม่มีเอฟเฟกต์ชื่อ '%s'" % kind)
		queue_free()
		return
	var sheet: Dictionary = SHEETS[kind]
	var count: int = sheet["frames"]
	texture = sheet["texture"]
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hframes = count
	frame = 0
	scale = Vector2.ONE * PIXEL_SCALE
	var show_frame := func(f: float) -> void:
		frame = mini(int(f), count - 1)
	var tween := create_tween()
	tween.tween_method(show_frame, 0.0, float(count), count / float(sheet["fps"]))
	tween.tween_callback(queue_free)
