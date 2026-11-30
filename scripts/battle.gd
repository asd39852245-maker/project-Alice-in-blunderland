extends CanvasLayer
## ฉากต่อสู้แบบเทิร์นเบส (ซ้อนทับห้อง ระหว่างต่อสู้เกมหลักจะหยุดชั่วคราว)
## เริ่มด้วย: battle.start("ชื่อการต่อสู้") ข้อมูลทั้งหมดอยู่ใน res://data/battle.json
## ควบคุม: W/S หรือลูกศรขึ้นลง เลือก  E หรือ Enter ยืนยัน  Esc ย้อนกลับ
## ลำดับ: เรา 1 คำสั่ง -> ศัตรูทุกตัวที่ยังมีชีวิตโจมตีทีละตัว -> วนซ้ำ
## ได้ MP คืน: โจมตีปกติ (mp_on_attack) หรือใช้ไอเท็มที่มี "mp"
## แพ้แล้วเริ่มใหม่: HP/MP เต็ม และไอเท็มกลับไปเท่ากับตอนเริ่มสู้

signal finished(won: bool)
signal menu_done(index: int)

const DATA_PATH := "res://data/battle.json"
const ENEMY_UNIT: PackedScene = preload("res://scenes/battle/enemy_unit.tscn")
const GOLD := Color(0.95, 0.78, 0.35, 1)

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
var _menu_enabled: Array = []
var _sel := 0
var _target_candidates: Array = []

@onready var root: Control = $Root
@onready var enemies_box: HBoxContainer = $Root/Enemies
@onready var message: Label = $Root/Message
@onready var menu_panel: PanelContainer = $Root/MenuPanel
@onready var menu_box: VBoxContainer = $Root/MenuPanel/Margin/MenuBox
@onready var name_label: Label = $Root/StatusPanel/Margin/VBox/Name
@onready var hp_bar: ProgressBar = $Root/StatusPanel/Margin/VBox/HpRow/Bar
@onready var hp_value: Label = $Root/StatusPanel/Margin/VBox/HpRow/Value
@onready var mp_bar: ProgressBar = $Root/StatusPanel/Margin/VBox/MpRow/Bar
@onready var mp_value: Label = $Root/StatusPanel/Margin/VBox/MpRow/Value
@onready var status_panel: PanelContainer = $Root/StatusPanel
@onready var banner: Label = $Root/Banner

func _ready() -> void:
	menu_panel.hide()
	banner.hide()
	message.text = ""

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
	for enemy_id in _encounter["enemies"]:
		var unit = ENEMY_UNIT.instantiate()
		enemies_box.add_child(unit)
		unit.setup(_db["enemies"][enemy_id])
		_enemies.append(unit)
	get_tree().paused = true
	_refresh_status()
	await _say(str(_encounter.get("intro", "")), 1.5)
	await _battle_loop()

func _battle_loop() -> void:
	while true:
		await _player_turn()
		if _alive_enemies().is_empty():
			await _win()
			return
		await _enemy_turn()
		if _hp <= 0:
			await _lose()
			return

# ---------------------------------------------------------------- ตาของเรา

func _player_turn() -> void:
	while true:
		message.text = "เลือกคำสั่ง"
		var cmd: int = await _menu(["ATTACK", "SKILLS", "ITEM", "ESCAPE"])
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
					labels.append("%s   MP %d" % [s["name"], int(s["cost"])])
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
				var items: Array = _db.get("items", [])
				if items.is_empty():
					await _say("ไม่มีไอเท็ม", 0.8)
					continue
				var ilabels: Array = []
				var ienabled: Array = []
				for it in items:
					var n := _item_count(it)
					ilabels.append("%s x%d" % [it["name"], n])
					ienabled.append(n > 0)
				var ii: int = await _menu(ilabels, ienabled)
				if ii < 0:
					continue
				var item: Dictionary = items[ii]
				GameState.set_value(_item_key(item), _item_count(item) - 1)
				await _restore(int(item.get("hp", 0)), int(item.get("mp", 0)), "ใช้%s" % item["name"])
				return
			3:
				if bool(_encounter.get("can_escape", false)):
					await _say("หนีสำเร็จ!", 1.0)
					_end(false)
					return
				await _say("หนีไม่ได้!", 1.0)
			_:
				pass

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

func _do_attack(target) -> void:
	var dmg := _roll(int(_db["player"]["attack"]))
	await _say("%s โจมตี %s!" % [name_label.text, target.display_name], 0.5)
	await _hit(target, dmg)
	var gain := mini(int(_db["player"].get("mp_on_attack", 0)), _max_mp - _mp)
	if gain > 0:
		_mp += gain
		_refresh_status()
		_float_text("MP +%d" % gain, status_panel.global_position + Vector2(40, 0), Color(0.5, 0.7, 1, 1))

