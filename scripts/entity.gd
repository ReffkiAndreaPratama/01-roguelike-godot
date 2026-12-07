class_name Entity
extends RefCounted

## Base data for anything that occupies a cell in the dungeon.

var display_name := "thing"
var glyph := "?"
var color := Color.WHITE
var pos := Vector2i.ZERO

var hp := 1
var max_hp := 1
var atk := 1
var def := 0

var blocks := true
var alive := true


## Applies damage. Returns true when the entity died.
func take_damage(amount: int) -> bool:
	hp -= amount
	if hp <= 0:
		hp = 0
		alive = false
		return true
	return false


func heal(amount: int) -> int:
	var before := hp
	hp = mini(hp + amount, max_hp)
	return hp - before
