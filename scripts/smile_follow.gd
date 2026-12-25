extends Sprite2D
## รอยยิ้มที่แปะบนหน้า: เลื่อนขึ้นลงตามหัวของสไปรต์ข้าง ๆ (ภาพยืนหายใจทำให้หัวขยับทีละพิกเซล)

@export var bob: Array[int] = []  ## หัวต่ำลงกี่พิกเซลในแต่ละเฟรม เทียบกับเฟรมแรก
@export var body_path := NodePath("../Sprite")

@onready var _body: AnimatedSprite2D = get_node(body_path)
@onready var _home := position

func _ready() -> void:
	_body.frame_changed.connect(_follow)
	_follow()

func _follow() -> void:
	if not bob.is_empty():
		position.y = _home.y + bob[_body.frame % bob.size()] * _body.scale.y