func _do_skill(skill: Dictionary, target) -> void:
	_mp -= int(skill["cost"])
	_refresh_status()
	await _say("%s ใช้ %s!" % [name_label.text, skill["name"]], 0.6)
	await _hit(target, _roll(int(skill.get("power", 10))))

func _do_self_skill(skill: Dictionary) -> void:
	_mp -= int(skill["cost"])
	_refresh_status()
	await _restore(int(skill.get("heal", 10)), 0, "ใช้ %s" % skill["name"])

func _hit(target, dmg: int) -> void:
	await target.hit_flash()
	_shake(6.0)
	target.take_damage(dmg)
	_float_text(str(dmg), target.global_position + Vector2(95, 90), Color(1, 0.9, 0.3, 1))
	await _wait(0.7)

func _restore(hp_amount: int, mp_amount: int, text: String) -> void:
	var healed := mini(hp_amount, _max_hp - _hp)
	var gained := mini(mp_amount, _max_mp - _mp)
	_hp += healed
	_mp += gained
	_refresh_status()
	var parts: Array = []
	if hp_amount > 0:
		parts.append("HP +%d" % healed)
		_float_text("+%d" % healed, status_panel.global_position + Vector2(120, 0), Color(0.4, 1, 0.5, 1))
	if mp_amount > 0:
		parts.append("MP +%d" % gained)
		_float_text("+%d" % gained, status_panel.global_position + Vector2(200, 0), Color(0.5, 0.7, 1, 1))
	await _say("%s  %s" % [text, "  ".join(parts)], 0.9)

# ---------------------------------------------------------------- ตาศัตรู

func _enemy_turn() -> void:
	for e in _alive_enemies():
		await _say("%s โจมตี!" % e.display_name, 0.4)
		await e.lunge()
		var dmg := _roll(e.attack)
		_hp = maxi(0, _hp - dmg)
		_refresh_status()
		_float_text(str(dmg), status_panel.global_position + Vector2(120, 0), Color(1, 0.4, 0.4, 1))
		await _shake(9.0)
		await _wait(0.4)
		if _hp <= 0:
			return

# ---------------------------------------------------------------- จบการต่อสู้

func _win() -> void:
	banner.text = "VICTORY"
	banner.show()
	GameState.set_value("hp", _hp)
	GameState.set_value("mp", _mp)
	var flag := str(_encounter.get("flag", ""))
	if flag != "":
		GameState.set_flag(flag)
	await _wait(1.8)
	_end(true)

func _lose() -> void:
	banner.text = "DEFEAT"
	banner.show()
	GameState.set_value("hp", _max_hp)
	GameState.set_value("mp", _max_mp)
	for key in _items_at_start:
		GameState.set_value(key, _items_at_start[key])
	await _wait(2.0)
	get_tree().paused = false
	finished.emit(false)
	get_tree().reload_current_scene()

func _end(won: bool) -> void:
	get_tree().paused = false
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
		l.add_theme_font_size_override("font_size", 20)
		menu_box.add_child(l)
		_menu_labels.append(l)
		_menu_enabled.append(enabled[i] if i < enabled.size() else true)
	_sel = 0
	_refresh_menu()
	menu_panel.show()
	_menu_open = true
	var result: int = await menu_done
	_menu_open = false
	menu_panel.hide()
	return result

func _refresh_menu() -> void:
	for i in _menu_labels.size():
		var l: Label = _menu_labels[i]
		var selected := i == _sel
		var txt := str(l.text).trim_prefix("▶ ")
		l.text = ("▶ " if selected else "") + txt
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

func _unhandled_input(event: InputEvent) -> void:
	if not _menu_open:
		return
	if event.is_action_pressed("move_up") or event.is_action_pressed("move_left"):
		_move_sel(-1)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("move_right"):
		_move_sel(1)
	elif event.is_action_pressed("interact"):
		if _menu_enabled[_sel]:
			menu_done.emit(_sel)
		else:
			message.text = "ใช้ไม่ได้ (MP ไม่พอหรือของหมด)"
	elif event.is_action_pressed("ui_cancel"):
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

func _refresh_status() -> void:
	hp_bar.max_value = _max_hp
	hp_bar.value = _hp
	hp_value.text = "%d/%d" % [_hp, _max_hp]
	mp_bar.max_value = _max_mp
	mp_bar.value = _mp
	mp_value.text = "%d/%d" % [_mp, _max_mp]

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
