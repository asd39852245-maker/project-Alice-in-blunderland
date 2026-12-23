extends Area2D
## จุดกด E ในซอย ห้องเป็นคนตัดสินว่าทำอะไร (alley.gd: spot_prompt / use_spot)

func get_prompt() -> String:
	return owner.spot_prompt(name)

func interact(_player: Node) -> void:
	if owner.spot_prompt(name) != "":
		await owner.use_spot(name)
