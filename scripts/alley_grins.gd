extends Node
## เกมหารอยยิ้มอันจริง: อันจริงมีเสียงกระดิ่งและคำว่า "กริ๊ง" แล้วรอยยิ้มทุกอันสลับที่กัน
## alley.gd เรียก shuffle() รอ picked แล้วเรียก reveal()

signal picked(right: bool)

const GRIN := preload("res://scripts/alley_grin.gd")
const PLACES := {
	3: [Vector2(470, 735), Vector2(700, 660), Vector2(940, 735)],
	4: [Vector2(420, 735), Vector2(600, 650), Vector2(805, 650), Vector2(985, 735)],
}

@export var world_path := NodePath("../WorldSort")

var grins: Array = []
var real := 0
var _choice := -1

func shuffle(count: int, swaps: int, seconds: float) -> void:
	clear()
	_choice = -1
	real = randi() % count
	for i in count:
		var grin := GRIN.new()
		grin.setup(i)
		grin.position = PLACES[count][i]
		grin.chosen.connect(_on_chosen)
		get_node(world_path).add_child(grin)
		grins.append(grin)
		grin.appear()
	await _wait(0.8)
	if not is_inside_tree():
		return
	for n in 2:
		await grins[real].ring()
		if not is_inside_tree():
			return
	var last := -1
	for n in swaps:
		# อันจริงขยับบ่อยกว่า จะได้ต้องมองตามจริง ๆ
		var a: int = real if randf() < 0.65 else randi() % count
		var b := (a + 1 + randi() % (count - 1)) % count
		if a * 10 + b == last:
			b = (a + 1 + (b - a + count) % (count - 1)) % count
		if a == b:
			b = (a + 1) % count
		last = a * 10 + b
		await _swap(grins[a], grins[b], seconds)
		if not is_inside_tree():
			return
	for grin in grins:
		grin.set_open(true)

func _swap(a: Area2D, b: Area2D, seconds: float) -> void:
	var from: Vector2 = a.position
	var to: Vector2 = b.position
	AudioManager.play_sfx("ui_move", -8.0)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var lift := sin(t * PI) * 46.0
		a.position = from.lerp(to, t) + Vector2(0, -lift)
		b.position = to.lerp(from, t) + Vector2(0, lift), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.08)
	await tween.finished

func _on_chosen(index: int) -> void:
	if _choice >= 0:
		return
	_choice = index
	for grin in grins:
		grin.set_open(false)
	picked.emit(index == real)

## เฉลยว่าอันไหนจริง แล้วหายไปทั้งหมด
func reveal() -> void:
	await grins[real].ring()
	if not is_inside_tree():
		return
	AudioManager.play_sfx("vanish", -4.0)
	for grin in grins:
		grin.leave()
	await _wait(0.6)
	clear()

func clear() -> void:
	for grin in grins:
		if is_instance_valid(grin):
			grin.queue_free()
	grins.clear()

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
