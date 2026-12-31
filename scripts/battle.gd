extends CanvasLayer
## ฉากต่อสู้แบบเทิร์นเบส (ซ้อนทับห้อง ระหว่างต่อสู้เกมหลักจะหยุดชั่วคราว)
## เริ่มด้วย: battle.start("ชื่อการต่อสู้") ข้อมูลทั้งหมดอยู่ใน res://data/battle.json
## ควบคุม: W/S หรือลูกศรขึ้นลง เลือก  E หรือ Enter ยืนยัน  Esc ย้อนกลับ
## ลำดับ: เรา 1 คำสั่ง -> ศัตรูทุกตัวที่ยังมีชีวิตโจมตีทีละตัว -> วนซ้ำ
## กดจังหวะ (timing_ring.gd): กด E ตอนวงทับกันพอดี โจมตีแรงขึ้น หรือลดความเสียหายที่โดนครึ่งหนึ่ง ไม่กดก็ไม่เสียอะไร
## การต่อสู้ที่หนีไม่ได้ คำสั่งที่ 4 เป็น "ตั้งรับ" (โดนเบาลงกว่าครึ่งในตานั้น ได้แรงใจคืน)
## ท่าตัดคำสั่ง: ใส่ "cut" ใน encounter (ดู salon_barber) ศัตรูจะเล็งคำสั่งที่ใช้ล่าสุด ตาที่ตัดจะตีแรงกว่าปกติ
##   กันไม่ทัน = ตาถัดไปใช้คำสั่งนั้นไม่ได้  กันทัน = ศัตรูเสียจังหวะ เราตีครั้งถัดไปแรงขึ้น
## ได้แรงใจ (mp) คืน: โจมตีปกติ (mp_on_attack) หรือใช้ไอเท็มที่มี "mp"  (ในเกมเรียก HP = สติ, MP = แรงใจ)
## แพ้แล้วเริ่มใหม่: สติ/แรงใจ เต็ม และไอเท็มกลับไปเท่ากับตอนเริ่มสู้
## ฉากหลัง: ใส่ "backdrop" (ภาพห้อง) และ "backdrop_region" [x, y, กว้าง, สูง] ใน encounter ของ battle.json
## รูปหน้าอลิซในช่องสถานะ: ใช้ภาพจาก data/portraits.json เปลี่ยนท่าตามสถานการณ์ (FACE_* ด้านล่าง)
## ระหว่างต่อสู้จะซ่อน HUD (ปุ่มบันทึก/ไอเท็ม)

signal finished(won: bool)
signal menu_done(index: int)

const DATA_PATH := "res://data/battle.json"
const ENEMY_UNIT: PackedScene = preload("res://scenes/battle/enemy_unit.tscn")
const BATTLE_FX := preload("res://scripts/battle_fx.gd")
const TIMING_RING := preload("res://scripts/timing_ring.gd")
const GOLD := Color(0.95, 0.78, 0.35, 1)
const PORTRAITS_PATH := "res://data/portraits.json"
const COMMANDS := ["โจมตี", "ทักษะ", "ไอเท็ม", "หนี"]
const GUARD_LABEL := "ตั้งรับ"
const GUARD_MP := 3
const GUARD_DAMAGE := 0.4
## กดจังหวะตอนโจมตี: ความเสียหายคูณเท่านี้ / ตอนโดนตี: เหลือเท่านี้ และได้แรงใจคืน
const TIMED_ATTACK := 1.4
const TIMED_DEFEND := 0.5
const TIMED_DEFEND_MP := 1
## วงจังหวะใช้เวลาอย่างน้อยกี่วินาที (สั้นกว่านี้กดไม่ทัน)
const RING_ATTACK_TIME := 0.7
const RING_DEFEND_MIN := 0.75
## ตาที่ศัตรูตัดคำสั่ง ตีแรงขึ้นเท่านี้ / กันทันแล้วเราสวนแรงขึ้นเท่านี้
const CUT_POWER := 1.5
const COUNTER_POWER := 1.5
const SPEAK_ANGER := 1.5
const TIP_FLAG := "seen_timing_tip"
const CUT_TIP_FLAG := "seen_cut_tip"
## ท่าหน้าอลิซ: ปกติ / สติต่ำกว่าครึ่ง / ตอนโดนตี / ชนะ / แพ้
const FACE_NORMAL := "fear"
const FACE_LOW_HP := "scared"
const FACE_HURT := "shock"
const FACE_WIN := "smile2"
const FACE_LOSE := "cry"
## ภาพ jumpscare ที่เด้งขึ้นตอนแพ้
const LOSE_JUMPSCARE := "res://player/manner/alice_jumpscare.png"

