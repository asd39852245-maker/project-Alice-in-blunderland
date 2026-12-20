extends Node2D
## เฟอร์นิเจอร์ในห้องมุมเฉียง (isometric) ที่เรียงหน้า-หลังกับตัวละครให้เอง
## วิธีทำงาน: ตัดภาพของชิ้นนี้เป็นแถบตั้งแคบ ๆ แต่ละแถบเรียงลำดับตาม "เส้นฐาน" ณ ตำแหน่งนั้น
## ตัวละครที่เท้าอยู่ต่ำกว่าเส้น = ยืนข้างหน้า, อยู่สูงกว่าเส้น = ยืนข้างหลัง (ใช้ได้กับทุกตัวพร้อมกัน)
## ต้องวางใต้โหนดที่เปิด Y Sort (เช่น WorldSort) ร่วมกับตัวละคร
## - Texture / Texture File = แผ่นภาพรวมของห้อง (<ห้อง>_iso_props.png), Region = ช่องของชิ้นนี้ในแผ่น
## - ตำแหน่งโหนด = มุมซ้ายบนของชิ้นนี้ในภาพห้อง
## - Sort Line = เส้นฐานบนพื้น เรียงจากซ้ายไปขวา (พิกัดเดียวกับภาพห้อง)
## ภาพห้องมีของชิ้นนี้อยู่แล้ว ภาพที่วางทับจึงเห็นผลเฉพาะตอนบังตัวละคร

@export var texture: Texture2D
@export_file("*.png") var texture_file := ""
@export var region := Rect2()
@export var sort_line := PackedVector2Array()
@export_range(0.0, 1.0) var cover_alpha := 0.7  ## ความทึบตอนบังตัวละคร (ต่ำกว่า 1 = ยังเห็นตัวละครราง ๆ)
@export var slice_width := 12.0

func _ready() -> void:
	y_sort_enabled = true
	if texture == null and texture_file != "" and ResourceLoader.exists(texture_file):
		texture = load(texture_file) as Texture2D
	if texture == null or sort_line.is_empty():
		push_warning("IsoProp %s: ยังไม่มีภาพหรือเส้นฐาน (%s)" % [name, texture_file])
		return
	var x := 0.0
	while x < region.size.x:
		var width := minf(slice_width, region.size.x - x)
		var base := line_y(global_position.x + x + width * 0.5) - global_position.y
		var slice := Sprite2D.new()
		slice.name = "Slice%d" % int(x / slice_width)
		slice.texture = texture
		slice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slice.centered = false
		slice.region_enabled = true
		slice.region_rect = Rect2(region.position + Vector2(x, 0.0), Vector2(width, region.size.y))
		slice.position = Vector2(x, base)
		slice.offset = Vector2(0.0, -base)
		slice.modulate = Color(1.0, 1.0, 1.0, cover_alpha)
		add_child(slice)
		x += slice_width

## ความสูงของเส้นฐานที่ตำแหน่ง x (นอกปลายเส้นใช้ค่าปลายเส้น)
func line_y(x: float) -> float:
	if x <= sort_line[0].x:
		return sort_line[0].y
	for i in sort_line.size() - 1:
		var a := sort_line[i]
		var b := sort_line[i + 1]
		if x <= b.x:
			return b.y if is_equal_approx(a.x, b.x) else lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return sort_line[sort_line.size() - 1].y
