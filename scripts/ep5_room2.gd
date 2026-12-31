extends "res://scripts/ep5_room.gd"
## ห้องที่ 2: ดวงตา 4x4 บนผนัง แผ่นเหยียบ 4x4 บนพื้น และบล็อก 7 ก้อน
## ตาที่ลืม = มีบล็อก ตาที่หลับ = ว่าง แต่พื้นกลับหัวกับผนัง (แถวล่างสุดของตาอยู่แถวไกลสุดของพื้น)
## กระดาน 8x8 ช่อง แผ่นอยู่ช่อง 2..5 บล็อกขยับได้ในช่อง 1..6 จึงเดินอ้อมหลังบล็อกได้เสมอ

const CELLS := "ep5_blocks"
const OPEN := "ep5_safe"
const START: Array[Vector2i] = [Vector2i(5, 6), Vector2i(1, 3), Vector2i(4, 6), Vector2i(3, 1), Vector2i(6, 4), Vector2i(2, 6), Vector2i(3, 6)]
const TARGET: Array[Vector2i] = [Vector2i(5, 2), Vector2i(2, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(5, 4), Vector2i(2, 5), Vector2i(3, 5)]
const ART := preload("res://assets/props/ep5/ep5_room2_block.png")
const ART_AT := Vector2(-72, -80)
const Spot := preload("res://scripts/alley_spot.gd")
const HALF := 16.0

@export var grid := Vector3(20, 30, 36)  ## มุมกระดาน x, y และขนาดช่อง (พิกัดห้อง)

var cells: Array[Vector2i] = []
var blocks: Array[Node2D] = []

func _open() -> void:
	for i in START.size():
		_make_block(i)
	var saved: Array = GameState.get_value(CELLS, [])
	cells = START.duplicate()
	if saved.size() == START.size() * 2:
		for i in START.size():
			cells[i] = Vector2i(int(saved[i * 2]), int(saved[i * 2 + 1]))
	_settle()
	if solved():
		GameState.set_flag(OPEN)  # บันทึกไว้ก่อนตู้เซฟเปิดเสร็จ
	$WorldSort/SafeOpen.visible = GameState.has_flag(OPEN)
	await _fade(0.0, 0.7)

## ป้าย E ขึ้นเฉพาะบล็อกที่ดันได้จริงจากตรงที่ยืน จะได้ไม่บังจุดอื่น
func _process(_delta: float) -> void:
	if _busy:
		return
	var open := GameState.has_flag(OPEN)
	for i in blocks.size():
		_can_use($Interactables.get_node("Push%d" % i), not open and push_way(i) != Vector2i.ZERO)

func _make_block(i: int) -> void:
	var block := StaticBody2D.new()
	block.name = "Block%d" % i
	var art := Sprite2D.new()
	art.texture = ART
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.centered = false
	art.offset = ART_AT
	block.add_child(art)
	var shape := CollisionPolygon2D.new()
	var h := HALF * 2.0
	shape.polygon = PackedVector2Array([Vector2(0, -h), Vector2(h * 2.0, 0), Vector2(0, h), Vector2(-h * 2.0, 0)])
	block.add_child(shape)
	$WorldSort.add_child(block)
	var spot := Spot.new()
	spot.name = "Push%d" % i
	spot.set_meta("prompt_at", Vector2(0, -80))
	var area := CollisionShape2D.new()
	area.shape = CircleShape2D.new()
	area.shape.radius = 66.0
	spot.add_child(area)
	$Interactables.add_child(spot)
	spot.owner = self
	spot.add_to_group("interactable")
	blocks.append(block)

func _center(cell: Vector2i) -> Vector2:
	return iso(grid.x + (cell.x + 0.5) * grid.z, grid.y + (cell.y + 0.5) * grid.z)

func _settle() -> void:
	for i in blocks.size():
		blocks[i].global_position = _center(cells[i])
		$Interactables.get_node("Push%d" % i).global_position = _center(cells[i])

## ทิศที่จะดันบล็อก i จากที่ผู้เล่นยืนอยู่ (0, 0 = ดันไม่ได้)
func push_way(i: int) -> Vector2i:
	var d := room_at(blocks[i].global_position) - room_at(player.global_position)
	var way := Vector2i(signi(int(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, signi(int(d.y)))
	if minf(absf(d.x), absf(d.y)) > grid.z * 0.62:
		return Vector2i.ZERO  # ยืนเยื้องมุม
	var to := cells[i] + way
	if way == Vector2i.ZERO or to.x < 1 or to.x > 6 or to.y < 1 or to.y > 6 or to in cells:
		return Vector2i.ZERO
	return way

func solved() -> bool:
	for want in TARGET:
		if not want in cells:
			return false
	return true

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	if spot.begins_with("Push"):
		if GameState.has_flag(OPEN) or push_way(int(spot.trim_prefix("Push"))) == Vector2i.ZERO:
			return ""
		return "ดัน"
	match spot:
		"Note": return "อ่านโน้ต"
		"Safe":
			if has_book(2):
				return ""
			return "หยิบสมุด" if GameState.has_flag(OPEN) else "ดูตู้เซฟ"
		"Way_Out": return "ออกไป"
	return ""

func use_spot(spot: String) -> void:
	if spot.begins_with("Push"):
		await _push(int(spot.trim_prefix("Push")))
		return
	match spot:
		"Note":
			AudioManager.play_sfx("note_read")
			await _talk("r2_note")
			if not GameState.has_flag(OPEN) and cells != START:
				if await _ask("จะเรียงบล็อกใหม่ทั้งหมดไหม", ["เรียงใหม่", "ไม่ต้อง"], 1) == 0:
					await _reset()
		"Safe":
			if not GameState.has_flag(OPEN):
				AudioManager.play_sfx("door_locked")
				await _talk("r2_safe")
				return
			await _take_book(2, $WorldSort/SafeOpen)
			$WorldSort/SafeOpen.show()
			await _talk("took_2")
		"Way_Out": _move_to("ep5_hall", "Spawn_2")

func _reset() -> void:
	_busy = true
	_freeze(true)
	await _fade(1.0, 0.4)
	cells = START.duplicate()
	_settle()
	_store()
	AudioManager.play_sfx("box_drag")
	await _wait(0.3)
	await _fade(0.0, 0.5)
	_freeze(false)
	_busy = false

func _store() -> void:
	var flat: Array = []
	for cell in cells:
		flat.append_array([cell.x, cell.y])
	GameState.set_value(CELLS, flat)

## ดันหนึ่งช่อง ผู้เล่นเดินตามไปยืนหลังบล็อกพอดี
func _push(i: int) -> void:
	var way := push_way(i)
	if way == Vector2i.ZERO:
		return
	_busy = true
	_freeze(true)
	cells[i] += way
	_store()
	AudioManager.play_sfx("box_drag")
	var to := _center(cells[i])
	var me := iso(room_at(to).x - way.x * (HALF + 12.0), room_at(to).y - way.y * (HALF + 12.0))
	hero.flip_h = me.x < player.global_position.x
	hero.play("walk_side")
	var tween := create_tween().set_parallel(true)
	tween.tween_property(blocks[i], "global_position", to, 0.32)
	tween.tween_property(player, "global_position", me, 0.32)
	await tween.finished
	if not is_inside_tree():
		return
	$Interactables.get_node("Push%d" % i).global_position = to
	hero.play("stand_side")
	if solved():
		await _unlock()
	_freeze(false)
	_busy = false

func _unlock() -> void:
	GameState.set_flag(OPEN)
	await _wait(0.4)
	await _zoom(0.95, 0.8, ($Interactables/Safe.global_position - player.global_position) * 0.7)
	AudioManager.play_sfx("door_unlock")
	_shake(3.0, 0.2)
	$WorldSort/SafeOpen.show()
	await _wait(1.0)
	await _zoom(0.8, 0.7)

func goal_hint() -> String:
	return "ดันบล็อกให้ตรงกับดวงตาบนผนัง" if not GameState.has_flag(OPEN) else "หยิบสมุดในตู้เซฟ" if not has_book(2) else _goal()
