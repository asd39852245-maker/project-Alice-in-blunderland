extends Control
## หน้าจอดวลน้ำชากับ The boy ตัวปลอม (v2: ฉากวาดจริง หลอดแก้ว แจกันกุหลาบ เศษหน้ากาก ถ้วยชาจริง)
## กติกาทั้งหมดอยู่ใน scripts/tea_duel_logic.gd ตัวเลขอยู่ใน data/tea_duel.json
## ภาพทั้งหมดอยู่ใน assets/minigame/tea_duel/ (วาดด้วยสคริปต์ tools/pixel/tea_duel_*.gd)
## ควบคุม: เมาส์คลิก หรือ ลูกศร/WASD เลื่อน แล้วกด E / Enter ยืนยัน  Esc ยกเลิกการเลือกเป้าของไอเทม / ปิดวิธีเล่น
## จบเกม: ชนะ (ทุกแบบ) ครั้งแรกจะได้นาฬิกาพกและตั้งธง tea_watch_given แล้วกลับห้องหมากรุก

signal finished(ending: String)

const Logic := preload("res://scripts/tea_duel_logic.gd")
const RoomMotion := preload("res://scripts/tea_room_motion.gd")
const ART := "res://assets/minigame/tea_duel/"
const RETURN_SCENE := "res://scenes/part2/checker_room.tscn"
const RETURN_SPAWN := "Spawn_FromTea"
const HELP_FLAG := "tea_duel_help_seen"
const GOLD := Color(0.95, 0.8, 0.42)
const INK := Color(0.96, 0.92, 0.84)
const DIM := Color(0.66, 0.6, 0.68)
const PAPER_INK := Color(0.17, 0.11, 0.09)
const ALICE_COL := Color(0.72, 0.55, 1.0)
const BOY_COL := Color(1.0, 0.42, 0.42)
const REVEAL_SECONDS := 1.8
const BACK_TEXT := "เดินกลับไปห้องหมากรุก"
const LOSE_BACK_TEXT := "ย้อนกลับไปจุดเซฟ"
const ITEMS_PATH := "res://data/items.json"

## จุดค้นในฉาก (พิกัดบนภาพพื้นหลัง 960x540)
const SPOTS := {
	"cabinet": Rect2(62, 34, 132, 262),
	"side_table": Rect2(208, 176, 104, 120),
	"clock_shelf": Rect2(646, 86, 120, 92),
	"empty_chair": Rect2(770, 70, 132, 226),
	"teapot": Rect2(778, 328, 148, 112),
}
const CUP_Y := 312
const BUST_POS := Vector2(350, 34)
## ลักษณะที่มองเห็นของถ้วย: ข้อความใบ้ -> [ภาพถ้วย, ภาพซ้อน]
const HINT_LOOK := {
	"ใสจนเห็นก้นถ้วย": ["water", ""],
	"ไม่มีกลิ่นอะไรเลย": ["murky", ""],
	"สีน้ำตาลเข้ม": ["black", ""],
	"กลิ่นชาธรรมดา": ["murky", "smell"],
	"มีกลีบกุหลาบลอยอยู่": ["murky", "petal"],
	"กลิ่นหวานฉุน": ["murky", "smell_sweet"],
	"ไอน้ำลอยลงพื้น": ["murky", "steam"],
	"ก้อนน้ำตาลไม่ละลาย": ["murky", "sugar"],
	"ปิดฝาอยู่": ["lid", ""],
}
const TEA_ORDER := ["water", "black", "rose", "ink"]
const TEA_SHORT := {"water": "น้ำอุ่น", "black": "ชาดำ", "rose": "ชากุหลาบ", "ink": "ชาหมึก"}
const HELP_LINES := [
	"ผลัดกันดื่มทีละถ้วย อลิซเลือกก่อน แล้วเขาเลือกจากถ้วยที่เหลือ",
	"ชาแต่ละแบบเพิ่มความเพี้ยนไม่เท่ากัน ดูที่เมนูชามุมซ้ายบน",
	"หลอดของใครล้นก่อน คนนั้นแพ้รอบนั้น",
	"อลิซแพ้รอบ: กุหลาบร่วง 1 ดอก  หมด 3 ดอก = แพ้",
	"เขาแพ้รอบ: หน้ากากร้าว 1 ชิ้น  ครบ 3 ชิ้น = ชนะ",
	"ดูถ้วยให้ดี: สี กลีบกุหลาบ ไอน้ำ ก้อนน้ำตาล กลิ่น บอกว่าเป็นชาอะไร",
	"ทุก 3 ถ้วยที่เขาดื่ม เขาจะเปลี่ยนกติกา 1 ข้อ ข้อเก่าเลิกใช้ มีผลทีละข้อ",
	"ช่วงพัก: คลิกของในห้องเพื่อค้นหาไอเทมและเบาะแส",
	"ปุ่ม: WASD/ลูกศร เลื่อน · E เลือก · Esc ยกเลิก หรือเปิดหน้านี้อีกครั้ง",
]

var game: Logic
var _target_item := ""          ## ไอเทมที่รอเลือกถ้วยเป้าหมาย
var _busy := false              ## ระหว่างเฉลยถ้วย กดอะไรไม่ได้
var _reveal: Dictionary = {}    ## ผลตาที่เพิ่งดื่ม ใช้โชว์ตอนเฉลย
var _reveal_cups: Array = []
var _clock_left := 0.0
var _log_all: Array = []
var _rewarded := false
var _hover_text := ""
var _hover_owner: Control = null
var _seen_rules := 0
var _rule_box: Control          ## การ์ดกติกาใหม่ที่กำลังโชว์อยู่
var _tex: Dictionary = {}

var _room: RoomMotion           ## ของที่ขยับเองในห้อง (เมฆ ม่าน เปลวเทียน นาฬิกา)
var _bust: TextureRect
var _blink: TextureRect
var _alive := 0.0
var _blink_at := 2.5
var _roses_shown := -1
var _alice_bar: TextureProgressBar
var _alice_val: Label
var _vase: TextureRect
var _boy_bar: TextureProgressBar
var _boy_val: Label
var _shards: HBoxContainer
var _bubble: PanelContainer
var _speech: Label
var _menu_rows: Dictionary = {}
var _round_label: Label
var _cups_box: Control
var _clock: Label
var _items_box: HBoxContainer
var _rules_box: HBoxContainer
var _rule_next: Label
var _log: Label
var _hint: Label
var _break_panel: PanelContainer
var _break_title: Label
var _tail: TextureRect
var _spots_box: Control
var _clues_label: Label
var _start_btn: Button
var _expose_btn: Button
var _over_shade: ColorRect
var _over_panel: PanelContainer
var _over_title: Label
var _over_text: Label
var _over_back: Button
var _key_box: Control           ## นาฬิกาพกที่เด้งขึ้นมาตอนชนะครั้งแรก
var _key_glow: TextureRect
var _key_new := false
var _ending_shown := false      ## เล่นแอนิเมชันหน้าจบแค่ครั้งเดียวต่อเกม
var _lose: Control              ## หน้าจอแพ้: มืดทั้งจอ ตัวปลอมบ่นใส่อลิซ
var _lose_bg: ColorRect
var _lose_glow: TextureRect
var _lose_face: TextureRect
var _lose_title: Label
var _lose_text: Label
var _lose_note: Label
var _lose_back: Button
var _end_tw: Tween
var _face_tw: Tween
var _help_btn: Button
var _loop_tws: Array[Tween] = []
var _help: PanelContainer
var _help_close: Button
var _help_leave: Button
var _help_shade: ColorRect
var _fx: Control                ## ชั้นบนสุดสำหรับตัวเลขลอย ป้ายผล การ์ดกติกาใหม่

