extends RefCounted
## ฉากจบสองแบบของ Ep 5 ตอนจบกลางทางที่ย้อนกลับได้ และกติกาว่าความจริงข้อไหนถูกเก็บไว้แล้วบ้าง
## รายการที่เคยเห็นเก็บใน user://endings.json แยกจากเซฟ เริ่มเกมใหม่ก็ไม่หาย

const PATH := "user://endings.json"
const NOW := "ending_now"  # ฉากจบที่กำลังเล่น การ์ดฉากจบอ่านค่านี้
const WATCH := "pocket_watch"
const TRUTHS_NEEDED := 3
const CARD_SCENE := "res://scenes/cutscenes/ending_card.tscn"
const SEA_SCENE := "res://scenes/cutscenes/ep5_sea.tscn"

## \n = ขึ้นบรรทัดใหม่ใต้ไพ่ (ช่องแคบ) ตอนโชว์เต็มจอเป็นบรรทัดเดียว
const LIST := [
	{"id": "wiltshire", "title": "จบในฝัน", "name": "อลิซ วิลต์เชอร์", "line": "เธอเก็บโลกใบนั้นไว้\nแต่ไม่มีใครได้พบเธออีก",
		"hint": "ริมทะเล กำมือไว้\nไม่ยอมปล่อยใครไป"},
	{"id": "liddell", "title": "จบในความจริง", "name": "อลิซ ลิดเดลล์", "line": "โลกใบนั้นสลายไปแล้ว\nแต่เธอยังหายใจอยู่",
		"hint": "ริมทะเล แบมือออก\nแล้วปล่อยให้ทุกอย่างลอยไป"},
]
## ตอนจบกลางทาง: ยังไม่ใช่ตอนจบของเรื่อง ไม่นับในรายการ ย้อนกลับไปเลือกใหม่ได้
const SIDE := [
	{"id": "open_door", "title": "คนที่เคาะประตู", "line": "ประตูบานสุดท้าย\nถูกเปิดจากข้างใน"},
	{"id": "applause", "title": "เสียงปรบมือ", "line": "เธอเป็นเด็กดีมาก\nจนไม่เหลือใครอยู่ในนั้น"},
]

static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return -1

static func side(id: String) -> Dictionary:
	for info: Dictionary in SIDE:
		if info["id"] == id:
			return info
	return {}

## ฉากจบของเรื่องที่เคยเห็นแล้ว
static func seen() -> Array:
	return found().filter(func(id: Variant) -> bool: return index_of(str(id)) >= 0)

## ทุกอย่างที่เคยเจอ รวมตอนจบกลางทางและฉากจบชุดเก่าของเซฟเดิม
static func found() -> Array:
	if not FileAccess.file_exists(PATH):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Array else []

static func unlock(id: String) -> void:
	var list := found()
	if (index_of(id) < 0 and side(id).is_empty()) or id in list:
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
