extends "res://scripts/battle.gd"
## ฉากต่อสู้แบบสองคน (เกรซกับอลิซ) ใช้กับบอส The Mother ในบทปลายทาง
## ฉากต่อสู้คนเดียวทุกฉากยังใช้ battle.gd เดิม ไฟล์นี้แค่ต่อยอด:
## ค่าของคนที่กำลังทำอยู่ (_hp _mp หลอด รูปหน้า) สลับด้วย _use() แล้วใช้ฟังก์ชันเดิมได้ทั้งหมด
##
## battle.json
##   encounters.<id>.party  = [{id, name, portrait, max_hp, max_mp, attack, weapon, skills}]
##   skills.kind            = attack | heal | endure (ลดความเสียหาย ตามขั้น) | dodge (โอกาสหลบ ตามขั้น)
##   enemies.<id>.moves     = {slap: {chance, chance_low, hits, stun}, roar: {at, hp_cut, mp_cut, next_power}}

const PAIR_TIP_FLAG := "seen_pair_tip"
const PANEL_WIDTH := 326.0
const IDLE_TINT := Color(0.66, 0.62, 0.74, 1)
const DOWN_TINT := Color(0.42, 0.4, 0.48, 1)
const LOST_COLOR := Color(0.2, 0.05, 0.12, 0.95)
const BADGE_COLOR := Color(0.72, 0.86, 1, 1)
const STUN_COLOR := Color(1, 0.62, 0.42, 1)

var _party: Array = []
var _cur := 0
var _roared := false
var _next_power := 1.0
var _last_target := -1
var _same_target := 0
var _rage_tween: Tween

# ---------------------------------------------------------------- ตั้งค่าสองคน

func _setup_backdrop() -> void:
	super()
	_setup_party()

func _setup_party() -> void:
	var faces: Dictionary = {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PORTRAITS_PATH))
	if parsed is Dictionary:
		faces = parsed
	var list: Array = _encounter["party"]
	for i in list.size():
		var d: Dictionary = list[i]
		var panel: PanelContainer = status_panel if i == 0 else status_panel.duplicate()
		if i > 0:
			panel.name = "StatusPanel%d" % (i + 1)
			root.add_child(panel)
			root.move_child(panel, status_panel.get_index() + i)
		var right := -24.0 - (list.size() - 1 - i) * (PANEL_WIDTH + 14.0)
		panel.offset_right = right
		panel.offset_left = right - PANEL_WIDTH
		var box := panel.get_node("Margin/HBox/VBox")
		var m := {
			"id": str(d["id"]), "name": str(d["name"]), "data": d,
			"hp": int(d["max_hp"]), "mp": int(d["max_mp"]),
			"max_hp": int(d["max_hp"]), "max_mp": int(d["max_mp"]),
			"base_hp": int(d["max_hp"]), "base_mp": int(d["max_mp"]),
			"faces": faces.get(str(d["portrait"]), {}),
			"guard": false, "stun": false, "stun_rest": false,
			"endure": 0.0, "endure_uses": 0, "dodge": 0.0, "dodge_uses": 0,
			"panel": panel,
			"name_label": box.get_node("Name"),
			"hp_bar": box.get_node("HpRow/Bar"), "hp_value": box.get_node("HpRow/Value"),
			"mp_bar": box.get_node("MpRow/Bar"), "mp_value": box.get_node("MpRow/Value"),
			"portrait": panel.get_node("Margin/HBox/PortraitFrame/Portrait"),
			"tween": null,
		}
		if m["id"] == "alice":
			m["hp"] = clampi(_hp, 1, m["max_hp"])
			m["mp"] = clampi(_mp, 0, m["max_mp"])
		m["name_label"].text = m["name"]
		m["badge"] = _make_badge(m["name_label"])
		m["hp_lost"] = _make_lost(m["hp_bar"])
		m["mp_lost"] = _make_lost(m["mp_bar"])
		_party.append(m)
	_cur = 0
	_load_member(0)
	for m in _party:
		_draw_member(m, false)
	_highlight(-1)