func _ready() -> void:
	add_to_group("no_hud")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	game = Logic.new()
	game.new_game()
	_refresh()
	if is_instance_valid(GameState) and not GameState.has_flag(HELP_FLAG):
		_show_help(true)
	if is_instance_valid(AudioManager):
		AudioManager.play_music("parlor")

# ------------------------------------------------------------------ helpers

func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(ART + name + ".png")
	return _tex[name]

func _nine(name: String, m: int, pad := -1, my := -1) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex(name)
	s.set_texture_margin_all(m)
	s.set_content_margin_all(m if pad < 0 else pad)
	if my >= 0:
		s.texture_margin_top = my
		s.texture_margin_bottom = my
	if name == "frame_panel":
		# repeat the briar instead of stretching it
		s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	elif name.begins_with("btn_") or (name == "frame_tag" and pad > 8):
		s.content_margin_left = 14
		s.content_margin_right = 14
	return s

func _label(text := "", fsize := 14, color := INK, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.06, 0.9))
		l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _pic(name: String, pos: Vector2, parent: Node = self) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(name)
	t.position = pos
	t.size = t.texture.get_size()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## Size the speech bubble to the wrapped text. The label's height is set from its
## own line count at the fixed 216px width, so a line that wraps grows the bubble
## instead of spilling past its bottom edge.
func _fit_bubble() -> void:
	_speech.size.x = 216.0
	var lines := maxi(_speech.get_line_count(), 1)
	var h := lines * _speech.get_line_height() + (lines - 1) * _speech.get_theme_constant("line_spacing")
	_speech.custom_minimum_size = Vector2(216, h)
	_bubble.size = Vector2.ZERO
	_bubble.reset_size()
	_tail.visible = _bubble.visible
	_tail.position = _bubble.position + Vector2(14, _bubble.size.y - 3)

## Icon of an inventory item, from the same data the inventory uses.
func _item_icon(id: String) -> Texture2D:
	var f := FileAccess.open(ITEMS_PATH, FileAccess.READ)
	if f == null:
		return null
	var db: Variant = JSON.parse_string(f.get_as_text())
	if not db is Dictionary or not (db as Dictionary).has(id):
		return null
	var path := str((db[id] as Dictionary).get("icon", ""))
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null

func _panel(style: StyleBox, pos: Vector2, psize: Vector2, parent: Node = self) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.size = psize
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p

func _brass(b: Button, fsize := 14) -> void:
	b.add_theme_stylebox_override("normal", _nine("btn_normal", 16, 8, 13))
	b.add_theme_stylebox_override("hover", _nine("btn_hover", 16, 8, 13))
	b.add_theme_stylebox_override("focus", _nine("btn_hover", 16, 8, 13))
	b.add_theme_stylebox_override("pressed", _nine("btn_pressed", 16, 8, 13))
	b.add_theme_stylebox_override("disabled", _nine("btn_disabled", 16, 8, 13))
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", Color(0.93, 0.87, 0.74))
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.45))

func _glow_box(col: Color) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex("glow")
	s.modulate_color = col
	return s

func _hoverable(c: Control, text: String) -> void:
	c.tooltip_text = text
	var on := func() -> void:
		_hover_text = text
		_hover_owner = c
		_update_hint()
	var off := func() -> void:
		if _hover_owner == c:
			_hover_text = ""
			_hover_owner = null
			_update_hint()
	c.mouse_entered.connect(on)
	c.mouse_exited.connect(off)
	# keyboard / pad users get the same text when the control takes focus
	c.focus_entered.connect(on)
	c.focus_exited.connect(off)

# ------------------------------------------------------------------ build

