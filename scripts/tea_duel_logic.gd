class_name TeaDuelLogic
extends RefCounted
## กติกาดวลน้ำชา (ไม่มีภาพ ไม่มีเสียง) ใช้ได้ทั้งหน้าจอเกมและบอตทดสอบ
## ข้อมูลตัวเลขทั้งหมดอยู่ใน res://data/tea_duel.json
## ลำดับ: พักสำรวจ -> เริ่มรอบ -> (รินชา -> ใช้ไอเทม -> อลิซเลือก -> เขาเลือก -> ดื่ม) วนจนมีคนเต็มหลอด
##       -> ชนะรอบ = หน้ากากร้าว 1 ขั้น / แพ้รอบ = เสียกุหลาบ 1 ดอก -> พักสำรวจ -> ...

const DATA_PATH := "res://data/tea_duel.json"

## phase: break / turn / over
var phase := "break"
var db: Dictionary = {}
var rng := RandomNumberGenerator.new()

var max_meter := 20
var alice := 0
var boy := 0
var roses := 3
var cracks := 0
var rounds_played := 0
var boy_cups := 0
var rules: Array = []          ## id ของกติกาที่เคยประกาศ เรียงตามลำดับ มีผลแค่ข้อสุดท้าย
var items: Array = []          ## id ของไอเทมที่อลิซถือ
var clues: Array = []          ## id ของเบาะแสที่เจอแล้ว
var cups: Array = []           ## [{tea, value, hint, known, diluted, guest}]
var item_used_this_turn := false
var lid_armed := false
var lid_used_this_round := false
var searches_left := 0
var spot_contents: Dictionary = {}   ## spot id -> item id / "clue:<id>" / "nothing"
var searched_spots: Array = []
var ending := ""
var log_lines: Array = []      ## ข้อความเหตุการณ์ล่าสุด หน้าจออ่านแล้วล้างเอง
var boy_line := ""
var last_alice_tea := ""
var last_boy_tea := ""
var last_spin := false
var _snapshot: Dictionary = {}