var _db: Dictionary = {}
var _encounter: Dictionary = {}
var _enemies: Array = []
var _hp := 0
var _mp := 0
var _max_hp := 1
var _max_mp := 1
var _items_at_start: Dictionary = {}
var _menu_open := false
var _menu_labels: Array = []
var _menu_more: Label  # แถบ "มีอีกกี่อย่าง" ใต้เมนู โชว์เมื่อรายการยาวเกินกรอบ
var _menu_enabled: Array = []
var _sel := 0
## เมนูโชว์ได้ทีละ MENU_VISIBLE บรรทัด (กรอบไม่ขยายทับชื่อศัตรู) เกินนั้นเลื่อนตามตัวเลือก และบรรทัดสุดท้ายเป็นแถบบอกจำนวนที่เหลือ (_show_more)
const MENU_VISIBLE := 4
const MENU_HEADER := "— ✦ คำสั่ง%s ✦ —"
var _menu_top := 0
var _target_candidates: Array = []
var _faces: Dictionary = {}
var _bar_tween: Tween
var _ring: Control
var _guarding := false
var _parried := false
var _rewound := false
const REWIND_HP := 0.45
var _last_command := 0
## ท่าตัดคำสั่ง: ตัวนับเทิร์น คำสั่งที่ถูกเล็ง และคำสั่งที่ใช้ไม่ได้ในตานี้ (-1 = ไม่มี)
var _cut_count := 0
var _cut_aim := -1
var _cut_command := -1
var _cut_line := 0
var _counter := false
var _low_line_said := false
# บอสที่ตีไม่เข้า ต้องพูดออกมา (encounter "speak")
var _speak_open := false
var _speak_turns := 0
var _quiet_tries := 0  # ครั้งที่สามผ่านเสมอ
var _said := 0
var _speak_anger := false
var _error_text := ""
var _sel_style: StyleBoxFlat
var _plain_style: StyleBoxEmpty

@onready var root: Control = $Root
@onready var enemies_box: HBoxContainer = $Root/Enemies
@onready var message: Label = $Root/Ribbon/Message
@onready var menu_panel: PanelContainer = $Root/MenuPanel
@onready var menu_box: VBoxContainer = $Root/MenuPanel/Margin/VBox/MenuBox
@onready var menu_header: Label = $Root/MenuPanel/Margin/VBox/Header
@onready var name_label: Label = $Root/StatusPanel/Margin/HBox/VBox/Name
@onready var hp_bar: ProgressBar = $Root/StatusPanel/Margin/HBox/VBox/HpRow/Bar
@onready var hp_value: Label = $Root/StatusPanel/Margin/HBox/VBox/HpRow/Value
@onready var mp_bar: ProgressBar = $Root/StatusPanel/Margin/HBox/VBox/MpRow/Bar
@onready var mp_value: Label = $Root/StatusPanel/Margin/HBox/VBox/MpRow/Value
@onready var status_panel: PanelContainer = $Root/StatusPanel
@onready var banner: Label = $Root/Banner
@onready var room_image: TextureRect = $Root/RoomImage
@onready var portrait: TextureRect = $Root/StatusPanel/Margin/HBox/PortraitFrame/Portrait

func _ready() -> void:
	menu_panel.hide()
	banner.hide()
	message.text = ""
	_sel_style = StyleBoxFlat.new()
	_sel_style.bg_color = Color(0.85, 0.68, 0.3, 0.16)
	_sel_style.border_width_left = 3
	_sel_style.border_color = GOLD
	_sel_style.content_margin_left = 6
	_sel_style.content_margin_top = 2
	_sel_style.content_margin_bottom = 2
	_plain_style = StyleBoxEmpty.new()
	_plain_style.content_margin_left = 9
	_plain_style.content_margin_top = 2
	_plain_style.content_margin_bottom = 2
	if FileAccess.file_exists(PORTRAITS_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PORTRAITS_PATH))
		if parsed is Dictionary:
			_faces = parsed.get("alice", {})

# ---------------------------------------------------------------- เริ่มต้น