func _build() -> void:
	var th := Theme.new()
	th.set_stylebox("panel", "TooltipPanel", _nine("frame_tag", 18, 9, 9))
	th.set_color("font_color", "TooltipLabel", PAPER_INK)
	th.set_font_size("font_size", "TooltipLabel", 13)
	theme = th

	_pic("tea_bg", Vector2.ZERO)
	_room = RoomMotion.new()
	add_child(_room)
	_bust = _pic("boy_bust_0", BUST_POS)
	_blink = _pic("boy_blink", Vector2.ZERO, _bust)
	_blink.visible = false
	_pic("tea_table_front", Vector2(0, 294))
	_room.strip("pot_steam", Vector2(760, 290), self, 7.0)  # out of the spout
	_pic("teapot_silver", Vector2(772, 324))

	# --- meters: Alice left (purple), him right (red) ---
	_alice_bar = _tube("gauge_fill_alice", Vector2(10, 40))
	var an := _label("อลิซ", 14, ALICE_COL)
	an.position = Vector2(0, 16)
	an.size = Vector2(64, 20)
	an.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(an)
	_alice_val = _label("", 13, INK)
	_alice_val.position = Vector2(0, 282)
	_alice_val.size = Vector2(64, 18)
	_alice_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_alice_val)
	_hoverable(_alice_bar, "ความเพี้ยนของอลิซ ถ้าล้นหลอด อลิซแพ้รอบนี้และเสียกุหลาบ 1 ดอก")

	_boy_bar = _tube("gauge_fill_boy", Vector2(906, 40))
	var bn := _label("The boy?", 14, BOY_COL)
	bn.position = Vector2(872, 16)
	bn.size = Vector2(86, 20)
	bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(bn)
	_boy_val = _label("", 13, INK)
	_boy_val.position = Vector2(896, 282)
	_boy_val.size = Vector2(64, 18)
	_boy_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_boy_val)
	_hoverable(_boy_bar, "ความเพี้ยนของเขา ถ้าล้นหลอด หน้ากากของเขาร้าว 1 ชิ้น")

	# roses (Alice's lives) and mask shards (his)
	_vase = _pic("rose_vase_3", Vector2(26, 304))
	_vase.material = ShaderMaterial.new()
	_vase.material.shader = preload("res://shaders/tea_sway.gdshader")
	_vase.mouse_filter = Control.MOUSE_FILTER_PASS
	_hoverable(_vase, "กุหลาบของอลิซ: แพ้รอบละ 1 ดอก ถ้าร่วงหมดคือแพ้")
	_shards = HBoxContainer.new()
	_shards.position = Vector2(866, 304)
	_shards.add_theme_constant_override("separation", 2)
	_shards.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_shards)
	_hoverable(_shards, "เศษหน้ากาก: ทำให้หลอดของเขาล้นครบ 3 ครั้งเพื่อชนะ")

	# tea menu (what each tea does, and how many are on the table)
	var menu := _panel(_nine("frame_paper", 26, 8), Vector2(198, 22), Vector2(116, 0))
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 0)
	menu.add_child(mv)
	var mt := _label("เมนูชา", 13, Color(0.42, 0.16, 0.12), false)
	mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(mt)
	for t: String in TEA_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		mv.add_child(row)
		var ic := TextureRect.new()
		ic.texture = tex("tea_icon_" + t)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", -4)
		row.add_child(nv)
		var nm := _label(TEA_SHORT[t], 11, PAPER_INK, false)
		nv.add_child(nm)
		var vh := HBoxContainer.new()
		vh.add_theme_constant_override("separation", 6)
		nv.add_child(vh)
		var vl := _label("", 12, PAPER_INK, false)
		vh.add_child(vl)
		var cnt := _label("", 12, Color(0.42, 0.16, 0.12), false)
		vh.add_child(cnt)
		_menu_rows[t] = {"row": row, "value": vl, "count": cnt}
	_hoverable(menu, "ชาแต่ละแบบเพิ่มความเพี้ยนเท่าไร  ×N = มีกี่ถ้วยบนโต๊ะ (ไม่นับของแขก)")

	_round_label = _label("", 13, GOLD)
	_round_label.position = Vector2(380, 2)
	_round_label.size = Vector2(200, 18)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_round_label)

	# speech bubble next to his head
	# Thai fonts keep room above the line for upper vowels, so the text needs less
	# padding on top and more below to look centred (and descenders stay inside)
	var bub := _nine("bubble", 20, 12)
	bub.content_margin_top = 6
	bub.content_margin_bottom = 12
	_bubble = _panel(bub, Vector2(560, 18), Vector2(240, 0))
	_speech = _label("", 13, PAPER_INK, false)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.custom_minimum_size = Vector2(216, 0)
	_bubble.add_child(_speech)
	# tail under the bubble's lower-left corner, pointing down-left at his face
	_tail = _pic("bubble_tail", Vector2(574, 40))

	# clock-rule timer under the mantel clock
	_clock = _label("", 18, Color(1.0, 0.45, 0.42))
	_clock.position = Vector2(650, 180)
	_clock.size = Vector2(110, 24)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_clock)

	# cups (positioned by _build_cups)
	_cups_box = Control.new()
	_cups_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cups_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cups_box)

	# --- bottom strip: items | what to do + log | his rules ---
	var ip := _panel(_nine("frame_panel", 28, 10), Vector2(6, 448), Vector2(266, 88))
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 2)
	ip.add_child(iv)
	iv.add_child(_label("ของในมือ (ใช้ได้ตาละ 1 ชิ้น)", 12, GOLD))
	_items_box = HBoxContainer.new()
	_items_box.add_theme_constant_override("separation", 0)
	iv.add_child(_items_box)

	var lp := _panel(_nine("frame_panel", 28, 10), Vector2(278, 448), Vector2(388, 88))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	lp.add_child(lv)
	_hint = _label("", 14, GOLD)
	_hint.clip_text = true
	_hint.custom_minimum_size = Vector2(368, 0)
	lv.add_child(_hint)
	_log = _label("", 12, INK, false)
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.custom_minimum_size = Vector2(368, 50)
	_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_log.clip_text = true
	lv.add_child(_log)

	var rp := _panel(_nine("frame_panel", 28, 10), Vector2(672, 448), Vector2(282, 88))
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	rp.add_child(rv)
	var rh := HBoxContainer.new()
	rv.add_child(rh)
	rh.add_child(_label("กติกาของเขา", 12, GOLD))
	_rule_next = _label("", 11, DIM)
	_rule_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rule_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rh.add_child(_rule_next)
	_rules_box = HBoxContainer.new()
	_rules_box.add_theme_constant_override("separation", 7)
	_rules_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_child(_rules_box)

	# --- explore break: hotspots in the room + a clue notebook on the table ---
	_spots_box = Control.new()
	_spots_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_spots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_spots_box)
	_break_panel = _panel(_nine("frame_paper_big", 26, 12), Vector2(196, 300), Vector2(568, 0))
	var bk := VBoxContainer.new()
	bk.add_theme_constant_override("separation", 2)
	_break_panel.add_child(bk)
	_break_title = _label("", 16, Color(0.45, 0.1, 0.12), false)
	_break_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bk.add_child(_break_title)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	bk.add_child(bh)
	var nb := TextureRect.new()
	nb.texture = tex("icon_notebook")
	nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(nb)
	_clues_label = _label("", 13, PAPER_INK, false)
	_clues_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clues_label.custom_minimum_size = Vector2(490, 0)
	_clues_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# ฟอนต์ไทย (Noto Sans Thai) เว้นบรรทัดสูง บีบลงนิดให้สมุดเบาะแสครบ 5 ข้อยังอยู่บนโต๊ะ สระล่างไม่โดนตัดเพราะไม่ได้ clip
	_clues_label.add_theme_constant_override("line_spacing", -4)
	bh.add_child(_clues_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bk.add_child(row)
	_start_btn = Button.new()
	_brass(_start_btn, 15)
	_start_btn.pressed.connect(_on_start_round)
	row.add_child(_start_btn)
	_expose_btn = Button.new()
	_brass(_expose_btn, 14)
	_expose_btn.text = "เปิดโปงเขา: \"นายไม่ใช่ The boy\""
	_expose_btn.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
	_expose_btn.pressed.connect(_on_expose)
	row.add_child(_expose_btn)

	# --- ending ---
	_over_shade = ColorRect.new()
	_over_shade.color = Color(0.02, 0.01, 0.03, 0.55)
	_over_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_over_shade)
	_over_panel = _panel(_nine("frame_paper_big", 26, 20), Vector2(220, 150), Vector2(520, 0))
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 10)
	_over_panel.add_child(ov)
	_over_title = _label("", 22, Color(0.45, 0.1, 0.12), false)
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_over_title)
	_over_text = _label("", 14, PAPER_INK, false)
	_over_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_over_text.custom_minimum_size = Vector2(484, 0)
	ov.add_child(_over_text)
	var orow := HBoxContainer.new()
	orow.add_theme_constant_override("separation", 14)
	orow.alignment = BoxContainer.ALIGNMENT_CENTER
	ov.add_child(orow)
	_over_back = Button.new()
	_over_back.text = BACK_TEXT
	_brass(_over_back)
	_over_back.pressed.connect(_on_back)
	orow.add_child(_over_back)

	# key reveal above the ending panel (first win only)
	_key_box = Control.new()
	_key_box.position = Vector2(400, 14)
	_key_box.size = Vector2(160, 132)
	_key_box.pivot_offset = Vector2(80, 56)
	_key_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_box.visible = false
	add_child(_key_box)
	_key_glow = _pic("glow", Vector2(16, -8), _key_box)
	_key_glow.size = Vector2(128, 128)
	_key_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_key_glow.pivot_offset = Vector2(64, 64)
	_key_glow.modulate = Color(1.0, 0.82, 0.4, 0.9)
	var key := TextureRect.new()
	key.texture = _item_icon("pocket_watch")
	key.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key.position = Vector2(32, 8)
	key.size = Vector2(96, 96)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.name = "Key"
	_key_box.add_child(key)
	var kl := _label("ได้รับ: นาฬิกาพก", 16, GOLD)
	kl.position = Vector2(-20, 104)
	kl.size = Vector2(200, 26)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_box.add_child(kl)

	# --- lose screen: black-out, his face up close, a taunt typed out in his voice ---
	_lose = Control.new()
	_lose.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lose.mouse_filter = Control.MOUSE_FILTER_STOP
	_lose.visible = false
	add_child(_lose)
	_lose_bg = ColorRect.new()
	_lose_bg.color = Color(0.015, 0.0, 0.02, 0.95)
	_lose_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lose_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lose.add_child(_lose_bg)
	_lose_glow = _pic("glow", Vector2(230, -40), _lose)
	_lose_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lose_glow.size = Vector2(500, 440)
	_lose_glow.modulate = Color(0.85, 0.04, 0.08, 0.5)
	_lose_face = _pic("boy_bust_0", Vector2(350, 58), _lose)
	_lose_face.pivot_offset = _lose_face.size * 0.5
	_lose_title = _label("", 38, Color(0.86, 0.1, 0.12))
	_lose_title.add_theme_constant_override("outline_size", 8)
	_lose_title.position = Vector2(0, 14)
	_lose_title.size = Vector2(960, 56)
	_lose_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lose.add_child(_lose_title)
	_lose_text = _label("", 20, Color(0.96, 0.88, 0.9))
	_lose_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lose_text.position = Vector2(120, 344)
	_lose_text.size = Vector2(720, 0)
	_lose_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lose.add_child(_lose_text)
	_lose_note = _label("", 13, Color(0.62, 0.55, 0.62))
	_lose_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lose_note.position = Vector2(160, 398)
	_lose_note.size = Vector2(640, 0)
	_lose_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lose.add_child(_lose_note)
	_lose_back = Button.new()
	_lose_back.text = LOSE_BACK_TEXT
	_brass(_lose_back, 15)
	_lose_back.pressed.connect(_on_lose_back)
	_lose.add_child(_lose_back)
	_lose_back.reset_size()
	_lose_back.position = Vector2(480 - _lose_back.size.x * 0.5, 478)

	# --- how to play (opens once by itself, then from the ? button or Esc) ---
	# full-screen shade: while help is open nothing behind it can be clicked
	_help_shade = ColorRect.new()
	_help_shade.color = Color(0.03, 0.01, 0.05, 0.55)
	_help_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_help_shade.visible = false
	add_child(_help_shade)
	var qb := Button.new()
	qb.text = "?"
	_brass(qb, 15)
	qb.position = Vector2(820, 4)
	qb.size = Vector2(40, 0)
	qb.focus_mode = Control.FOCUS_NONE
	qb.tooltip_text = "วิธีเล่น"
	qb.pressed.connect(func() -> void: _show_help(not _help.visible))
	add_child(qb)
	_help_btn = qb
	_help = _panel(_nine("frame_paper_big", 26, 20), Vector2(170, 60), Vector2(620, 0))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 3)
	_help.add_child(hv)
	var ht := _label("วิธีเล่น: ดวลน้ำชา", 18, Color(0.45, 0.1, 0.12), false)
	ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(ht)
	for s: String in HELP_LINES:
		var hl := _label("•  " + s, 13, PAPER_INK, false)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.custom_minimum_size = Vector2(584, 0)
		hv.add_child(hl)
	var hrow := HBoxContainer.new()
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_theme_constant_override("separation", 16)
	hv.add_child(hrow)
	_help_close = Button.new()
	_help_close.text = "เข้าใจแล้ว"
	_brass(_help_close, 14)
	_help_close.pressed.connect(func() -> void: _show_help(false))
	hrow.add_child(_help_close)
	# a way out mid-duel (no reward); the pause menu is off in this scene
	_help_leave = Button.new()
	_help_leave.text = "ลุกจากโต๊ะ (กลับห้องหมากรุก)"
	_brass(_help_leave, 13)
	_help_leave.pressed.connect(_on_back)
	hrow.add_child(_help_leave)
	_help.visible = false

	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)

