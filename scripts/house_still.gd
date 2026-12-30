extends CanvasLayer
## ภาพคัตซีนเต็มจอ อยู่ใต้กล่องบทพูดแต่ทับทุกอย่างในฉาก กล้องค่อยๆ เลื่อนไปบนภาพ
## open(ภาพ, จุดเริ่ม, จุดจบ, วินาที) จุด = Vector3(x, y, ซูม) x y เป็นสัดส่วนของภาพ 0 ถึง 1

const DIR := "res://assets/cutscenes/house/"

var pan := Vector3(0.5, 0.5, 1.0)
var _picture: TextureRect
var _move: Tween

func _init() -> void:
	layer = 96
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_picture = TextureRect.new()
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.add_child(_picture)
	back.clip_contents = true
	back.modulate.a = 0.0

func open(picture: String, from: Vector3, to: Vector3, seconds: float, fade_in := 0.9) -> void:
	_picture.texture = load(DIR + picture)
	pan = from
	_move = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move.tween_property(self, "pan", to, seconds)
	var tween := create_tween()
	tween.tween_property(get_child(0), "modulate:a", 1.0, fade_in)
	await tween.finished

func close(fade_out := 0.9) -> void:
	var tween := create_tween()
	tween.tween_property(get_child(0), "modulate:a", 0.0, fade_out)
	await tween.finished
	queue_free()

func _process(_delta: float) -> void:
	if _picture.texture == null:
		return
	var view := get_viewport().get_visible_rect().size
	var size := _picture.texture.get_size()
	size *= maxf(view.x / size.x, view.y / size.y) * pan.z
	_picture.size = size
	# ไม่ให้เห็นขอบภาพ
	_picture.position = (view * 0.5 - size * Vector2(pan.x, pan.y)).clamp(view - size, Vector2.ZERO)
