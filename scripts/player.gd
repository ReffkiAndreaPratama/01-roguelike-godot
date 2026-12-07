class_name Player
extends Entity

## The player character: leveling, equipment bonuses and inventory.

var level := 1
var xp := 0
var xp_to_next := 30

var atk_bonus := 0
var def_bonus := 0

var inventory: Array[Item] = []


func _init() -> void:
	display_name = "you"
	glyph = "@"
	color = Color("#ffe657")
	max_hp = 40
	hp = 40
	atk = 5
	def = 1


func total_atk() -> int:
	return atk + atk_bonus


func total_def() -> int:
	return def + def_bonus


## Grants experience. Returns true when a level up happened.
func gain_xp(amount: int) -> bool:
	xp += amount
	var leveled := false
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = 20 + level * 15
		max_hp += 6
		hp = mini(hp + 6, max_hp)
		atk += 1
		if level % 2 == 0:
			def += 1
		leveled = true
	return leveled