func _tube(fill: String, pos: Vector2) -> TextureProgressBar:
	var b := TextureProgressBar.new()
	b.texture_under = tex("gauge_under")
	b.texture_over = tex("gauge_over")
	b.texture_progress = tex(fill)
	b.texture_progress_offset = Vector2(10, 22)
	b.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP
	b.position = pos
	b.step = 0.01
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(b)
	return b

# ------------------------------------------------------------------ refresh

func _refresh() -> void:
	_set_meter(_alice_bar, game.alice)
	_set_meter(_boy_bar, game.boy)
	_alice_val.text = "%d / %d" % [game.alice, game.max_meter]
	_boy_val.text = "%d / %d" % [game.boy, game.max_meter]
	_alice_val.add_theme_color_override("font_color", BOY_COL if game.alice >= game.max_meter - 5 else INK)
	_boy_val.add_theme_color_override("font_color", BOY_COL if game.boy >= game.max_meter - 5 else INK)
	_vase.texture = tex("rose_vase_%d" % clampi(game.roses, 0, 3))
	if game.roses < _roses_shown:
		_drop_petals(game.roses)
	_roses_shown = game.roses
	for ch in _shards.get_children():
		ch.queue_free()
	for i in int(game.db.get("cracks_to_win", 3)):
		var s := TextureRect.new()
		s.texture = tex("shard_full" if i < game.cracks else "shard_empty")
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shards.add_child(s)
	_bust.texture = tex("boy_bust_%d" % clampi(game.cracks, 0, 3))

	_speech.text = game.boy_line
	_bubble.visible = game.boy_line != "" and game.phase != "over"
	_fit_bubble()

	for s in game.log_lines:
		_log_all.append(s)
	game.log_lines.clear()
	_log.text = "\n".join(PackedStringArray(_log_all.slice(maxi(_log_all.size() - 3, 0))))
	# long lines wrap; skip the oldest wrapped lines so the newest one is always visible
	_log.lines_skipped = 0
	_log.lines_skipped = maxi(_log.get_line_count() - _log.get_visible_line_count(), 0)

	_round_label.text = ("รอบที่ %d" % game.rounds_played) if game.rounds_played > 0 and game.phase == "turn" else ""
	_build_menu()
	_build_cups()
	_build_items()
	_build_rules()
	_update_hint()
	_clock.visible = game.phase == "turn" and game.has_rule("clock") and not _busy

	var brk: bool = game.phase == "break" and not _busy
	_break_panel.visible = brk
	_spots_box.visible = brk
	if brk:
		_build_break()
	var over: bool = game.phase == "over" and not _busy
	var lost := over and game.ending == "lose"
	_over_panel.visible = over and not lost
	_over_shade.visible = _over_panel.visible
	_lose.visible = lost
	_help_btn.visible = not lost   # nothing breaks the mood of the lose screen
	_key_box.visible = _over_panel.visible and _key_new
	if over:
		if is_instance_valid(_rule_box):
			_rule_box.queue_free()   # การ์ดจากถ้วยก่อนหน้าอาจยังค้างอยู่
		_build_over()
	_focus_first()

