extends RefCounted
## ฉากจบทั้ง 6 แบบ และกติกาว่าความจริงข้อไหนถูกเก็บไว้แล้วบ้าง
## รายการที่เคยเห็นเก็บใน user://endings.json แยกจากเซฟ เริ่มเกมใหม่ก็ไม่หาย

const PATH := "user://endings.json"
const NOW := "ending_now"  # ฉากจบที่กำลังเล่น การ์ดฉากจบอ่านค่านี้
const WATCH := "pocket_watch"
const TRUTHS_NEEDED := 3
const CARD_SCENE := "res://scenes/cutscenes/ending_card.tscn"

## \n = ขึ้นบรรทัดใหม่ใต้ไพ่ (ช่องแคบ) ตอนโชว์เต็มจอเป็นบรรทัดเดียว
const LIST := [
	{"id": "sleep", "title": "นอนต่อ", "line": "ไม่มีใครปลุกเธอ\nและไม่มีใครเตือนคนต่อไป",
		"hint": "เชสเชียร์ยังเก็บเตียง\nไว้ให้เธอเสมอ"},
	{"id": "open_door", "title": "คนที่เคาะประตู", "line": "ประตูบานสุดท้าย\nถูกเปิดจากข้างใน",
		"hint": "คืนที่สาม\nมีคนเคาะประตูห้องนอน"},
	{"id": "fine", "title": "ไม่เป็นไร", "line": "ทุกคนโล่งใจ\nยกเว้นเธอ",
		"hint": "ลืมตา\nทั้งที่คำสำคัญหายไป"},
	{"id": "awake", "title": "ลืมตา", "line": "ครั้งนี้\nมีคนได้ยิน",
		"hint": "เก็บความจริงไว้\nอย่างน้อยสามข้อ แล้วลืมตา"},
	{"id": "in_time", "title": "ทันเวลา", "line": "“ข้ามาทันแล้วใช่ไหม”",
		"hint": "ความจริงครบสี่ข้อ\nกับเวลาที่หยุดเดิน"},
	{"id": "applause", "title": "เสียงปรบมือ", "line": "เธอเป็นเด็กดีมาก\nจนไม่เหลือใครอยู่ในนั้น",
		"hint": "ขึ้นเวที แล้วทำตาม\nที่พวกเขาขอทุกอย่าง"},
]

static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return -1

static func seen() -> Array:
	if not FileAccess.file_exists(PATH):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Array else []

static func unlock(id: String) -> void:
	var list := seen()
	if index_of(id) < 0 or id in list:
		return
	list.append(id)
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("บันทึกรายการฉากจบไม่ได้")
		return
	file.store_string(JSON.stringify(list))

## เหนือกับตะวันตกมีทางเลือกให้เก็บหรือให้ลืม ใต้กับตะวันออกได้คืนมาเมื่อจบบท
static func has_truth(side: String) -> bool:
	if side in ["south", "east"]:
		return GameState.has_flag(side + "_arc_cleared") and not GameState.has_flag("truth_%s_lost" % side)
	return GameState.has_flag("truth_" + side)

static func truths() -> int:
	return ["south", "east", "north", "west"].filter(has_truth).size()

static func missing() -> Array:
	return ["south", "east", "north", "west"].filter(func(side: String) -> bool: return not has_truth(side))

## ลืมตาแล้วเจอฉากไหน
static func waking() -> String:
	if truths() < TRUTHS_NEEDED:
		return "fine"
	return "in_time" if truths() == 4 and GameState.has_item(WATCH) else "awake"
