extends "res://scripts/interactable.gd"
## ตู้เสบียงในโรงเรียน: ครั้งแรกที่เปิด (ตาม flag ใน dialogues.json) จะเพิ่มยาตามจำนวนที่ตั้งไว้
## โดยไม่เกินเพดาน แล้วเล่นเสียงได้ของ ครั้งต่อไปจะเล่นแค่ lines_after

@export var potion_add := 2
@export var potion_max := 6
@export var ether_add := 1
@export var ether_max := 3

func interact(player: Node) -> void:
	var flag := str(_entry().get("flag", ""))
	var first_time := flag != "" and not GameState.has_flag(flag)
	await super.interact(player)
	if not first_time or not GameState.has_flag(flag):
		return
	var potions := int(GameState.get_value("item_potion", 4))
	var ethers := int(GameState.get_value("item_ether", 1))
	GameState.set_value("item_potion", mini(potions + potion_add, maxi(potion_max, potions)))
	GameState.set_value("item_ether", mini(ethers + ether_add, maxi(ether_max, ethers)))
	AudioManager.play_sfx("item_get")
