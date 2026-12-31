extends Sprite2D
## เอฟเฟกต์ภาพสั้น ๆ ในฉากต่อสู้ (แผ่นภาพแถวเดียว เล่นจบครั้งเดียวแล้วลบตัวเอง)
## slash / slash_low = รอยฟาดหมึกแดงของครู, scream = คลื่นเสียงกับปากลอยของเสียงกระซิบ
## snip = กรรไกรของช่างตัดผมงับลง เส้นผมร่วง
## slam = พ่อทุบโต๊ะ, plates = จานของแม่แตก, photo = เศษรูปถ่าย, cane = ไม้เรียวของเวรตรวจ, grin = รอยยิ้มงับ
## a_* = ท่าของอลิซที่ลงบนตัวศัตรู (มือเปล่า มีด ไม้ถูพื้น ฟันหนัก และ a_crit ตอนกดตรงจังหวะ)
## heal / guard / parry = ฟื้นฟู ตั้งรับ และกันได้ (วางทับรูปหน้าอลิซ)
## slap_hit = รอยมือของแม่, stun = ดาวหมุนตอนมึน, roar = คลื่นคำราม (ฉากสู้สองคน)
## *_hit = รอยที่โดนตัวอลิซ (วางทับรูปหน้าในช่องสถานะ)

const SHEETS := {
	"slash": {"texture": preload("res://assets/battle_fx/fx_slash.png"), "frames": 8, "fps": 20.0},
	"slash_low": {"texture": preload("res://assets/battle_fx/fx_slash_low.png"), "frames": 10, "fps": 20.0},
	"scream": {"texture": preload("res://assets/battle_fx/fx_scream.png"), "frames": 10, "fps": 18.0},
	"snip": {"texture": preload("res://assets/battle_fx/fx_snip.png"), "frames": 8, "fps": 18.0},
	"snip_hit": {"texture": preload("res://assets/battle_fx/fx_snip_hit.png"), "frames": 6, "fps": 14.0},
	"slash_hit": {"texture": preload("res://assets/battle_fx/fx_slash_hit.png"), "frames": 6, "fps": 16.0},
	"scream_hit": {"texture": preload("res://assets/battle_fx/fx_scream_hit.png"), "frames": 6, "fps": 16.0},
	"slam": {"texture": preload("res://assets/battle_fx/fx_slam.png"), "frames": 9, "fps": 18.0},
	"plates": {"texture": preload("res://assets/battle_fx/fx_plates.png"), "frames": 10, "fps": 18.0},
	"photo": {"texture": preload("res://assets/battle_fx/fx_photo.png"), "frames": 12, "fps": 20.0},
	"cane": {"texture": preload("res://assets/battle_fx/fx_cane.png"), "frames": 9, "fps": 20.0},
	"grin": {"texture": preload("res://assets/battle_fx/fx_grin.png"), "frames": 12, "fps": 18.0},
	"a_hit": {"texture": preload("res://assets/battle_fx/fx_a_hit.png"), "frames": 7, "fps": 20.0},
	"a_knife": {"texture": preload("res://assets/battle_fx/fx_a_knife.png"), "frames": 9, "fps": 22.0},
	"a_mop": {"texture": preload("res://assets/battle_fx/fx_a_mop.png"), "frames": 9, "fps": 20.0},
	"a_heavy": {"texture": preload("res://assets/battle_fx/fx_a_heavy.png"), "frames": 11, "fps": 20.0},
	"a_crit": {"texture": preload("res://assets/battle_fx/fx_a_crit.png"), "frames": 8, "fps": 18.0},
	"slam_hit": {"texture": preload("res://assets/battle_fx/fx_slam_hit.png"), "frames": 7, "fps": 16.0},
	"plates_hit": {"texture": preload("res://assets/battle_fx/fx_plates_hit.png"), "frames": 7, "fps": 16.0},
	"photo_hit": {"texture": preload("res://assets/battle_fx/fx_photo_hit.png"), "frames": 8, "fps": 16.0},
	"cane_hit": {"texture": preload("res://assets/battle_fx/fx_cane_hit.png"), "frames": 7, "fps": 16.0},
	"grin_hit": {"texture": preload("res://assets/battle_fx/fx_grin_hit.png"), "frames": 8, "fps": 16.0},
	"heal": {"texture": preload("res://assets/battle_fx/fx_heal.png"), "frames": 10, "fps": 14.0},
	"guard": {"texture": preload("res://assets/battle_fx/fx_guard.png"), "frames": 8, "fps": 16.0},
	"slap_hit": {"texture": preload("res://assets/battle_fx/fx_slap_hit.png"), "frames": 7, "fps": 13.0},
	"stun": {"texture": preload("res://assets/battle_fx/fx_stun.png"), "frames": 12, "fps": 11.0},
	"roar": {"texture": preload("res://assets/battle_fx/fx_roar.png"), "frames": 11, "fps": 11.0},
	"parry": {"texture": preload("res://assets/battle_fx/fx_parry.png"), "frames": 6, "fps": 14.0},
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