## ป้ายสถานะเล็กที่มุมขวาของบรรทัดชื่อ (ทน 20% / หลบ 70% / มึน / ตั้งรับ)
func _make_badge(name_row: Label) -> Label:
	var l := Label.new()
	l.name = "Badge"
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", BADGE_COLOR)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return l

## ส่วนของหลอดที่หายไปถาวรหลังโดนคำราม
func _make_lost(bar: ProgressBar) -> ColorRect:
	var r := ColorRect.new()
	r.name = "Lost"
	r.color = LOST_COLOR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.anchor_left = 1.0
	return r

func _load_member(i: int) -> void:
	_cur = i
	var m: Dictionary = _party[i]
	_hp = m["hp"]
	_mp = m["mp"]
	_max_hp = m["max_hp"]
	_max_mp = m["max_mp"]
	_faces = m["faces"]
	status_panel = m["panel"]
	name_label = m["name_label"]
	portrait = m["portrait"]
	hp_bar = m["hp_bar"]
	mp_bar = m["mp_bar"]
	hp_value = m["hp_value"]
	mp_value = m["mp_value"]
	_db["player"]["attack"] = int(m["data"]["attack"])

func _use(i: int) -> void:
	_store()
	_load_member(i)

func _store() -> void:
	if _party.is_empty():
		return
	_party[_cur]["hp"] = _hp
	_party[_cur]["mp"] = _mp

func _weapon() -> Dictionary:
	var own: Dictionary = _party[_cur]["data"].get("weapon", {}) if not _party.is_empty() else {}
	return own if not own.is_empty() else super()

func _standing() -> Array:
	var out: Array = []
	for i in _party.size():
		if _party[i]["hp"] > 0:
			out.append(i)
	return out

# ---------------------------------------------------------------- แสดงผลของแต่ละคน

func _refresh_status(animate := true) -> void:
	if _party.is_empty():
		super(animate)
		return
	_store()
	_draw_member(_party[_cur], animate)

