class_name Item
extends RefCounted

## Consumable and equippable items lying on the floor or in the pack.

enum Kind { POTION, SWORD, ARMOR, SCROLL }

var kind: Kind = Kind.POTION
var display_name := "item"
var glyph := "?"
var color := Color.WHITE
var pos := Vector2i.ZERO
var power := 0
var desc := ""


static func create(kind_id: Kind, at: Vector2i, depth: int) -> Item:
	var it := Item.new()
	it.kind = kind_id
	it.pos = at
	match kind_id:
		Kind.POTION:
			it.display_name = "healing potion"
			it.glyph = "!"
			it.color = Color("#ff5f8f")
			it.power = 25 + depth * 2
			it.desc = "restores %d HP" % it.power
		Kind.SWORD:
			it.display_name = "sword"
			it.glyph = "/"
			it.color = Color("#cfd8e3")
			it.power = 2 + int(depth / 2)
			it.desc = "+%d attack while equipped" % it.power
		Kind.ARMOR:
			it.display_name = "armor"
			it.glyph = "["
			it.color = Color("#7fb8ff")
			it.power = 1 + int(depth / 3)
			it.desc = "+%d defense while equipped" % it.power
		Kind.SCROLL:
			it.display_name = "scroll of fire"
			it.glyph = "?"
			it.color = Color("#ffd76f")
			it.power = 18 + depth * 3
			it.desc = "burns every visible enemy for %d" % it.power
	return it


func to_data() -> Dictionary:
	return {"kind": int(kind), "pos": [pos.x, pos.y], "power": power}


static func from_data(data: Dictionary) -> Item:
	var it := Item.new()
	var kind_id := int(data.get("kind", 0)) as Kind
	var p: Array = data.get("pos", [0, 0])
	it.pos = Vector2i(int(p[0]), int(p[1]))
	it.power = int(data.get("power", 0))
	match kind_id:
		Kind.POTION:
			it.kind = Kind.POTION
			it.display_name = "healing potion"
			it.glyph = "!"
			it.color = Color("#ff5f8f")
			it.desc = "restores %d HP" % it.power
		Kind.SWORD:
			it.kind = Kind.SWORD
			it.display_name = "sword"
			it.glyph = "/"
			it.color = Color("#cfd8e3")
			it.desc = "+%d attack while equipped" % it.power
		Kind.ARMOR:
			it.kind = Kind.ARMOR
			it.display_name = "armor"
			it.glyph = "["
			it.color = Color("#7fb8ff")
			it.desc = "+%d defense while equipped" % it.power
		Kind.SCROLL:
			it.kind = Kind.SCROLL
			it.display_name = "scroll of fire"
			it.glyph = "?"
			it.color = Color("#ffd76f")
			it.desc = "burns every visible enemy for %d" % it.power
	return it
