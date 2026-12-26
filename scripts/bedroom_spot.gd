extends "res://scripts/interactable.gd"
## จุดกด E ในห้องนอน: บทพูดเปลี่ยนตามคืน และบางจุดทำงานพิเศษ (โคม กล่อง เตียง เกรซ)
## ห้องเป็นคนตัดสิน (bedroom.gd: spot_prompt / use_spot)

func get_prompt() -> String:
	var special: String = owner.spot_prompt(name)
	if special != "":
		return special
	dialogue_id = owner.spot_dialogue(name)
	return super.get_prompt()

func interact(player: Node) -> void:
	if await owner.use_spot(name):
		return
	dialogue_id = owner.spot_dialogue(name)
	await super.interact(player)
	if is_inside_tree():
		owner.spot_looked(name)
