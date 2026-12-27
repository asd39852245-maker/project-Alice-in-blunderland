extends Control
## Everything that moves by itself in the tea duel room: clouds, stars, a passing bat,
## curtains, candle flames, the clock, dust in the moonlight, and looping sprite strips
## (what floats in the cups, teapot steam). Pictures only: it never touches the rules.

const ART := "res://assets/minigame/tea_duel/"
const FRAMES := 12
## flame foot on the 960x540 background
const FLAMES := [Vector2(313, 255), Vector2(330, 243), Vector2(347, 255), Vector2(613, 255), Vector2(630, 243), Vector2(647, 255), Vector2(238, 198)]
const STARS := [Vector2(462, 44), Vector2(516, 70), Vector2(549, 48), Vector2(573, 96), Vector2(500, 108), Vector2(450, 88)]
const CLOCK := Vector2(700, 118)
const BAT_EVERY := 11.0

var _t := 0.0
var _strips: Array = []      ## [TextureRect, frame width, fps, phase]
var _glows: Array = []
var _stars: Array = []
var _motes: Array = []
var _bob: TextureRect
var _hand: ColorRect
var _sand: ColorRect
var _bat: TextureRect
var _bat_at := 3.5

func _init() -> void:
	name = "RoomMotion"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(960, 540)

func _pic(tex: String, pos: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(ART + tex + ".png")
	t.position = pos
	t.size = t.texture.get_size()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t

func _shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m

## a horizontal strip of FRAMES pictures, played in a loop until its node is freed
func strip(tex: String, pos: Vector2, parent: Node, fps := 9.0, phase := 0.0) -> TextureRect:
	var a := AtlasTexture.new()
	a.atlas = load(ART + tex + ".png")
	var w := a.atlas.get_width() / FRAMES
	a.region = Rect2(0, 0, w, a.atlas.get_height())
	var t := TextureRect.new()
	t.texture = a
	t.position = pos
	t.size = a.region.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	_strips.append([t, w, fps, phase])
	return t

func _ready() -> void:
	var sky := _pic("tea_sky_mask", Vector2(340, 0))
	var m := _shader("res://shaders/tea_sky.gdshader")
	m.set_shader_parameter("clouds", load(ART + "sky_clouds.png"))
	sky.material = m
	for p: Vector2 in STARS:
		_stars.append(_pic("star", p - Vector2(4, 4)))
	_bat = strip("bat", Vector2(-60, 0), self, 16.0)
	_bat.visible = false
	_pic("tea_curtain", Vector2(290, 0)).material = _shader("res://shaders/tea_wind.gdshader")
	_pic("tea_candles", Vector2(300, 232))
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in FLAMES.size():
		var g := _pic("soft_light", FLAMES[i] - Vector2(64, 70))
		g.pivot_offset = Vector2(64, 64)
		g.material = add
		_glows.append(g)
	for i in FLAMES.size():
		strip("flame_loop", FLAMES[i] - Vector2(10, 26), self, 9.0 + (i % 3), i * 2.7)
	_bob = _pic("clock_bob", CLOCK + Vector2(-6, 25))
	_bob.pivot_offset = Vector2(6, 0)
	_hand = ColorRect.new()
	_hand.color = Color("6e1f2c")
	_hand.size = Vector2(1, 12)
	_hand.pivot_offset = Vector2(0.5, 11)
	_hand.position = CLOCK - Vector2(0.5, 11)
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand)
	_sand = ColorRect.new()
	_sand.color = Color("f0d9a0")
	_sand.size = Vector2(1, 2)
	_sand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sand)
	for i in 14:
		_motes.append([randf() * 330.0, randf() * 260.0, randf_range(3.0, 7.0), randf() * TAU])
	_process(0.0)

func _process(delta: float) -> void:
	_t += delta
	for i in range(_strips.size() - 1, -1, -1):
		var s: Array = _strips[i]
		if not is_instance_valid(s[0]):
			_strips.remove_at(i)
			continue
		var x := float(int(_t * s[2] + s[3]) % FRAMES * int(s[1]))
		var at: AtlasTexture = s[0].texture
		if at.region.position.x != x:
			at.region.position.x = x
	for i in _glows.size():
		var f := 0.5 + 0.28 * sin(_t * 5.3 + i * 1.9) * sin(_t * 2.1 + i) + 0.22 * sin(_t * 9.7 + i * 3.1)
		_glows[i].modulate = Color(1.0, 0.56, 0.22, 0.15 + 0.13 * f)
	for i in _stars.size():
		_stars[i].modulate.a = pow(0.5 + 0.5 * sin(_t * (0.9 + i * 0.17) + i * 2.3), 3.0)
	_bob.rotation = 0.26 * sin(_t * PI)
	# the clock ticks but the hour hand never leaves twelve
	_hand.rotation = floorf(_t) * TAU / 60.0
	_sand.position = Vector2(748, 146.0 + fmod(_t * 14.0, 11.0))
	_fly(delta)
	queue_redraw()

func _fly(delta: float) -> void:
	_bat_at -= delta
	if _bat_at <= 0.0 and not _bat.visible:
		_bat.visible = true
		_bat.set_meta("y", randf_range(66.0, 104.0))
		_bat.position.x = 604.0
	if _bat.visible:
		_bat.position.x -= 46.0 * delta
		_bat.position.y = roundf(float(_bat.get_meta("y")) + 9.0 * sin(_bat.position.x * 0.045))
		if _bat.position.x < 344.0:
			_bat.visible = false
			_bat_at = BAT_EVERY + randf() * 6.0

func _draw() -> void:
	# dust drifting through the moonbeam
	for q: Array in _motes:
		var y := fposmod(float(q[1]) + _t * float(q[2]), 260.0)
		var x := 300.0 + fposmod(float(q[0]) + _t * 2.5 + 9.0 * sin(_t * 0.5 + float(q[3])), 360.0)
		var a := sin(y / 260.0 * PI) * (0.30 + 0.25 * sin(_t * 1.3 + float(q[3])))
		draw_rect(Rect2(floorf(x), floorf(y) + 24.0, 2, 2), Color(0.93, 0.88, 1.0, a))