func _set_meter(b: TextureProgressBar, v: int) -> void:
	b.max_value = game.max_meter
	var target := float(mini(v, game.max_meter))
	if not is_inside_tree() or absf(b.value - target) < 0.01:
		b.value = target
	else:
		var tw := b.create_tween()
		tw.tween_property(b, "value", target, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	b.tint_progress = Color(1.35, 1.1, 1.1) if v >= game.max_meter else Color.WHITE

func _update_hint() -> void:
	if _hint == null or game == null:
		return
	# hover text belongs to a control; drop it once that control is gone or hidden
	if _hover_text != "" and (not is_instance_valid(_hover_owner) or _hover_owner.is_queued_for_deletion() or not _hover_owner.is_visible_in_tree()):
		_hover_text = ""
	var t := ""
	if _target_item != "":
		t = "เลือกถ้วยที่จะใช้%s  (Esc ยกเลิก)" % game.item_name(_target_item)
	elif _busy and not _reveal.is_empty():
		t = _reveal_text()
	elif _hover_text != "":
		t = _hover_text
	elif game.phase == "turn" and not _busy:
		t = "เลือกถ้วยที่จะดื่ม"
	elif game.phase == "break":
		t = "คลิกของในห้องเพื่อค้น หรือนั่งลงที่โต๊ะ"
	_hint.text = t
	_fit(_hint, [14, 13, 12, 11], 366.0)

## shrink a one-line label until its text fits the width
func _fit(l: Label, sizes: Array, width: float) -> void:
	var font := l.get_theme_font("font")
	for s: int in sizes:
		if font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= width:
			l.add_theme_font_size_override("font_size", s)
			return
	l.add_theme_font_size_override("font_size", int(sizes[-1]))

func _reveal_text() -> String:
	var parts: Array = []
	if bool(_reveal.get("spun", false)):
		parts.append("โต๊ะหมุน!")
	if bool(_reveal.get("swapped", false)):
		parts.append("สลับถ้วยด้วยฝาครอบ!")
	var a: Dictionary = _reveal_cups[int(_reveal["alice_cup"])]
	var b: Dictionary = _reveal_cups[int(_reveal["boy_cup"])]
	parts.append("อลิซ %+d · เขา %+d" % [int(a["value"]), int(b["value"])])
	return "   ".join(PackedStringArray(parts))

func _build_menu() -> void:
	var counts := {}
	if game.phase == "turn":
		for c in game.cups:
			if not c["guest"]:
				counts[c["tea"]] = int(counts.get(c["tea"], 0)) + 1
	for t: String in TEA_ORDER:
		var r: Dictionary = _menu_rows[t]
		var v := int((game.db["teas"][t] as Dictionary).get("value", 0))
		var vl: Label = r["value"]
		vl.text = "%+d" % v
		vl.add_theme_color_override("font_color", Color(0.1, 0.32, 0.5) if v < 0 else (Color(0.55, 0.08, 0.1) if v >= 5 else PAPER_INK))
		var n := int(counts.get(t, 0))
		(r["count"] as Label).text = ("×%d" % n) if n > 0 else ""
		(r["row"] as Control).modulate = Color(1, 1, 1, 1.0 if (game.phase != "turn" or n > 0) else 0.45)

## ภาพถ้วยที่ผู้เล่นเห็น: [ภาพถ้วย, ภาพซ้อน]
func _cup_look(c: Dictionary, open: bool) -> Array:
	if open:
		return [str(c["tea"]), ""]
	if c["guest"]:
		return ["guest_lid", ""]
	return HINT_LOOK.get(str(c["hint"]), ["murky", ""])

func _cup_tag(c: Dictionary, i: int, open: bool) -> String:
	var head := "แขก" if c["guest"] else str(i + 1)
	var body := ""
	if open:
		body = "%s %+d" % [TEA_SHORT.get(str(c["tea"]), game.tea_name(str(c["tea"]))), int(c["value"])]
	elif str(c["hint"]) != "":
		body = str(c["hint"])
	else:
		body = "ไม่รู้ว่าเป็นชาอะไร" if c["guest"] else "มองไม่ชัด"
	if c["diluted"]:
		body += " (จาง)"
	return head + " · " + body

func _build_cups() -> void:
	for ch in _cups_box.get_children():
		ch.queue_free()
	var show: Array = _reveal_cups if _busy else game.cups
	if game.phase != "turn" and not _busy:
		return
	var n := show.size()
	var gap := 180.0 if n <= 3 else 150.0
	var x0 := 470.0 - gap * (n - 1) * 0.5
	for i in n:
		var c: Dictionary = show[i]
		var open: bool = _busy or bool(c["known"])
		var look := _cup_look(c, open)
		var b := Button.new()
		b.position = Vector2(x0 + gap * i - 75, CUP_Y)
		b.size = Vector2(150, 128)
		b.focus_mode = Control.FOCUS_ALL
		var target_mode := _target_item != ""
		b.add_theme_stylebox_override("normal", _glow_box(Color(0.8, 0.65, 1.0, 0.7)) if target_mode else StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", _glow_box(Color(1.0, 0.85, 0.5, 0.55)))
		b.add_theme_stylebox_override("focus", _glow_box(Color(1.0, 0.85, 0.5, 0.55)))
		b.add_theme_stylebox_override("pressed", _glow_box(Color(1.0, 0.9, 0.6, 0.8)))
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		b.disabled = _busy
		b.pressed.connect(_on_cup.bind(i))
		_cups_box.add_child(b)
		var cup_name := "cup_" + str(look[0])
		if c["guest"] and not open:
			cup_name = "cup_guest_lid"
		var cup := _pic(cup_name, Vector2(15, 0), b)
		if not cup_name.ends_with("lid"):
			_room.strip("tea_shine", Vector2(0, -10), cup, 7.0, i * 4.0)
		var ov := str(look[1])
		if ov != "":
			_overlay(cup, ov)
		if c["diluted"]:
			var k := _pic("item_kettle", Vector2(88, 40), b)
			k.scale = Vector2(0.5, 0.5)
		if target_mode and not _busy:
			# the held item hovers over every cup it can be used on
			var hold := _pic("item_" + _target_item, Vector2(56, -12), b)
			hold.name = "TargetIcon"
			hold.scale = Vector2(0.75, 0.75)
			var tw := hold.create_tween().set_loops()
			tw.tween_property(hold, "position:y", -20.0, 0.45).set_trans(Tween.TRANS_SINE)
			tw.tween_property(hold, "position:y", -12.0, 0.45).set_trans(Tween.TRANS_SINE)
		var tag_w := minf(150.0, gap - 10.0)
		var tag := _panel(_nine("frame_tag", 18, 4, 9), Vector2((150.0 - tag_w) * 0.5, 100), Vector2(tag_w, 0), b)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.name = "Tag"
		var tl := _label(_cup_tag(c, i, open), 12 if n <= 3 else 11, PAPER_INK, false)
		tl.name = "Text"
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.custom_minimum_size = Vector2(tag_w - 8.0, 0)
		_fit(tl, [12, 11, 10] if n <= 3 else [11, 10], tag_w - 10.0)
		tl.clip_text = true
		tag.add_child(tl)
		b.set_meta("tag", tl.text)
		if _busy:
			var mark := ""
			var col := DIM
			if i == int(_reveal.get("alice_cup", -1)):
				mark = "▼ อลิซดื่ม"
				col = ALICE_COL
			elif i == int(_reveal.get("boy_cup", -1)):
				mark = "▼ เขาดื่ม"
				col = BOY_COL
			if mark == "":
				b.modulate = Color(1, 1, 1, 0.45)
			else:
				var ml := _label(mark, 14, col)
				ml.position = Vector2(0, -22)
				ml.size = Vector2(150, 20)
				ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.add_child(ml)
			b.set_meta("tag", tl.text + " " + mark)

## ของที่อยู่ในถ้วย ตามจุดสังเกต (แถบภาพ 12 เฟรม ขนาด 120x112 วางเหนือภาพถ้วย 10 จุด)
func _overlay(cup: TextureRect, id: String) -> void:
	var pic := "tell_smell" if id == "smell_sweet" else "tell_" + id
	var s := _room.strip(pic, Vector2(0, -10), cup, 8.0, cup.get_parent().get_index() * 5.0)
	match id:
		"smell":
			s.modulate = Color(0.93, 0.80, 0.60, 0.85)
		"smell_sweet":
			s.modulate = Color(1.0, 0.58, 0.80)

func _build_items() -> void:
	for ch in _items_box.get_children():
		ch.queue_free()
	var shown: Array = []
	for id in game.items:
		if id not in shown:
			shown.append(id)
	for slot in int(game.db.get("max_items", 5)):
		var b := Button.new()
		b.custom_minimum_size = Vector2(49, 50)
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", _glow_box(Color(1.0, 0.85, 0.5, 0.5)))
		b.add_theme_stylebox_override("focus", _glow_box(Color(1.0, 0.85, 0.5, 0.5)))
		b.add_theme_stylebox_override("pressed", _glow_box(Color(1.0, 0.9, 0.6, 0.8)))
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		_items_box.add_child(b)
		if slot >= shown.size():
			b.disabled = true
			b.focus_mode = Control.FOCUS_NONE
			_pic("item_slot", Vector2(5, 6), b)
			continue
		var id: String = shown[slot]
		var info: Dictionary = game.db["items"][id]
		var ic := _pic("item_" + id, Vector2(0, 1), b)
		var n: int = game.items.count(id)
		if n > 1:
			var cl := _label("×%d" % n, 12, GOLD)
			cl.position = Vector2(28, 32)
			b.add_child(cl)
		var usable: bool = not _busy and game.can_use_item(id) and _target_item == ""
		b.disabled = not usable
		b.focus_mode = Control.FOCUS_ALL if usable else Control.FOCUS_NONE
		ic.modulate = Color.WHITE if usable or game.phase != "turn" else Color(0.55, 0.5, 0.55)
		b.set_meta("item", id)
		_hoverable(b, "%s: %s" % [info["name"], info["desc"]])
		b.pressed.connect(_on_item.bind(id))

func _build_rules() -> void:
	for ch in _rules_box.get_children():
		ch.queue_free()
	var all_rules: Array = game.db.get("rules", [])
	for i in all_rules.size():
		var t := TextureRect.new()
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		_rules_box.add_child(t)
		var id := str(all_rules[i]["id"])
		if id in game.rules:
			var r := game.rule_info(id)
			var live: bool = game.has_rule(id)
			t.texture = tex("badge_" + id)
			# มีผลแค่ข้อเดียว: ข้อที่ใช้อยู่สว่างและมีแสงรอบป้าย ข้อเก่าหม่นลง
			var base := Color.WHITE if live else Color(0.5, 0.46, 0.54, 0.75)
			t.modulate = base
			if live:
				var g := _pic("glow", Vector2(-9, -9), t)
				g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				g.size = t.texture.get_size() + Vector2(18, 18)
				g.modulate = Color(1.0, 0.82, 0.45, 0.8)
				g.show_behind_parent = true
			_hoverable(t, "%s%s: %s" % ["ใช้อยู่ · " if live else "เลิกใช้แล้ว · ", r.get("name", id), r.get("desc", "")])
			# keyboard users can step onto an open rule to re-read it in the hint line
			t.focus_mode = Control.FOCUS_ALL
			t.focus_entered.connect(func() -> void: t.modulate = Color(1.35, 1.25, 0.95))
			t.focus_exited.connect(func() -> void: t.modulate = base)
		else:
			t.texture = tex("badge_none")
			t.modulate = Color(1, 1, 1, 0.55)
			_hoverable(t, "กติกาที่ยังไม่เปิด เขาจะเปลี่ยนกติกาทุก 3 ถ้วยที่ดื่ม")
	var every := int(game.db.get("rule_every", 3))
	_rule_next.text = ("เปลี่ยนในอีก %d ถ้วย" if not game.rules.is_empty() else "ข้อแรกในอีก %d ถ้วย") % (every - game.boy_cups % every)
	# a new rule waits until the drink result has been shown, so the two never overlap
	if game.rules.size() > _seen_rules and not _busy:
		var id := str(game.rules[-1])
		_seen_rules = game.rules.size()
		if game.phase != "over":   # จบเกมแล้วไม่ต้องบอกกติกาใหม่ การ์ดจะบังหน้าผลแพ้ชนะ
			_rule_popup(id)

func _build_break() -> void:
	_break_title.text = "พักดื่มชา · ค้นได้อีก %d ที่" % game.searches_left
	for ch in _spots_box.get_children():
		ch.queue_free()
	for s in game.db["search_spots"]:
		var id := str(s["id"])
		var r: Rect2 = SPOTS.get(id, Rect2(0, 0, 40, 40))
		var done: bool = id in game.searched_spots
		var b := Button.new()
		b.position = r.position
		b.size = r.size
		var can: bool = not done and game.searches_left > 0
		b.add_theme_stylebox_override("normal", _glow_box(Color(1.0, 0.85, 0.5, 0.22)) if can else StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", _glow_box(Color(1.0, 0.85, 0.5, 0.55)))
		b.add_theme_stylebox_override("focus", _glow_box(Color(1.0, 0.85, 0.5, 0.55)))
		b.add_theme_stylebox_override("pressed", _glow_box(Color(1.0, 0.9, 0.6, 0.8)))
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		b.disabled = not can
		b.focus_mode = Control.FOCUS_ALL if can else Control.FOCUS_NONE
		b.pressed.connect(_on_search.bind(id))
		_spots_box.add_child(b)
		var tag := _label(str(s["name"]) + (" (ค้นแล้ว)" if done else ""), 13, GOLD if can else DIM)
		tag.position = Vector2(-20, r.size.y * 0.5 - 10)
		tag.size = Vector2(r.size.x + 40, 20)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(tag)
	var names: Array = []
	for c in game.clues:
		names.append(game.clue_name(c))
	_clues_label.text = "เบาะแสว่าเขาเป็นตัวปลอม %d / %d\n%s" % [game.clues.size(), game.clue_total(), ("• " + "  • ".join(PackedStringArray(names))) if names.size() > 0 else "(ยังไม่มี)"]
	_start_btn.text = "นั่งลงที่โต๊ะ (รอบที่ %d)" % (game.rounds_played + 1)
	_expose_btn.visible = game.can_expose()
	_break_panel.reset_size()

func _build_over() -> void:
	var e: Dictionary = game.db["endings"].get(game.ending, {})
	if game.ending == "lose":
		if not _ending_shown:
			_ending_shown = true
			_play_lose(e)
		return
	_over_title.text = str(e.get("title", game.ending))
	_over_text.text = str(e.get("text", ""))
	_over_panel.reset_size()
	if not _rewarded:
		_rewarded = true
		_key_new = _give_reward()
		_key_box.visible = _key_new
	if not _ending_shown:
		_ending_shown = true
		if _key_new:
			_play_key()

## The key pops up over the ending panel with a turning glow.
func _play_key() -> void:
	_key_box.scale = Vector2(0.2, 0.2)
	_key_box.modulate.a = 0.0
	_key_glow.rotation = 0.0
	if _end_tw:
		_end_tw.kill()
	_end_tw = create_tween()
	_end_tw.tween_property(_key_box, "modulate:a", 1.0, 0.2)
	_end_tw.parallel().tween_property(_key_box, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_kill_loops()
	var spin := _key_glow.create_tween().set_loops()
	spin.tween_property(_key_glow, "rotation", TAU, 6.0).from(0.0)
	var key := _key_box.get_node("Key") as Control
	var bob := key.create_tween().set_loops()
	bob.tween_property(key, "position:y", 2.0, 0.9).set_trans(Tween.TRANS_SINE)
	bob.tween_property(key, "position:y", 8.0, 0.9).set_trans(Tween.TRANS_SINE)
	_loop_tws = [spin, bob]

func _kill_loops() -> void:
	for tw: Tween in _loop_tws:
		if tw and tw.is_valid():
			tw.kill()
	_loop_tws = []
	if _face_tw:
		_face_tw.kill()

## Lose: the room goes black, his face drifts closer in red light and he grumbles
## at Alice (one line picked from data), then the way back fades in.
func _play_lose(e: Dictionary) -> void:
	var taunts: Array = game.db.get("lose_taunts", [])
	var line := str(taunts[randi() % taunts.size()]) if not taunts.is_empty() else "อยู่ต่อเถอะ อลิซ..."
	_lose_title.text = str(e.get("screen_title", e.get("title", "")))
	_lose_text.text = "\"" + line + "\""
	_lose_note.text = str(e.get("text", ""))
	_lose_face.texture = _bust.texture
	_lose_face.scale = Vector2.ONE
	_lose_bg.color.a = 0.0
	_lose_face.modulate = Color(1.0, 0.5, 0.5, 0.0)
	_lose_glow.modulate.a = 0.0
	_lose_title.modulate.a = 0.0
	_lose_text.visible_ratio = 0.0
	_lose_note.modulate.a = 0.0
	_lose_back.modulate.a = 0.0
	if _end_tw:
		_end_tw.kill()
	_end_tw = create_tween()
	_end_tw.tween_property(_lose_bg, "color:a", 0.95, 0.5)
	_end_tw.tween_property(_lose_face, "modulate", Color(1.0, 0.78, 0.78, 1.0), 0.7)
	_end_tw.parallel().tween_property(_lose_glow, "modulate:a", 0.5, 0.9)
	# his face keeps creeping closer on its own tween, so the title does not wait for it
	if _face_tw:
		_face_tw.kill()
	_face_tw = create_tween()
	_face_tw.tween_property(_lose_face, "scale", Vector2(1.12, 1.12), 7.0).set_ease(Tween.EASE_OUT)
	# title flickers on like a dying bulb
	for a: float in [1.0, 0.15, 0.9, 0.3, 1.0]:
		_end_tw.tween_property(_lose_title, "modulate:a", a, 0.07)
	_end_tw.tween_callback(_shake_lose)
	_end_tw.tween_property(_lose_text, "visible_ratio", 1.0, clampf(line.length() * 0.045, 0.8, 3.0))
	_end_tw.tween_property(_lose_note, "modulate:a", 1.0, 0.4)
	_end_tw.tween_property(_lose_back, "modulate:a", 1.0, 0.3)

func _shake_lose() -> void:
	_sfx("illusion_crack")
	var x0 := _lose_face.position.x
	var tw := _lose_face.create_tween()
	for k in 6:
		tw.tween_property(_lose_face, "position:x", x0 + (5.0 if k % 2 == 0 else -5.0), 0.04)
	tw.tween_property(_lose_face, "position:x", x0, 0.04)

func _focus_first() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var owner_focus := get_viewport().gui_get_focus_owner()
	if owner_focus != null and owner_focus.is_visible_in_tree() and not (owner_focus is BaseButton and owner_focus.disabled):
		return
	var candidates: Array = []
	if _help.visible:
		candidates = [_help_close]
	elif _lose.visible:
		candidates = [_lose_back]
	elif _over_panel.visible:
		candidates = [_over_back]
	elif _break_panel.visible:
		candidates = _spots_box.get_children().filter(func(b): return not b.disabled)
		candidates.append(_start_btn)
	elif game.phase == "turn":
		candidates = _cups_box.get_children().filter(func(b): return not b.is_queued_for_deletion())
	for c in candidates:
		if c is BaseButton and not c.disabled and c.is_visible_in_tree():
			c.grab_focus()
			return

# ------------------------------------------------------------------ effects

func _float_text(text: String, pos: Vector2, col: Color, size := 20) -> void:
	var l := _label(text, size, col)
	l.position = pos
	l.size = Vector2(160, 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y - 40, 1.2).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.5)
	tw.tween_callback(l.queue_free)

func _float_icon(name: String, pos: Vector2) -> void:
	var t := _pic(name, pos - Vector2(24, 24), _fx)
	var tw := t.create_tween()
	tw.tween_property(t, "position:y", pos.y - 70, 1.1).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(t, "modulate:a", 0.0, 0.5).set_delay(0.7)
	tw.tween_callback(t.queue_free)

func _big_banner(text: String, col: Color) -> void:
	# two banners at once (spin + crack) stack instead of covering each other
	var k := _fx.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Banner") and not n.is_queued_for_deletion()).size()
	var p := _panel(_nine("frame_panel", 28, 12), Vector2(280, 216 + 58 * k), Vector2(400, 0), _fx)
	p.name = "Banner"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(text, 22, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(1.3)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)

func _rule_popup(id: String) -> void:
	var r := game.rule_info(id)
	var box := Control.new()
	box.position = Vector2(388, 96)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.name = "RulePopup"
	_rule_box = box
	_fx.add_child(box)
	var card := _pic("rule_" + id, Vector2.ZERO, box)
	card.scale = Vector2(2, 2)
	var nl := _label(str(r.get("name", id)), 18, GOLD)
	nl.position = Vector2(0, 70)
	nl.size = Vector2(184, 30)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(nl)
	var dp := _panel(_nine("frame_tag", 18, 9, 9), Vector2(-56, 132), Vector2(296, 0), box)
	dp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a long rule breaks at its last space (between Thai phrases), not inside a phrase
	var desc := str(r.get("desc", ""))
	if get_theme_font("font", "Label").get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > 268.0 and desc.rfind(" ") > 0:
		desc = desc.substr(0, desc.rfind(" ")) + "\n" + desc.substr(desc.rfind(" ") + 1)
	var dl := _label(("กติกาใหม่\n" if game.rules.size() <= 1 else "ใช้แทนข้อเดิม\n") + desc, 13, PAPER_INK, false)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.custom_minimum_size = Vector2(268, 0)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dp.add_child(dl)
	box.modulate.a = 0.0
	box.scale = Vector2(0.8, 0.8)
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(box, "modulate:a", 0.0, 0.5)
	tw.tween_callback(box.queue_free)
	_sfx("item_get")

func _shake_bust() -> void:
	var tw := _bust.create_tween()
	for k in 4:
		tw.tween_property(_bust, "position:x", 350.0 + (3.0 if k % 2 == 0 else -3.0), 0.05)
	tw.tween_property(_bust, "position:x", 350.0, 0.05)

## a lost rose sheds its petals onto the cloth (roses = how many are left)
func _drop_petals(roses: int) -> void:
	var from: Vector2 = _vase.position + [Vector2(56, 22), Vector2(29, 33), Vector2(82, 36)][clampi(roses, 0, 2)]
	for k in 7:
		var p := _pic("petal_fall", from + Vector2(randf_range(-24, 14), randf_range(-16, 12)), _fx)
		p.modulate = Color(0.86, 0.66, 0.68)
		p.pivot_offset = Vector2(8, 7)
		p.rotation = randf() * TAU
		var y0 := p.position.y
		var x0 := p.position.x
		var y1 := 428.0 + randf() * 14.0
		var turn := randf_range(-3.0, 3.0)
		var r0 := p.rotation
		var tw := p.create_tween()
		tw.tween_interval(k * 0.15)
		tw.tween_method(func(t: float) -> void:
			p.position = Vector2(x0 + sin(t * 7.0 + k) * 12.0 + t * (k - 3) * 9.0, lerpf(y0, y1, t * t * 0.5 + t * 0.5)).round()
			p.rotation = r0 + turn * t, 0.0, 1.0, 1.5 + randf() * 0.5)
		tw.tween_interval(1.2)
		tw.tween_property(p, "modulate:a", 0.0, 0.8)
		tw.tween_callback(p.queue_free)

## he breathes, and now and then he blinks
func _live(delta: float) -> void:
	_alive += delta
	_bust.position.y = BUST_POS.y + roundf(1.0 + sin(_alive * 1.7))
	_blink_at -= delta
	if _blink_at <= -0.13:
		_blink_at = randf_range(2.4, 5.5)
	_blink.visible = _blink_at <= 0.0

func _show_help(on: bool) -> void:
	_help.visible = on
	_help_shade.visible = on
	if on:
		_help.reset_size()
		_help_close.grab_focus()
	else:
		if is_instance_valid(GameState):
			GameState.set_flag(HELP_FLAG)
		var f := get_viewport().gui_get_focus_owner()
		if f == _help_close or f == _help_leave or f == null:
			if f != null:
				f.release_focus()
		_focus_first()

# ------------------------------------------------------------------ actions

func _sfx(id: String) -> void:
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx(id)

func _on_search(id: String) -> void:
	var got := game.search(id)
	var r: Rect2 = SPOTS.get(id, Rect2())
	var c := r.get_center()
	if got.begins_with("clue:"):
		_float_icon("icon_notebook", c)
		_float_text("เบาะแส!", c - Vector2(80, 0), GOLD)
	elif got == "nothing":
		_float_text("ไม่มีอะไร", c - Vector2(80, 0), DIM, 16)
	elif got == "full":
		_float_text("มือเต็มแล้ว", c - Vector2(80, 0), DIM, 16)
	elif got != "":
		_float_icon("item_" + got, c)
		_float_text(game.item_name(got), c - Vector2(80, -26), GOLD, 16)
	_sfx("item_get" if got != "nothing" and got != "" and got != "full" else "ui_move")
	_refresh()

func _on_start_round() -> void:
	_sfx("ui_confirm")
	game.start_round()
	_clock_left = float(game.db.get("clock_seconds", 10))
	_refresh()

func _on_expose() -> void:
	_sfx("horror_reveal")
	game.expose()
	_refresh()

func _on_item(id: String) -> void:
	if game.item_needs_target(id):
		_target_item = id
		_sfx("ui_move")
		_refresh()
		return
	if game.use_item(id):
		_sfx("ui_confirm")
	else:
		_sfx("ui_error")
	_refresh()

func _on_cup(i: int) -> void:
	if _busy or game.phase != "turn":
		return
	if _target_item != "":
		var ok := game.use_item(_target_item, i)
		_target_item = ""
		_sfx("ui_confirm" if ok else "ui_error")
		_refresh()
		return
	await _drink(game.pick(i))

func _drink(result: Dictionary) -> void:
	if result.is_empty():
		return
	_reveal = result
	# pick() already poured the next cups; keep a copy of the cups that were drunk
	_busy = true
	_hover_text = ""
	_target_item = ""   # a clock timeout can land while an item target is open
	_sfx("ui_confirm")
	_reveal_cups = result.get("cups", [])
	if is_instance_valid(_rule_box):
		_rule_box.queue_free()   # already read; the result banners use the same spot
	_refresh()
	var n := _reveal_cups.size()
	var gap := 180.0 if n <= 3 else 150.0
	var x0 := 470.0 - gap * (n - 1) * 0.5
	var ai := int(result["alice_cup"])
	var bi := int(result["boy_cup"])
	_float_text("%+d" % int(_reveal_cups[ai]["value"]), Vector2(x0 + gap * ai - 80, CUP_Y - 10), ALICE_COL, 22)
	_float_text("%+d" % int(_reveal_cups[bi]["value"]), Vector2(x0 + gap * bi - 80, CUP_Y - 10), BOY_COL, 22)
	if str(_reveal_cups[bi]["tea"]) == "ink":
		_shake_bust()
	var rr := str(result.get("round_result", ""))
	if bool(result.get("spun", false)):
		_big_banner("โต๊ะหมุน!", GOLD)
	elif bool(result.get("swapped", false)):
		_big_banner("สลับถ้วยด้วยฝาครอบ!", GOLD)
	match rr:
		"win":
			_sfx("illusion_crack")
			_big_banner("หน้ากากของเขาร้าว!", GOLD)
			_shake_bust()
		"lose":
			_sfx("battle_lose")
			_big_banner("อลิซเสียกุหลาบ 1 ดอก", BOY_COL)
		"draw":
			_big_banner("ล้นพร้อมกัน เสมอ", INK)
	if game.phase == "over":
		_sfx("battle_win" if game.ending != "lose" else "battle_lose")
	await get_tree().create_timer(REVEAL_SECONDS).timeout
	_busy = false
	_reveal = {}
	_reveal_cups = []
	_clock_left = float(game.db.get("clock_seconds", 10))
	_refresh()

func _process(delta: float) -> void:
	_live(delta)
	if game == null or _busy or game.phase != "turn" or not game.has_rule("clock") or _help.visible:
		return
	_clock_left -= delta
	_clock.text = "เหลือ %d วิ" % ceili(maxf(_clock_left, 0.0))
	if _clock_left <= 0.0:
		_drink(game.timeout_pick())

func _focusables(root: Node, out: Array) -> Array:
	for ch in root.get_children():
		if ch is Control and not (ch as Control).is_visible_in_tree():
			continue
		if ch is Control and ch.focus_mode == Control.FOCUS_ALL and not (ch is BaseButton and ch.disabled) and not ch.is_queued_for_deletion():
			out.append(ch)
		_focusables(ch, out)
	return out

## WASD moves focus like the arrow keys: nearest focusable button in that direction
func _move_focus(dir: Vector2) -> void:
	var root: Node = self
	if _help.visible:
		root = _help
	elif _lose.visible:
		root = _lose
	elif _over_panel.visible:
		root = _over_panel
	var f := get_viewport().gui_get_focus_owner()
	var all := _focusables(root, [])
	if f == null or f not in all:
		if not all.is_empty():
			(all[0] as Control).grab_focus()
		return
	var from: Vector2 = f.get_global_rect().get_center()
	var best: Control = null
	var best_score := INF
	for c: Control in all:
		if c == f:
			continue
		var d: Vector2 = c.get_global_rect().get_center() - from
		var along := d.dot(dir)
		if along <= 4.0:
			continue
		var score := along + absf(d.dot(Vector2(dir.y, dir.x))) * 2.0
		if score < best_score:
			best_score = score
			best = c
	if best != null:
		best.grab_focus()
		_sfx("ui_move")

const WASD := {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_up": Vector2.UP, "move_down": Vector2.DOWN}
const UI_DIRS := {"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN, "ui_focus_next": Vector2.RIGHT, "ui_focus_prev": Vector2.LEFT}

## while help is open, every direction key stays inside the help panel
func _input(event: InputEvent) -> void:
	if _help == null or not _help.visible:
		return
	for a: String in UI_DIRS:
		if event.is_action_pressed(a, true):
			_move_focus(UI_DIRS[a])
			get_viewport().set_input_as_handled()
			return
	for a: String in WASD:
		if event.is_action_pressed(a, true):
			_move_focus(WASD[a])
			get_viewport().set_input_as_handled()
			return

func _unhandled_input(event: InputEvent) -> void:
	for a: String in WASD:
		if event.is_action_pressed(a):
			_move_focus(WASD[a])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel") and _help.visible:
		_show_help(false)
		_sfx("ui_back")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _target_item != "":
		_target_item = ""
		_sfx("ui_back")
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and not _lose.visible:
		# Esc with nothing to cancel opens how-to-play (also holds "leave the table")
		_show_help(true)
		_sfx("ui_move")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		var f := get_viewport().gui_get_focus_owner()
		if f is BaseButton and not f.disabled:
			get_viewport().set_input_as_handled()   # ก่อนกด เพราะปุ่มกลับจะเปลี่ยนฉากทันที
			f.pressed.emit()

func _on_restart() -> void:
	_sfx("ui_confirm")
	game = Logic.new()
	game.new_game()
	_log_all = []
	_rewarded = false
	_key_new = false
	_ending_shown = false
	if _end_tw:
		_end_tw.kill()
	_kill_loops()
	_seen_rules = 0
	_target_item = ""
	_refresh()

## Returns true when this win hands Alice the pocket watch (only the first win does).
func _give_reward() -> bool:
	if not is_instance_valid(GameState):
		return false
	GameState.set_value("tea_duel_ending", game.ending)
	if game.ending == "secret":
		GameState.set_flag("tea_duel_secret")
	if GameState.has_flag("tea_watch_given"):
		return false   # ชนะซ้ำไม่ได้นาฬิกาเพิ่ม
	GameState.set_flag("tea_watch_given")
	if GameState.has_item("pocket_watch"):
		return false
	GameState.add_item("pocket_watch")
	return true

## แพ้: โหลดเซฟล่าสุด (ออโต้เซฟหรือช่องที่บันทึกเอง แล้วแต่อันไหนใหม่กว่า)
## ไม่มีเซฟเลยหรือโหลดไม่ได้ ก็เดินกลับห้องหมากรุกเหมือนเดิม
func _on_lose_back() -> void:
	# ส่ง finished ครั้งเดียวก่อนโหลด (โหลดเซฟจะเขียนทับ GameState ทีหลัง)
	_sfx("door_open")
	finished.emit(game.ending)
	var slot := SaveManager.latest_slot()
	if slot >= 0 and SaveManager.load_game(slot):
		return
	_return_to_hub()

func _on_back() -> void:
	_sfx("door_open")
	finished.emit(game.ending)
	_return_to_hub()

func _return_to_hub() -> void:
	if is_instance_valid(GameState):
		GameState.set_value("spawn", RETURN_SPAWN)
	get_tree().change_scene_to_file(RETURN_SCENE)