func _load_db() -> bool:
	if not FileAccess.file_exists(DATA_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_db = parsed
		return true
	return false

func _item_key(item: Dictionary) -> String:
	return "item_" + str(item["id"])

func _item_count(item: Dictionary) -> int:
	return int(GameState.get_value(_item_key(item), 0))

func start(encounter_id: String) -> void:
	if not _load_db() or not _db.get("encounters", {}).has(encounter_id):
		push_error("ไม่พบข้อมูลการต่อสู้: " + encounter_id)
		queue_free()
		return
	_encounter = _db["encounters"][encounter_id]
	AudioManager.play_music("battle")
	var p: Dictionary = _db["player"]
	_max_hp = int(p["max_hp"])
	_max_mp = int(p["max_mp"])
	_hp = int(GameState.get_value("hp", _max_hp))
	_mp = int(GameState.get_value("mp", _max_mp))
	# ไอเท็ม: ตั้งจำนวนเริ่มต้นครั้งแรก แล้วจำจำนวนตอนเริ่มสู้ไว้ใช้คืนค่าเมื่อแพ้
	_items_at_start = {}
	for item in _db.get("items", []):
		var key := _item_key(item)
		if GameState.get_value(key) == null:
			GameState.set_value(key, int(item.get("count", 0)))
		_items_at_start[key] = int(GameState.get_value(key))
	name_label.text = str(p["name"])
	# ฉากที่เล่นเป็นคนอื่น (บท The House เล่นเป็นเกรซ) บอกชื่อ หน้า และอาวุธใน "hero" ของฉากต่อสู้
	var hero: Dictionary = _encounter.get("hero", {})
	if not hero.is_empty():
		name_label.text = str(hero.get("name", name_label.text))
		var all_faces = JSON.parse_string(FileAccess.get_file_as_string(PORTRAITS_PATH))
		if all_faces is Dictionary:
			_faces = all_faces.get(str(hero.get("portrait", "alice")), _faces)
	for enemy_id in _encounter["enemies"]:
		var unit = ENEMY_UNIT.instantiate()
		enemies_box.add_child(unit)
		unit.setup(_db["enemies"][enemy_id])
		_enemies.append(unit)
	_label_duplicate_enemies()
	_setup_backdrop()
	_set_hud(false)
	get_tree().paused = true
	_refresh_status(false)
	_set_face(_default_face())
	await _say(str(_encounter.get("intro", "")), 1.5)
	if not GameState.has_flag(TIP_FLAG):
		GameState.set_flag(TIP_FLAG)
		await _say("กด E ตอนวงแหวนหดทับเป้าพอดี", 1.9)
		await _say("ตีจะแรงขึ้น และโดนตีเบาลงครึ่งหนึ่ง", 1.9)
	await _battle_loop()

func _battle_loop() -> void:
	while true:
		await _player_turn()
		if _alive_enemies().is_empty():
			await _win()
			return
		await _enemy_turn()
		if _hp <= 0 and not await _rewind():
			await _lose()
			return

# ---------------------------------------------------------------- ตาของเรา

func _can_escape() -> bool:
	return bool(_encounter.get("can_escape", false))

func _command_label(index: int) -> String:
	return GUARD_LABEL if index == 3 and not _can_escape() else str(COMMANDS[index])

func _player_turn() -> void:
	_guarding = false
	_speak_turns += 1
	if _speak_turns > 2:
		await _unlock_speak()
	await _choose_command()
	_cut_command = -1
	_error_text = ""

func _choose_command() -> void:
	while true:
		message.text = "เลือกคำสั่ง" if _cut_aim < 0 else "กรรไกรเล็ง “%s” อยู่ ตั้งรับ หรือกด E ให้ทัน" % _command_label(_cut_aim)
		var names: Array = []
		var usable: Array = []
		for i in COMMANDS.size():
			names.append(_command_label(i) + (" (ถูกตัด)" if i == _cut_command else ""))
			usable.append(i != _cut_command)
		if _speak_open:
			message.text = _speak_prompt()
			names.push_front(str(_encounter["speak"]["command"]))
			usable.push_front(true)
		_error_text = "คำสั่งนี้ถูกตัดไปแล้ว ใช้ได้อีกทีตาหน้า"
		var cmd: int = await _menu(names, usable)
		_error_text = ""
		if _speak_open and cmd >= 0:
			if cmd == 0:
				if await _do_speak():
					return
				continue
			cmd -= 1
		if cmd >= 0:
			_last_command = cmd
		match cmd:
			0:
				var target = await _pick_target()
				if target == null:
					continue
				await _do_attack(target)
				return
			1:
				var skills: Array = _db["skills"]
				var labels: Array = []
				var enabled: Array = []
				for s in skills:
					labels.append("%s   แรงใจ %d" % [s["name"], int(s["cost"])])
					enabled.append(_mp >= int(s["cost"]))
				var si: int = await _menu(labels, enabled)
				if si < 0:
					continue
				var skill: Dictionary = skills[si]
				if str(skill.get("target", "enemy")) == "self":
					await _do_self_skill(skill)
					return
				var target2 = await _pick_target()
				if target2 == null:
					continue
				await _do_skill(skill, target2)
				return
			2:
				# แสดงเฉพาะของที่มีอยู่ (มีของใช้หลายชนิด รายการจะได้ไม่ยาวล้นกรอบ)
				var items: Array = []
				for it in _db.get("items", []):
					if _item_count(it) > 0:
						items.append(it)
				if items.is_empty():
					await _say("ไม่มีของใช้เหลืออยู่", 0.8)
					continue
				var ilabels: Array = []
				for it in items:
					ilabels.append("%s x%d" % [it["name"], _item_count(it)])
				var ii: int = await _menu(ilabels)
				if ii < 0:
					continue
				var item: Dictionary = items[ii]
				GameState.set_value(_item_key(item), _item_count(item) - 1)
				await _restore(int(item.get("hp", 0)), int(item.get("mp", 0)), "ใช้%s" % item["name"])
				return
			3:
				if _can_escape():
					await _say("หนีสำเร็จ!", 1.0)
					GameState.set_value("hp", _hp)
					GameState.set_value("mp", _mp)
					_end(false)
					return
				await _do_guard()
				return
			_:
				pass

## ศัตรูชื่อซ้ำกันในฉากเดียว (เช่น เสียงหัวเราะลวง 2 ตัว) ต่อท้าย A/B/C ให้แยกออกตอนเลือกเป้าและในข้อความ
func _label_duplicate_enemies() -> void:
	var counts := {}
	for e in _enemies:
		counts[e.display_name] = int(counts.get(e.display_name, 0)) + 1
	var seen := {}
	for e in _enemies:
		var base: String = e.display_name
		if int(counts[base]) < 2:
			continue
		var n := int(seen.get(base, 0))
		seen[base] = n + 1
		e.display_name = "%s %s" % [base, char(65 + n)]
		e.name_label.text = e.display_name

func _pick_target() -> Variant:
	var alive := _alive_enemies()
	if alive.size() == 1:
		return alive[0]
	var names: Array = []
	for e in alive:
		names.append(e.display_name)
	message.text = "เลือกเป้าหมาย"
	_target_candidates = alive
	var i: int = await _menu(names)
	_target_candidates = []
	for e in _enemies:
		e.set_arrow(false)
	return alive[i] if i >= 0 else null

## Best weapon Alice carries (battle.json "weapons", owned = GameState.has_item(id)). Empty when none.
func _weapon() -> Dictionary:
	var hero: Dictionary = _encounter.get("hero", {})
	if hero.has("weapon"):
		return hero["weapon"]
	var best := {}
	var weapons: Dictionary = _db.get("weapons", {})
	for id in weapons:
		if GameState.has_item(str(id)) and int(weapons[id].get("attack", 0)) > int(best.get("attack", 0)):
			best = weapons[id]
	return best

func _weapon_bonus() -> int:
	return int(_weapon().get("attack", 0))

## ตั้งรับ: ตานี้โดนตีเบาลงมาก กันกรรไกรได้ และได้แรงใจคืน
func _do_guard() -> void:
	_guarding = true
	AudioManager.play_sfx("ui_confirm")
	_play_impact("guard")
	_gain_mp(GUARD_MP)
	await _say("%s ตั้งรับ" % name_label.text, 0.7)

func _gain_mp(amount: int) -> void:
	var gain := mini(amount, _max_mp - _mp)
	if gain <= 0:
		return
	_mp += gain
	_refresh_status()
	_float_text("แรงใจ +%d" % gain, status_panel.global_position + Vector2(40, 0), Color(0.5, 0.7, 1, 1))

## ขึ้นวงจังหวะที่จุดนี้ วงจะทับกันพอดีเมื่อครบ seconds
func _open_ring(center: Vector2, seconds: float) -> void:
	_ring = TIMING_RING.new()
	_ring.name = "TimingRing"
	root.add_child(_ring)
	_ring.global_position = center
	_ring.begin(seconds)

## ปิดรับการกด แล้วบอกว่ากดทันหรือไม่ (รอเผื่อคนที่กดช้าไปนิดเดียวก่อน)
func _close_ring() -> bool:
	await _wait(TIMING_RING.LATE)
	var ok: bool = is_instance_valid(_ring) and _ring.hit
	_ring = null
	return ok

func _timed_say(text: String, target) -> bool:
	_open_ring(target.global_position + Vector2(95, 120), RING_ATTACK_TIME)
	await _say(text, RING_ATTACK_TIME)
	return await _close_ring()

func _do_attack(target) -> void:
	var weapon := _weapon()
	var dmg := _roll(int(_db["player"]["attack"]) + int(weapon.get("attack", 0)))
	AudioManager.play_sfx("battle_attack")
	var verb := "โจมตี" if weapon.is_empty() else str(weapon.get("verb", "โจมตี"))
	var timed := await _timed_say("%s %s %s!" % [name_label.text, verb, target.display_name], target)
	await _hit(target, dmg, timed, str(weapon.get("fx", "a_hit")))
	_gain_mp(int(_db["player"].get("mp_on_attack", 0)))

func _do_skill(skill: Dictionary, target) -> void:
	_mp -= int(skill["cost"])
	_refresh_status()
	AudioManager.play_sfx("battle_skill")
	var timed := await _timed_say("%s ใช้ %s!" % [name_label.text, skill["name"]], target)
	await _hit(target, _roll(int(skill.get("power", 10)) + _weapon_bonus()), timed, str(skill.get("fx", "a_hit")))

func _do_self_skill(skill: Dictionary) -> void:
	_mp -= int(skill["cost"])
	_refresh_status()
	AudioManager.play_sfx("battle_skill")
	_play_impact(str(skill.get("fx", "")))
	await _restore(int(skill.get("heal", 10)), 0, "ใช้ %s" % skill["name"])

func _hit(target, dmg: int, timed := false, fx := "a_hit") -> void:
	await _strike(target, fx)
	if _encounter.has("speak"):
		await _immune(target)
		return
	if timed:
		dmg = roundi(dmg * TIMED_ATTACK)
	var countered := _counter
	_counter = false
	if countered:
		dmg = roundi(dmg * COUNTER_POWER)
	await target.hit_flash()
	_shake(10.0 if timed else 6.0)
	target.take_damage(dmg)
	if timed:
		_play_fx("a_crit", _middle_of(target))
		_float_text("เข้าเป้า!", target.global_position + Vector2(60, 50), GOLD)
	if countered:
		_float_text("สวนกลับ!", target.global_position + Vector2(60, 14), Color(1, 0.55, 0.3, 1))
	_float_text(str(dmg), target.global_position + Vector2(95, 90), Color(1, 0.9, 0.3, 1))
	await _wait(maxf(0.7, target.change_time_left() + 0.2))

func _restore(hp_amount: int, mp_amount: int, text: String) -> void:
	var healed := mini(hp_amount, _max_hp - _hp)
	var gained := mini(mp_amount, _max_mp - _mp)
	_hp += healed
	_mp += gained
	_refresh_status()
	var parts: Array = []
	if hp_amount > 0:
		parts.append("สติ +%d" % healed)
		_float_text("+%d" % healed, status_panel.global_position + Vector2(120, 0), Color(0.4, 1, 0.5, 1))
	if mp_amount > 0:
		parts.append("แรงใจ +%d" % gained)
		_float_text("+%d" % gained, status_panel.global_position + Vector2(200, 0), Color(0.5, 0.7, 1, 1))
	await _say("%s  %s" % [text, "  ".join(parts)], 0.9)

# ---------------------------------------------------------------- พูดออกมา (บอสสุดท้าย)

## ประโยคที่ผู้ใหญ่เคยพูดใส่ ต้องตอบด้วยประโยคที่คู่กัน
func _speak_pair() -> Dictionary:
	var pairs: Array = _encounter["speak"]["pairs"]
	return pairs[mini(_said, pairs.size() - 1)]

func _speak_prompt() -> String:
	var pair := _speak_pair()
	var said := str(pair["said"])
	return "%s: %s" % [pair["who"], said if said.begins_with("(") else "“%s”" % said]

func _unlock_speak() -> void:
	if _speak_open or not _encounter.has("speak"):
		return
	_speak_open = true
	AudioManager.play_sfx("music_box_chime")
	await _say(str(_encounter["speak"]["tip"]), 2.4)

func _immune(target) -> void:
	var lines: Array = _encounter["speak"]["immune"]
	_float_text("0", target.global_position + Vector2(95, 90), Color(0.7, 0.66, 0.8, 1))
	await _say(str(lines[_speak_turns % lines.size()]), 1.5)
	await _unlock_speak()

## คืน false เมื่อกดยกเลิก ตอบถูกแล้วรอยยิ้มร้าว ตอบผิดหรือพูดคำเดิมแล้วโดนตีแรงขึ้น
func _do_speak() -> bool:
	var speak: Dictionary = _encounter["speak"]
	var pairs: Array = speak["pairs"]
	var labels: Array = []
	for i in range(_said, pairs.size()):
		labels.append(str(pairs[i]["answer"]))
	labels.shuffle()
	labels.push_front(str(speak["habit"]))
	var pick: int = await _menu(labels)
	if pick < 0:
		return false
	var target = _alive_enemies()[0]
	if pick == 0:
		await _say("%s: “%s”" % [name_label.text, labels[0]], 1.0)
		AudioManager.play_sfx("horror_reveal", -6.0)
		_speak_anger = true
		await _say(str(speak["habit_line"]), 1.6)
		return true
	var pair := _speak_pair()
	var timed := await _timed_say("%s: “%s”" % [name_label.text, labels[pick]], target)
	if labels[pick] != str(pair["answer"]):
		AudioManager.play_sfx("ui_error")
		_speak_anger = true
		await _say(str(speak["wrong_line"]), 1.6)
		return true
	# เคยพูดประโยคนี้มาแล้วในเรื่อง เสียงจึงไม่สั่น ถ้ายังไม่เคย ต้องกดให้ตรงจังหวะ
	if pair.has("flag") and not timed and not GameState.has_flag(str(pair["flag"])):
		_quiet_tries += 1
		if _quiet_tries < 3:
			await _say(str(speak["quiet_line"]), 2.0)
			return true
	_quiet_tries = 0
	_said += 1
	AudioManager.play_sfx("illusion_crack")
	await target.hit_flash()
	_shake(12.0)
	target.take_damage(target.hp if _said >= pairs.size() else ceili(float(target.max_hp) / pairs.size()))
	_float_text("ได้ยินแล้ว!", target.global_position + Vector2(60, 50), GOLD)
	await _say(str(pair["after"]), 1.8)
	return true

# ---------------------------------------------------------------- ตาศัตรู

func _enemy_turn() -> void:
	await _say_low_line()
	_parried = false
	for e in _alive_enemies():
		# วงจังหวะปิดพอดีตอนที่ศัตรูพุ่งถึงตัว
		var lunge_time: float = e.lunge_duration()
		var lead := maxf(0.4, RING_DEFEND_MIN - lunge_time)
		_open_ring(portrait.get_global_rect().get_center(), lead + lunge_time)
		await _say("%s โจมตี!" % e.display_name, lead)
		AudioManager.play_sfx("battle_enemy_hit")
		await e.lunge()
		var timed := await _close_ring()
		var dmg := _roll(e.attack)
		if _speak_anger:
			_speak_anger = false
			dmg = roundi(dmg * SPEAK_ANGER)
		if _cut_aim >= 0 and e == _enemies[0]:
			dmg = roundi(dmg * CUT_POWER)
		if timed:
			_parried = true
			dmg = maxi(1, roundi(dmg * TIMED_DEFEND))
		if _guarding:
			dmg = maxi(1, roundi(dmg * GUARD_DAMAGE))
		_hp = maxi(0, _hp - dmg)
		_refresh_status()
		_flash_face(FACE_HURT)
		_play_impact("parry" if timed else e.impact_fx())
		# ห่างจาก "แรงใจ +n" ที่ขึ้นพร้อมกันตอนกันทัน ไม่ให้อ่านติดกันเป็นเลขเดียว
		_float_text(str(dmg), status_panel.global_position + Vector2(250, 0), Color(1, 0.4, 0.4, 1))
		if timed:
			_float_text("กันได้!", status_panel.global_position + Vector2(20, -34), GOLD)
			_gain_mp(TIMED_DEFEND_MP)
		await _shake(4.0 if timed else 9.0)
		await _wait(0.4)
		if _hp <= 0:
			return
	await _cut_step()

## ศัตรูเลือดต่ำครั้งแรก: พูดประโยคพิเศษจาก battle.json (cut.low_lines)
func _say_low_line() -> void:
	var cut: Dictionary = _encounter.get("cut", {})
	if _low_line_said or cut.is_empty() or not _cutter_is_low():
		return
	_low_line_said = true
	for line in cut.get("low_lines", []):
		await _say(str(line), 1.6)

func _cutter_is_low() -> bool:
	return _enemies[0].alive and _enemies[0].is_low_phase()

## ท่าตัดคำสั่ง ทำงานหลังศัตรูตีครบ: ตาหนึ่งเตือนก่อน ตาถัดไปค่อยตัด
## กันได้ด้วยการตั้งรับ หรือกดจังหวะตอนโดนตีให้ทัน
func _cut_step() -> void:
	var cut: Dictionary = _encounter.get("cut", {})
	if cut.is_empty() or not _enemies[0].alive:
		return
	if _cut_aim >= 0:
		if _guarding or _parried:
			_counter = true
			await _say("กรรไกรงับลม เขาเสียจังหวะแล้ว สวนเลย!", 1.3)
		else:
			_cut_command = _cut_aim
			AudioManager.play_sfx("ui_error")
			_float_text("ฉับ!", status_panel.global_position + Vector2(20, -34), Color(1, 0.35, 0.4, 1))
			await _say("“%s” ถูกตัดขาด ใช้ไม่ได้ 1 ตา" % _command_label(_cut_aim), 1.3)
		_cut_aim = -1
		_cut_count = 0
		return
	_cut_count += 1
	var every := int(cut.get("every_low" if _cutter_is_low() else "every", 3))
	if _cut_count < every - 1:
		return
	# ไม่เล็งคำสั่งตั้งรับ จะได้มีทางเลือกเหลือเสมอ
	_cut_aim = _last_command if _last_command < 3 else 0
	var lines: Array = cut.get("lines", [])
	if not lines.is_empty():
		await _say("%s: “%s”" % [_enemies[0].display_name, str(lines[_cut_line % lines.size()])], 1.2)
		_cut_line += 1
	await _say("กรรไกรเล็งไปที่ “%s”" % _command_label(_cut_aim), 1.2)
	if not GameState.has_flag(CUT_TIP_FLAG):
		GameState.set_flag(CUT_TIP_FLAG)
		await _say("ตั้งรับ หรือกด E ให้ตรงจังหวะ เพื่อกันไว้", 2.0)

# ---------------------------------------------------------------- จบการต่อสู้

func _win() -> void:
	AudioManager.play_sfx("battle_win")
	banner.text = str(_encounter.get("win_text", "ชัยชนะ"))
	_show_banner()
	_set_face(FACE_WIN)
	GameState.set_value("hp", _hp)
	GameState.set_value("mp", _mp)
	var flag := str(_encounter.get("flag", ""))
	if flag != "":
		GameState.set_flag(flag)
	await _wait(1.8)
	_end(true)

## นาฬิกาพกจากด่านดวลน้ำชา: สติหมดแล้วเวลาถอยกลับให้หนึ่งครั้งต่อการต่อสู้
func _rewind() -> bool:
	if _rewound or not GameState.has_item("pocket_watch"):
		return false
	_rewound = true
	AudioManager.play_sfx("music_box_chime")
	await _say("เข็มนาฬิกาพกเดินถอยหลัง...", 1.5)
	_hp = ceili(_max_hp * REWIND_HP)
	_refresh_status()
	_set_face(_default_face())
	_float_text("ยังทัน!", status_panel.global_position + Vector2(20, -34), GOLD)
	await _say("“ยังทัน ลุกขึ้นมา”", 1.5)
	return true

func _lose() -> void:
	AudioManager.play_sfx("battle_lose")
	banner.text = "พ่ายแพ้"
	banner.add_theme_color_override("font_color", Color(0.85, 0.25, 0.3, 1))
	_show_banner()
	_set_face(FACE_LOSE)
	GameState.set_value("hp", _max_hp)
	GameState.set_value("mp", _max_mp)
	for key in _items_at_start:
		GameState.set_value(key, _items_at_start[key])
	await _wait(1.4)
	# แพ้: หน้า jumpscare เด้งเต็มจอก่อนเริ่มใหม่
	await DialogueBox.jumpscare(str(_encounter.get("hero", {}).get("lose", LOSE_JUMPSCARE)))
	AudioManager.play_scene_music(get_tree().current_scene.scene_file_path)
	get_tree().paused = false
	_set_hud(true)
	finished.emit(false)
	get_tree().reload_current_scene()

func _end(won: bool) -> void:
	get_tree().paused = false
	var scene := get_tree().current_scene
	if scene:
		AudioManager.play_scene_music(scene.scene_file_path)
	_set_hud(true)
	finished.emit(won)
	queue_free()

# ---------------------------------------------------------------- เมนู

func _menu(labels: Array, enabled: Array = []) -> int:
	for c in menu_box.get_children():
		menu_box.remove_child(c)
		c.queue_free()
	_menu_labels = []
	_menu_enabled = []
	for i in labels.size():
		var l := Label.new()
		l.text = str(labels[i])
		l.add_theme_font_size_override("font_size", 19)
		menu_box.add_child(l)
		_menu_labels.append(l)
		_menu_enabled.append(enabled[i] if i < enabled.size() else true)
	_sel = maxi(0, _menu_enabled.find(true))
	_menu_top = 0
	_refresh_menu()
	menu_panel.show()
	_menu_open = true
	var result: int = await menu_done
	_menu_open = false
	menu_panel.hide()
	return result

## บอกว่ามีรายการซ่อนอยู่ข้างบน/ข้างล่างอีกกี่อย่าง และกดปุ่มไหน
func _show_more(above: int, below: int) -> void:
	if _menu_more == null:
		_menu_more = Label.new()
		_menu_more.name = "More"
		_menu_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_menu_more.add_theme_font_size_override("font_size", 14)
		_menu_more.add_theme_color_override("font_color", Color(0.16, 0.09, 0.05))
		var bar := StyleBoxFlat.new()
		bar.bg_color = GOLD
		bar.set_corner_radius_all(4)
		bar.content_margin_top = 1.0
		bar.content_margin_bottom = 1.0
		_menu_more.add_theme_stylebox_override("normal", bar)
		menu_box.get_parent().add_child(_menu_more)
	_menu_more.visible = above > 0 or below > 0
	if above > 0 and below > 0:
		_menu_more.text = "▲ อีก %d กด W    ▼ อีก %d กด S" % [above, below]
	elif below > 0:
		_menu_more.text = "▼ มีอีก %d อย่าง กด S" % below
	else:
		_menu_more.text = "▲ มีอีก %d อย่าง กด W" % above

func _refresh_menu() -> void:
	var total := _menu_labels.size()
	var rows := MENU_VISIBLE - 1 if total > MENU_VISIBLE else MENU_VISIBLE
	if _sel < _menu_top:
		_menu_top = _sel
	elif _sel >= _menu_top + rows:
		_menu_top = _sel - rows + 1
	_menu_top = clampi(_menu_top, 0, maxi(0, total - rows))
	menu_header.text = MENU_HEADER % (" %d/%d" % [_sel + 1, total] if total > MENU_VISIBLE else "")
	_show_more(_menu_top, total - _menu_top - rows)
	for i in total:
		_menu_labels[i].visible = i >= _menu_top and i < _menu_top + rows
		var l: Label = _menu_labels[i]
		var selected := i == _sel
		var txt := str(l.text).trim_prefix("▸ ")
		l.text = ("▸ " if selected else "") + txt
		var style: StyleBox = _plain_style
		if selected:
			style = _sel_style
		l.add_theme_stylebox_override("normal", style)
		if not _menu_enabled[i]:
			l.add_theme_color_override("font_color", Color(0.45, 0.45, 0.5, 1))
		elif selected:
			l.add_theme_color_override("font_color", GOLD)
		else:
			l.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	for j in _target_candidates.size():
		_target_candidates[j].set_arrow(j == _sel)

func _move_sel(step: int) -> void:
	if _menu_labels.is_empty():
		return
	_sel = (_sel + step + _menu_labels.size()) % _menu_labels.size()
	_refresh_menu()
	AudioManager.play_sfx("ui_move")

func _unhandled_input(event: InputEvent) -> void:
	if not _menu_open:
		if is_instance_valid(_ring) and not _ring.pressed and event.is_action_pressed("interact"):
			AudioManager.play_sfx("ui_confirm" if _ring.press() else "ui_back")
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("move_up") or event.is_action_pressed("move_left"):
		_move_sel(-1)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("move_right"):
		_move_sel(1)
	elif event.is_action_pressed("interact"):
		if _menu_enabled[_sel]:
			AudioManager.play_sfx("ui_confirm")
			menu_done.emit(_sel)
		else:
			AudioManager.play_sfx("ui_error")
			message.text = _error_text if _error_text != "" else "ใช้ไม่ได้ (แรงใจไม่พอ)"
	elif event.is_action_pressed("ui_cancel"):
		AudioManager.play_sfx("ui_back")
		menu_done.emit(-1)
	else:
		return
	get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- ตัวช่วย

func _alive_enemies() -> Array:
	var out: Array = []
	for e in _enemies:
		if e.alive:
			out.append(e)
	return out

func _roll(base: int) -> int:
	return maxi(1, base + randi_range(-2, 2))

func _say(text: String, seconds: float) -> void:
	message.text = text
	await _wait(seconds)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout

func _refresh_status(animate := true) -> void:
	hp_bar.max_value = _max_hp
	mp_bar.max_value = _max_mp
	hp_value.text = "%d/%d" % [_hp, _max_hp]
	mp_value.text = "%d/%d" % [_mp, _max_mp]
	if _bar_tween:
		_bar_tween.kill()
	if not animate:
		hp_bar.value = _hp
		mp_bar.value = _mp
	else:
		_bar_tween = create_tween().set_parallel()
		_bar_tween.tween_property(hp_bar, "value", float(_hp), 0.35).set_trans(Tween.TRANS_SINE)
		_bar_tween.tween_property(mp_bar, "value", float(_mp), 0.35).set_trans(Tween.TRANS_SINE)
	if portrait.texture != null and not banner.visible:
		_set_face(_default_face())

# ---------------------------------------------------------------- หน้าตา

func _setup_backdrop() -> void:
	var path := str(_encounter.get("backdrop", ""))
	if path == "" or not ResourceLoader.exists(path):
		room_image.hide()
		return
	var tex: Texture2D = load(path)
	var region: Array = _encounter.get("backdrop_region", [])
	if region.size() == 4:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(float(region[0]), float(region[1]), float(region[2]), float(region[3]))
		tex = atlas
	room_image.texture = tex

func _set_hud(on: bool) -> void:
	var hud := get_node_or_null("/root/Hud") as CanvasLayer
	if hud:
		hud.visible = on

func _default_face() -> String:
	return FACE_LOW_HP if _hp * 2 < _max_hp else FACE_NORMAL

func _set_face(face: String) -> void:
	var path := str(_faces.get(face, _faces.get("talk", "")))
	if path == "" or not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	# ครอปเฉพาะใบหน้า (ภาพหน้าตาอลิซทุกภาพจัดวางเหมือนกัน)
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(w * 0.29, h * 0.19, w * 0.36, w * 0.36)
	portrait.texture = atlas

func _flash_face(face: String) -> void:
	_set_face(face)
	await _wait(0.8)
	if not banner.visible:
		_set_face(_default_face())

func _show_banner() -> void:
	banner.pivot_offset = banner.size / 2.0
	banner.scale = Vector2(1.6, 1.6)
	banner.modulate.a = 0.0
	banner.show()
	var tw := create_tween().set_parallel()
	tw.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(banner, "modulate:a", 1.0, 0.25)

## รอยโจมตีทับรูปหน้าอลิซในช่องสถานะ
func _play_impact(kind: String) -> void:
	_play_fx(kind, portrait.get_global_rect().get_center())

func _play_fx(kind: String, center: Vector2) -> void:
	if kind == "":
		return
	var fx := BATTLE_FX.new()
	fx.name = "ImpactFx"
	root.add_child(fx)
	fx.global_position = center
	fx.play(kind)

func _middle_of(target) -> Vector2:
	return target.visual.get_global_rect().get_center()

## ท่าของอลิซลงบนตัวศัตรู รอให้คมมาถึงก่อนแล้วศัตรูจึงสะดุ้ง
const STRIKE_LEAD := 0.12

func _strike(target, kind: String) -> void:
	_play_fx(kind, _middle_of(target))
	await _wait(STRIKE_LEAD)

func _float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.add_theme_constant_override("outline_size", 6)
	root.add_child(l)
	l.global_position = pos
	var tw := create_tween()
	tw.tween_property(l, "global_position:y", pos.y - 50.0, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7)
	tw.tween_callback(l.queue_free)

func _shake(strength: float) -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(root, "position", Vector2(randf_range(-strength, strength), randf_range(-strength, strength)), 0.04)
	tw.tween_property(root, "position", Vector2.ZERO, 0.04)
	await tw.finished