func _init(seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			db = parsed
	max_meter = int(db.get("max_meter", 20))

# ------------------------------------------------------------------ game

func new_game() -> void:
	alice = 0
	boy = 0
	roses = int(db.get("roses", 3))
	cracks = 0
	rounds_played = 0
	boy_cups = 0
	rules = []
	items = (db.get("start_items", []) as Array).duplicate()
	clues = ["no_patch"]
	cups = []
	ending = ""
	log_lines = []
	_snapshot = {}
	var lines: Dictionary = db.get("lines", {})
	_log("The boy: " + "  ".join(PackedStringArray(lines.get("intro", []))))
	_log("อลิซ: " + str(lines.get("alice_notice", "")))
	boy_line = str(lines.get("boy_deflect", ""))
	_log("เบาะแส: " + clue_name("no_patch"))
	_start_break()

func difficulty() -> int:
	return clampi(cracks, 0, 2)

func has_rule(id: String) -> bool:
	return id == active_rule()

## กติกาไม่ซ้อนกัน: ข้อล่าสุดแทนข้อก่อนหน้าเสมอ
func active_rule() -> String:
	return "" if rules.is_empty() else str(rules[-1])

func clue_total() -> int:
	return (db.get("clues", {}) as Dictionary).size()

func can_expose() -> bool:
	return phase == "break" and clues.size() >= clue_total() and cracks < int(db.get("cracks_to_win", 3))

# ------------------------------------------------------------------ break (explore)

func _start_break() -> void:
	phase = "break"
	searches_left = int(db.get("searches_per_break", 2))
	searched_spots = []
	spot_contents = {}
	var spots: Array = db.get("search_spots", [])
	var ids: Array = []
	for s in spots:
		ids.append(str(s["id"]))
	# one unfound search clue hides in a random spot each break, once the mask
	# has cracked enough for it to show (min_cracks)
	var hidden_clue := ""
	for c in db.get("search_clues", []):
		var cid := str(c["id"]) if c is Dictionary else str(c)
		var need := int(c.get("min_cracks", 0)) if c is Dictionary else 0
		if cid not in clues and cracks >= need:
			hidden_clue = cid
			break
	var clue_spot := ""
	if hidden_clue != "" and ids.size() > 0:
		clue_spot = ids[rng.randi_range(0, ids.size() - 1)]
	for id in ids:
		if id == clue_spot:
			spot_contents[id] = "clue:" + hidden_clue
		else:
			spot_contents[id] = _weighted(db.get("search_pool", {"nothing": 1}))

func search(spot_id: String) -> String:
	if phase != "break" or searches_left <= 0 or spot_id in searched_spots or not spot_contents.has(spot_id):
		return ""
	searches_left -= 1
	searched_spots.append(spot_id)
	var found := str(spot_contents[spot_id])
	if found.begins_with("clue:"):
		var cid := found.substr(5)
		if cid not in clues:
			clues.append(cid)
		_log("เจอเบาะแส: " + clue_name(cid))
	elif found == "nothing":
		_log("ค้น" + spot_name(spot_id) + " แล้ว ไม่มีอะไรเลย")
	elif items.size() >= int(db.get("max_items", 5)):
		_log("เจอ" + item_name(found) + " แต่ถือของเต็มมือแล้ว")
		found = "full"
	else:
		items.append(found)
		_log("ได้ " + item_name(found) + " จาก" + spot_name(spot_id))
	return found

func expose() -> bool:
	if not can_expose():
		return false
	_log("อลิซ: " + str((db.get("lines", {}) as Dictionary).get("expose", "")))
	_finish("secret")
	return true

func start_round() -> void:
	if phase != "break":
		return
	alice = 0
	boy = 0
	lid_used_this_round = false
	_snapshot = {}
	rounds_played += 1
	phase = "turn"
	_log("— รอบที่ %d เริ่ม —" % rounds_played)
	_pour()

# ------------------------------------------------------------------ turn

func _pour() -> void:
	cups = []
	item_used_this_turn = false
	lid_armed = false
	last_spin = false
	var weights: Array = db.get("pour_weights", [{"black": 1}])
	var w: Dictionary = weights[mini(difficulty(), weights.size() - 1)]
	var teas: Array = []
	for i in 3:
		teas.append(_weighted(w))
	var need_ink := 2 if has_rule("double") else 0
	var inks := teas.count("ink")
	var k := 0
	while inks < need_ink and k < teas.size():
		if teas[k] != "ink":
			teas[k] = "ink"
			inks += 1
		k += 1
	for t in teas:
		cups.append(_make_cup(str(t), false))
	if has_rule("guest"):
		cups.append(_make_cup(_weighted(w), true))
	_shuffle(cups)
	var pour_lines: Array = (db.get("lines", {}) as Dictionary).get("pour", [""])
	boy_line = str(pour_lines[rng.randi_range(0, pour_lines.size() - 1)])

func _make_cup(tea: String, guest: bool) -> Dictionary:
	var info: Dictionary = (db.get("teas", {}) as Dictionary).get(tea, {})
	var hint := ""
	var chances: Array = db.get("hint_chance", [0.6])
	var chance: float = chances[mini(difficulty(), chances.size() - 1)]
	if not guest and not has_rule("lids") and rng.randf() < chance:
		var tells: Array = info.get("tells", [])
		if tells.size() > 0:
			hint = str(tells[rng.randi_range(0, tells.size() - 1)])
		if tea == "black" and rng.randf() < float(db.get("decoy_petal_chance", 0.2)):
			hint = "มีกลีบกุหลาบลอยอยู่"     # the fake drops a petal to lie
	if has_rule("lids") and not guest:
		hint = "ปิดฝาอยู่"
	return {"tea": tea, "value": int(info.get("value", 0)), "hint": hint, "known": false, "diluted": false, "guest": guest}

## ชาที่อยู่บนโต๊ะตานี้ (ไม่บอกตำแหน่ง) ถ้วยของแขกไม่นับ เพราะไม่มีใครรู้
func table_summary() -> String:
	var names: Array = []
	for c in cups:
		if not c["guest"]:
			names.append(tea_name(str(c["tea"])))
	names.sort()
	var s := ", ".join(PackedStringArray(names))
	if has_rule("guest"):
		s += " + ถ้วยของแขก (?)"
	return s

func can_use_item(id: String) -> bool:
	if phase != "turn" or item_used_this_turn or id not in items:
		return false
	if id == "lid" and lid_used_this_round:
		return false
	if id == "watch" and _snapshot.is_empty():
		return false
	if id == "sugar" and alice <= 0:
		return false
	return true

func item_needs_target(id: String) -> bool:
	return bool(((db.get("items", {}) as Dictionary).get(id, {}) as Dictionary).get("target", false))

func use_item(id: String, target := -1) -> bool:
	if not can_use_item(id):
		return false
	var info: Dictionary = (db.get("items", {}) as Dictionary).get(id, {})
	if item_needs_target(id) and (target < 0 or target >= cups.size()):
		return false
	match id:
		"spoon":
			cups[target]["known"] = true
			_log("ช้อนชา: ถ้วยที่ %d คือ %s" % [target + 1, tea_name(str(cups[target]["tea"]))])
		"sugar":
			alice = maxi(alice - int(info.get("amount", 4)), 0)
			_log("กินก้อนน้ำตาล ความเพี้ยนลดลง")
		"kettle":
			cups[target]["value"] = maxi(int(cups[target]["value"]) - int(info.get("amount", 4)), -3)
			cups[target]["diluted"] = true
			_log("เติมน้ำร้อนลงถ้วยที่ %d ชาจางลง" % (target + 1))
		"lid":
			lid_armed = true
			lid_used_this_round = true
			_log("ซ่อนฝาครอบถ้วยไว้ใต้โต๊ะ...")
		"watch":
			alice = int(_snapshot["alice"])
			boy = int(_snapshot["boy"])
			_snapshot = {}
			_log("นาฬิกาพกเดินย้อน ความเพี้ยนกลับไปเท่าตาที่แล้ว")
	items.erase(id)
	item_used_this_turn = true
	return true

## อลิซเลือกถ้วย แล้วทั้งตาจะจบในครั้งเดียว (เขาเลือก ดื่ม ตรวจผล)
## คืนค่า: {alice_cup, boy_cup, spun, swapped, round_result: "" / "win" / "lose" / "draw"}
func pick(index: int) -> Dictionary:
	if phase != "turn" or index < 0 or index >= cups.size():
		return {}
	var mine := index
	var spun := false
	if has_rule("spin") and rng.randf() < float(db.get("spin_chance", 0.35)):
		mine = (index + 1) % cups.size()
		spun = true
		_log("โต๊ะหมุนเอง! ถ้วยตรงหน้ากลายเป็นถ้วยที่ %d" % (mine + 1))
	last_spin = spun
	var his := _boy_choose(mine)
	var swapped := false
	if lid_armed:
		var t := mine
		mine = his
		his = t
		swapped = true
		_log("ครอบฝาแล้วสลับถ้วยกับเขา!")
	lid_armed = false
	_snapshot = {"alice": alice, "boy": boy}
	var a_cup: Dictionary = cups[mine]
	var b_cup: Dictionary = cups[his]
	alice = maxi(alice + int(a_cup["value"]), 0)
	boy = maxi(boy + int(b_cup["value"]), 0)
	last_alice_tea = str(a_cup["tea"])
	last_boy_tea = str(b_cup["tea"])
	_log("อลิซดื่ม%s (%+d)  เขาดื่ม%s (%+d)" % [tea_name(last_alice_tea), int(a_cup["value"]), tea_name(last_boy_tea), int(b_cup["value"])])
	var lines: Dictionary = db.get("lines", {})
	boy_line = ""
	if last_boy_tea == "ink":
		boy_line = _pick_line(lines.get("boy_ink", []))
	if last_alice_tea == "ink":
		_log("อลิซ: " + _pick_line(lines.get("alice_ink", [])))
	var drunk: Array = cups.duplicate(true)   ## ถ้วยของตานี้ (ก่อนรินใหม่) ให้หน้าจอใช้เฉลย
	boy_cups += 1
	_maybe_add_rule()
	var result := _check_round()
	return {"alice_cup": mine, "boy_cup": his, "spun": spun, "swapped": swapped, "round_result": result, "cups": drunk}

## เขารู้ว่าถ้วยไหนเป็นอะไร ตอนยังไม่เพี้ยนจะเลือกถ้วยที่เบาที่สุด ยิ่งเพี้ยนยิ่งเลือกมั่ว
func _boy_choose(taken: int) -> int:
	var options: Array = []
	for i in cups.size():
		if i != taken:
			options.append(i)
	var hi := float(db.get("ai_smart_max", 0.9))
	var lo := float(db.get("ai_smart_min", 0.3))
	var smart := lerpf(hi, lo, clampf(float(boy) / max_meter, 0.0, 1.0))
	if rng.randf() < smart:
		var best: int = options[0]
		for i in options:
			if int(cups[i]["value"]) < int(cups[best]["value"]):
				best = i
		return best
	return options[rng.randi_range(0, options.size() - 1)]

func _maybe_add_rule() -> void:
	var every := int(db.get("rule_every", 3))
	if boy_cups % every != 0:
		return
	var all_rules: Array = db.get("rules", [])
	var n := boy_cups / every
	if all_rules.is_empty() or rules.size() >= n:
		return
	# ครบทุกข้อแล้ววนกลับไปข้อแรก จะได้ไม่ติดข้อเดิมไปจนจบเกม
	var r: Dictionary = all_rules[(n - 1) % all_rules.size()]
	rules.append(str(r["id"]))
	boy_line = str(r.get("line", ""))
	_log(("กติกาใหม่: " if rules.size() == 1 else "เปลี่ยนกติกาเป็น: ") + str(r["name"]) + " — " + str(r.get("desc", "")))
	var cid := str(r.get("clue", ""))
	if cid != "" and cid not in clues:
		clues.append(cid)
		_log("เบาะแส: " + clue_name(cid))

func _check_round() -> String:
	var a_over := alice >= max_meter
	var b_over := boy >= max_meter
	if not a_over and not b_over:
		_pour_keep_line()
		return ""
	var result := ""
	if a_over and b_over:
		var da := alice - max_meter
		var dbb := boy - max_meter
		result = "draw" if da == dbb else ("lose" if da > dbb else "win")
	else:
		result = "lose" if a_over else "win"
	var lines: Dictionary = db.get("lines", {})
	if result == "win":
		cracks += 1
		var crack_lines: Array = lines.get("crack", [])
		boy_line = str(crack_lines[mini(cracks - 1, crack_lines.size() - 1)])
		_log("ความเพี้ยนของเขาล้นหลอด หน้ากากร้าว %d/%d" % [cracks, int(db.get("cracks_to_win", 3))])
		var cc := str(lines.get("crack_clue", ""))
		if cracks == 1 and cc != "" and cc not in clues:
			clues.append(cc)
			_log("เบาะแส: " + clue_name(cc))
		if cracks >= int(db.get("cracks_to_win", 3)):
			_finish("overkill" if boy - max_meter >= int(db.get("overkill", 8)) else "win")
			return result
	elif result == "lose":
		roses -= 1
		var rl: Array = lines.get("round_lose", ["", ""])
		_log(str(rl[0]) + " (เหลือ %d)" % roses)
		boy_line = str(rl[1])
		if roses <= 0:
			_finish("lose")
			return result
	else:
		_log("ล้นหลอดพร้อมกันพอดี เริ่มรอบนี้ใหม่")
		rounds_played -= 1
	_start_break()
	return result

func _pour_keep_line() -> void:
	var keep := boy_line
	_pour()
	if keep != "":
		boy_line = keep

func _finish(id: String) -> void:
	ending = id
	phase = "over"
	cups = []

## หมดเวลาตามกติกา "นาฬิกาเดินแล้ว": ระบบสุ่มถ้วยให้
func timeout_pick() -> Dictionary:
	_log("หมดเวลา! มือหยิบถ้วยไปเอง")
	return pick(rng.randi_range(0, cups.size() - 1))

# ------------------------------------------------------------------ helpers

func tea_name(id: String) -> String:
	return str(((db.get("teas", {}) as Dictionary).get(id, {}) as Dictionary).get("name", id))

func item_name(id: String) -> String:
	return str(((db.get("items", {}) as Dictionary).get(id, {}) as Dictionary).get("name", id))

func clue_name(id: String) -> String:
	return str(((db.get("clues", {}) as Dictionary).get(id, {}) as Dictionary).get("name", id))

func spot_name(id: String) -> String:
	for s in db.get("search_spots", []):
		if str(s["id"]) == id:
			return str(s["name"])
	return id

func rule_info(id: String) -> Dictionary:
	for r in db.get("rules", []):
		if str(r["id"]) == id:
			return r
	return {}

func _weighted(w: Dictionary) -> String:
	var total := 0.0
	for k in w:
		total += float(w[k])
	var r := rng.randf() * total
	for k in w:
		r -= float(w[k])
		if r < 0.0:
			return str(k)
	return str(w.keys().back())

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t

func _pick_line(a: Array) -> String:
	if a.is_empty():
		return ""
	return str(a[rng.randi_range(0, a.size() - 1)])

func _log(s: String) -> void:
	log_lines.append(s)