func _draw_member(m: Dictionary, animate := true) -> void:
	m["hp_bar"].max_value = m["base_hp"]
	m["mp_bar"].max_value = m["base_mp"]
	m["hp_value"].text = "%d/%d" % [m["hp"], m["max_hp"]]
	m["mp_value"].text = "%d/%d" % [m["mp"], m["max_mp"]]
	if m["tween"]:
		m["tween"].kill()
	var lost_hp: float = float(m["max_hp"]) / m["base_hp"]
	var lost_mp: float = float(m["max_mp"]) / m["base_mp"]
	if animate:
		var tw := create_tween().set_parallel()
		m["tween"] = tw
		tw.tween_property(m["hp_bar"], "value", float(m["hp"]), 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_property(m["mp_bar"], "value", float(m["mp"]), 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_property(m["hp_lost"], "anchor_left", lost_hp, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(m["mp_lost"], "anchor_left", lost_mp, 0.5).set_trans(Tween.TRANS_SINE)
	else:
		m["hp_bar"].value = m["hp"]
		m["mp_bar"].value = m["mp"]
		m["hp_lost"].anchor_left = lost_hp
		m["mp_lost"].anchor_left = lost_mp
	_draw_badge(m)
	if not banner.visible:
		_face_on(m, _face_of(m))

func _draw_badge(m: Dictionary) -> void:
	var parts: Array = []
	if m["hp"] <= 0:
		parts.append("ล้มลง")
	else:
		if m["stun"]:
			parts.append("มึน")
		if m["guard"]:
			parts.append("ตั้งรับ")
		if m["endure"] > 0.0:
			parts.append("ทน %d%%" % roundi(m["endure"] * 100))
		if m["dodge"] > 0.0:
			parts.append("หลบ %d%%" % roundi(m["dodge"] * 100))
	m["badge"].text = "  ".join(parts)
	m["badge"].add_theme_color_override("font_color", STUN_COLOR if m["stun"] or m["hp"] <= 0 else BADGE_COLOR)

func _face_of(m: Dictionary) -> String:
	if m["hp"] <= 0:
		return FACE_LOSE
	return FACE_LOW_HP if m["hp"] * 2 < m["base_hp"] else FACE_NORMAL

## _set_face เดิมเขียนลง portrait กับ _faces ของคนปัจจุบัน จึงสลับให้ชั่วคราว
func _face_on(m: Dictionary, face: String) -> void:
	var old_faces := _faces
	var old_portrait := portrait
	_faces = m["faces"]
	portrait = m["portrait"]
	_set_face(face)
	_faces = old_faces
	portrait = old_portrait

func _flash_face(face: String) -> void:
	var m: Dictionary = _party[_cur]
	_face_on(m, face)
	await _wait(0.8)
	if not banner.visible:
		_face_on(m, _face_of(m))

## คนที่ถึงตา (หรือคนที่โดนเล็ง) สว่าง คนอื่นหรี่ลง -1 = สว่างทั้งคู่
func _highlight(i: int) -> void:
	for j in _party.size():
		var m: Dictionary = _party[j]
		var tint := Color.WHITE
		if m["hp"] <= 0:
			tint = DOWN_TINT
		elif i >= 0 and j != i:
			tint = IDLE_TINT
		create_tween().tween_property(m["panel"], "modulate", tint, 0.15)

# ---------------------------------------------------------------- วนตา

func _battle_loop() -> void:
	if not GameState.has_flag(PAIR_TIP_FLAG):
		GameState.set_flag(PAIR_TIP_FLAG)
		await _say("สองคนผลัดกันออกคำสั่งคนละหนึ่งครั้ง", 1.9)
	while true:
		for i in _party.size():
			if _alive_enemies().is_empty():
				break
			if _party[i]["hp"] <= 0:
				continue
			_use(i)
			_highlight(i)
			await _player_turn()
		if _alive_enemies().is_empty():
			await _win()
			return
		await _enemy_turn()
		if _standing().is_empty() and not await _rewind():
			await _lose()
			return

func _player_turn() -> void:
	var m: Dictionary = _party[_cur]
	m["guard"] = false
	m["stun_rest"] = m["stun"]
	if m["stun"]:
		m["stun"] = false
		AudioManager.play_sfx("ui_error")
		await _say("%sยังมึนอยู่ ขยับไม่ได้" % m["name"], 1.3)
		_draw_member(m)
		return
	_draw_member(m)
	await _choose_command()

func _choose_command() -> void:
	var m: Dictionary = _party[_cur]
	while true:
		message.text = "%sจะทำอะไร" % m["name"]
		var names: Array = []
		for i in COMMANDS.size():
			names.append(_command_label(i))
		match await _menu(names):
			0:
				var target = await _pick_target()
				if target != null:
					await _do_attack(target)
					return
			1:
				if await _choose_skill(m):
					return
			2:
				if await _choose_item():
					return
			3:
				m["guard"] = true
				await _do_guard()
				_draw_badge(m)
				return

func _choose_skill(m: Dictionary) -> bool:
	var skills: Array = m["data"]["skills"]
	var labels: Array = []
	var enabled: Array = []
	for s in skills:
		var ready := true
		var label := str(s["name"])
		var steps: Array = s.get("steps", [])
		match str(s["kind"]):
			"endure":
				ready = m["endure_uses"] < steps.size()
				label = "%s %d%%" % [label, roundi(float(steps[mini(m["endure_uses"], steps.size() - 1)]) * 100)] if ready else label + " (ครบแล้ว)"
			"dodge":
				ready = m["dodge"] <= 0.0
				label = "%s %d%%" % [label, roundi(float(steps[mini(m["dodge_uses"], steps.size() - 1)]) * 100)] if ready else label + " (พร้อมอยู่)"
		labels.append("%s  แรงใจ %d" % [label, int(s["cost"])] if ready else label)
		enabled.append(ready and _mp >= int(s["cost"]))
	_error_text = "ตอนนี้ใช้ไม่ได้"
	message.text = "ทักษะของ%s" % m["name"]
	var pick: int = await _menu(labels, enabled)
	_error_text = ""
	if pick < 0:
		return false
	var skill: Dictionary = skills[pick]
	match str(skill["kind"]):
		"attack":
			var target = await _pick_target()
			if target == null:
				return false
			await _do_skill(skill, target)
		"heal":
			var who := await _pick_member(false)
			if who < 0:
				return false
			_spend(skill)
			await _give(who, int(skill["heal"]), 0, str(skill["name"]))
		"endure":
			_spend(skill)
			m["endure"] = float(skill["steps"][m["endure_uses"]])
			m["endure_uses"] += 1
			_draw_member(m)
			_play_impact(str(skill["fx"]))
			await _say("%s%s รับความเสียหายน้อยลง %d%%" % [m["name"], skill["name"], roundi(m["endure"] * 100)], 1.4)
		"dodge":
			_spend(skill)
			var steps: Array = skill["steps"]
			m["dodge"] = float(steps[mini(m["dodge_uses"], steps.size() - 1)])
			m["dodge_uses"] += 1
			_draw_member(m)
			_play_impact(str(skill["fx"]))
			await _say("%sตั้งท่าหลบ โอกาส %d%%" % [m["name"], roundi(m["dodge"] * 100)], 1.4)
	return true

func _spend(skill: Dictionary) -> void:
	_mp -= int(skill["cost"])
	_refresh_status()
	AudioManager.play_sfx("battle_skill")

func _choose_item() -> bool:
	var items: Array = []
	var labels: Array = []
	for it in _db.get("items", []):
		if _item_count(it) > 0:
			items.append(it)
			labels.append("%s x%d" % [it["name"], _item_count(it)])
	if items.is_empty():
		await _say("ไม่มีของใช้เหลืออยู่", 0.8)
		return false
	message.text = "ใช้อะไรดี"
	var pick: int = await _menu(labels)
	if pick < 0:
		return false
	var item: Dictionary = items[pick]
	# ของที่เพิ่มสติปลุกคนที่ล้มให้ลุกขึ้นได้
	var who := await _pick_member(int(item.get("hp", 0)) > 0)
	if who < 0:
		return false
	GameState.set_value(_item_key(item), _item_count(item) - 1)
	await _give(who, int(item.get("hp", 0)), int(item.get("mp", 0)), str(item["name"]))
	return true

## เลือกว่าจะใช้กับใคร คืน -1 เมื่อยกเลิก
func _pick_member(can_wake: bool) -> int:
	message.text = "ใช้กับใคร"
	var labels: Array = []
	var enabled: Array = []
	for m in _party:
		labels.append("%s   สติ %d/%d" % [m["name"], m["hp"], m["max_hp"]])
		enabled.append(m["hp"] > 0 or can_wake)
	_error_text = "ล้มอยู่ ต้องใช้ของที่เพิ่มสติ"
	var pick: int = await _menu(labels, enabled)
	_error_text = ""
	return pick

func _give(who: int, hp_amount: int, mp_amount: int, what: String) -> void:
	var giver := _cur
	var was_down: bool = _party[who]["hp"] <= 0
	_use(who)
	_highlight(who)
	_play_impact("heal")
	await _restore(hp_amount, mp_amount, "%s ใช้%s" % [_party[giver]["name"], what] if giver == who else "%sใช้%sให้%s" % [_party[giver]["name"], what, _party[who]["name"]])
	if was_down:
		_highlight(who)
		await _say("%sลุกขึ้นยืนอีกครั้ง" % _party[who]["name"], 1.0)
	_use(giver)

# ---------------------------------------------------------------- ตาบอส

func _moves() -> Dictionary:
	return _db["enemies"][str(_encounter["enemies"][0])].get("moves", {})

func _enemy_turn() -> void:
	var boss = _alive_enemies()[0]
	var moves := _moves()
	var roar: Dictionary = moves.get("roar", {})
	if not _roared and not roar.is_empty() and boss.hp <= boss.max_hp * float(roar["at"]):
		await _roar(boss, roar)
		return
	var slap: Dictionary = moves.get("slap", {})
	var chance := 0.0 if slap.is_empty() else float(slap["chance_low" if boss.is_low_phase() else "chance"])
	if randf() < chance:
		await _slap(boss, slap)
	else:
		var i := _aim()
		await _swing(boss, i, "%s โจมตี%s!" % [boss.display_name, _party[i]["name"]], _roll_dodge(i))
	_highlight(-1)

## สุ่มเป้า แต่ไม่รุมคนเดิมเกินสองตาติด
func _aim() -> int:
	var up := _standing()
	if up.size() > 1 and _same_target >= 2:
		up.erase(_last_target)
	var i: int = up.pick_random()
	_same_target = _same_target + 1 if i == _last_target else 1
	_last_target = i
	_use(i)
	_highlight(i)
	return i

## ท่าหลบใช้ได้กับการโจมตีครั้งถัดไปเท่านั้น คืน 1 = หลบพ้น 0 = ไม่ได้ตั้งท่า -1 = หลบไม่ทัน
func _roll_dodge(i: int) -> int:
	var m: Dictionary = _party[i]
	if m["dodge"] <= 0.0:
		return 0
	var result := 1 if randf() < m["dodge"] else -1
	m["dodge"] = 0.0
	return result

## ฟาดหนึ่งครั้ง คืน true เมื่อผู้เล่นกันได้ (กดทัน) หรือหลบพ้น
func _swing(boss, i: int, text: String, dodge: int, fx := "slam_hit") -> bool:
	var m: Dictionary = _party[i]
	var lunge_time: float = boss.lunge_duration()
	var lead := maxf(0.4, RING_DEFEND_MIN - lunge_time)
	if dodge != 1:
		_open_ring(portrait.get_global_rect().get_center(), lead + lunge_time)
	await _say(text if dodge >= 0 else text + " หลบไม่ทัน", lead)
	await boss.lunge()
	if dodge == 1:
		AudioManager.play_sfx("vanish", -8.0)
		_draw_member(m)
		_sidestep(m["panel"])
		_float_text("หลบพ้น!", status_panel.global_position + Vector2(110, -34), GOLD)
		_next_power = 1.0
		_calm(boss)
		await _wait(0.75)
		return true
	AudioManager.play_sfx("battle_enemy_hit")
	var timed := await _close_ring()
	var dmg := float(_roll(boss.attack)) * _next_power
	if _next_power > 1.0:
		_next_power = 1.0
		_calm(boss)
	if timed:
		dmg *= TIMED_DEFEND
	if m["guard"]:
		dmg *= GUARD_DAMAGE
	dmg *= 1.0 - m["endure"]
	var hurt := maxi(1, roundi(dmg))
	_hp = maxi(0, _hp - hurt)
	_refresh_status()
	_flash_face(FACE_HURT)
	_play_impact("parry" if timed else fx)
	_float_text(str(hurt), status_panel.global_position + Vector2(270, -32), Color(1, 0.4, 0.4, 1))
	if timed:
		_float_text("กันได้!", status_panel.global_position + Vector2(20, -34), GOLD)
		_gain_mp(TIMED_DEFEND_MP)
	await _shake(4.0 if timed else 9.0)
	await _wait(0.3)
	if _hp <= 0:
		_highlight(i)
		AudioManager.play_sfx("door_thud")
		await _say("%sล้มลง" % m["name"], 1.2)
	return timed

## ตบ: โดนสองครั้งติดกัน ครั้งใดครั้งหนึ่งที่กันไม่ได้อาจทำให้มึน ข้ามตาหน้าของคนนั้น
func _slap(boss, move: Dictionary) -> void:
	var i := _aim()
	var m: Dictionary = _party[i]
	var dodge := _roll_dodge(i)
	var open := false
	for k in int(move["hits"]):
		var text := "%s %s%s!" % [boss.display_name, move["name"], m["name"]] if k == 0 else "%sซ้ำ!" % move["name"]
		if not await _swing(boss, i, text, dodge if dodge == 1 or k == 0 else 0, "slap_hit"):
			open = true
		if m["hp"] <= 0:
			return
	if open and not m["stun_rest"] and randf() < float(move["stun"]):
		m["stun"] = true
		_draw_badge(m)
		_play_impact("stun")
		await _say("%sมึน ข้ามตาหน้า" % m["name"], 1.3)

## คำราม: ใช้ครั้งเดียว ลดสติและแรงใจสูงสุดของทั้งคู่ไปตลอดการต่อสู้ และครั้งต่อไปตีแรงขึ้น
func _roar(boss, move: Dictionary) -> void:
	_roared = true
	_highlight(-1)
	await _say("%s สูดหายใจลึก..." % boss.display_name, 0.9)
	var length: float = boss.play_once("roar")
	await _wait(length * 0.35)
	AudioManager.play_sfx("mother_roar")
	message.text = "%s %s!" % [boss.display_name, move["name"]]
	_play_fx("roar", boss.visual.get_global_rect().position + Vector2(boss.visual.size.x * 0.5, 92))
	for m in _party:
		m["max_hp"] -= roundi(m["base_hp"] * float(move["hp_cut"]))
		m["max_mp"] -= roundi(m["base_mp"] * float(move["mp_cut"]))
		m["hp"] = mini(m["hp"], m["max_hp"])
		m["mp"] = mini(m["mp"], m["max_mp"])
	_load_member(_cur)
	for m in _party:
		_draw_member(m)
		_face_on(m, FACE_HURT if m["hp"] > 0 else FACE_LOSE)
		_float_text("สูงสุดลดลง", m["panel"].global_position + Vector2(8, -34), Color(1, 0.4, 0.5, 1))
	for k in 3:
		await _shake(13.0 - k * 3.0)
	await _wait(0.5)
	await _say("สติและแรงใจสูงสุดลดลง ไม่กลับมาอีก", 1.8)
	_next_power = float(move["next_power"])
	_rage(boss)
	await _say("ครั้งต่อไปจะแรงขึ้น %d%%" % roundi((_next_power - 1.0) * 100), 1.5)
	for m in _party:
		_face_on(m, _face_of(m))

func _rage(boss) -> void:
	_calm(boss)
	_rage_tween = create_tween().set_loops()
	_rage_tween.tween_property(boss.name_label, "modulate", Color(1, 0.35, 0.4), 0.35)
	_rage_tween.tween_property(boss.name_label, "modulate", Color(1, 0.8, 0.8), 0.35)

func _calm(boss) -> void:
	if _rage_tween:
		_rage_tween.kill()
		_rage_tween = null
	boss.name_label.modulate = Color.WHITE

func _sidestep(panel: Control) -> void:
	var x := panel.position.x
	var tw := create_tween()
	tw.tween_property(panel, "position:x", x + 26.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "position:x", x, 0.28).set_trans(Tween.TRANS_SINE)

# ---------------------------------------------------------------- จบ

func _alice_index() -> int:
	for i in _party.size():
		if _party[i]["id"] == "alice":
			return i
	return 0

func _win() -> void:
	_use(_alice_index())
	_hp = maxi(1, _hp)
	_store()
	_highlight(-1)
	await super()

func _rewind() -> bool:
	_use(_alice_index())
	if not await super():
		return false
	for m in _party:
		m["hp"] = ceili(m["max_hp"] * REWIND_HP)
		_draw_member(m)
	_load_member(_cur)
	_highlight(-1)
	return true

func _lose() -> void:
	_use(_alice_index())
	# แม่คำรามลดพลังสูงสุดแค่ในการต่อสู้ครั้งนั้น เริ่มใหม่ต้องได้คืนเต็ม
	_max_hp = _party[_cur]["base_hp"]
	_max_mp = _party[_cur]["base_mp"]
	await super()

func _show_banner() -> void:
	super()
	var face := FACE_WIN if _alive_enemies().is_empty() else FACE_LOSE
	for m in _party:
		_face_on(m, face if m["hp"] > 0 or face == FACE_LOSE else FACE_LOSE)
