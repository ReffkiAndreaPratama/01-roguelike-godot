class_name Enemy
extends Entity

## Monster templates and per-instance state.

const TEMPLATES := {
	"rat": {
		"name": "rat", "glyph": "r", "color": "b98a5c",
		"hp": 8, "atk": 3, "def": 0, "xp": 6,
		"sight": 6, "min_depth": 1, "wander": 0.75,
	},
	"bat": {
		"name": "bat", "glyph": "b", "color": "b58cd8",
		"hp": 6, "atk": 2, "def": 0, "xp": 5,
		"sight": 5, "min_depth": 1, "wander": 0.9,
	},
	"snake": {
		"name": "snake", "glyph": "s", "color": "7fd07f",
		"hp": 12, "atk": 4, "def": 1, "xp": 9,
		"sight": 7, "min_depth": 2, "wander": 0.6,
	},
	"skeleton": {
		"name": "skeleton", "glyph": "z", "color": "e8e8d8",
		"hp": 18, "atk": 6, "def": 2, "xp": 16,
		"sight": 8, "min_depth": 3, "wander": 0.4,
	},
	"orc": {
		"name": "orc", "glyph": "o", "color": "6fbf5f",
		"hp": 30, "atk": 8, "def": 3, "xp": 28,
		"sight": 8, "min_depth": 5, "wander": 0.35,
	},
	"troll": {
		"name": "troll", "glyph": "T", "color": "4f9f4f",
		"hp": 60, "atk": 12, "def": 4, "xp": 60,
		"sight": 9, "min_depth": 7, "wander": 0.25,
	},
}

var kind := "rat"
var sight := 8
var wander_chance := 0.5
var xp_value := 5


static func create(kind_id: String, at: Vector2i, depth: int) -> Enemy:
	var e := Enemy.new()
	var t: Dictionary = TEMPLATES[kind_id]
	e.kind = kind_id
	e.display_name = str(t["name"])
	e.glyph = str(t["glyph"])
	e.color = Color("#" + str(t["color"]))
	e.pos = at

	var hp_scale := 1.0 + 0.18 * float(depth - 1)
	var atk_scale := 1.0 + 0.12 * float(depth - 1)
	e.max_hp = maxi(1, int(round(int(t["hp"]) * hp_scale)))
	e.hp = e.max_hp
	e.atk = maxi(1, int(round(int(t["atk"]) * atk_scale)))
	e.def = int(t["def"])
	e.xp_value = int(t["xp"])
	e.sight = int(t["sight"])
	e.wander_chance = float(t["wander"])
	return e


func to_data() -> Dictionary:
	return {
		"kind": kind,
		"pos": [pos.x, pos.y],
		"hp": hp,
		"max_hp": max_hp,
		"atk": atk,
		"def": def,
	}


static func from_data(data: Dictionary) -> Enemy:
	var e := create(str(data.get("kind", "rat")), Vector2i.ZERO, 1)
	var p: Array = data.get("pos", [0, 0])
	e.pos = Vector2i(int(p[0]), int(p[1]))
	e.max_hp = int(data.get("max_hp", e.max_hp))
	e.hp = int(data.get("hp", e.hp))
	e.atk = int(data.get("atk", e.atk))
	e.def = int(data.get("def", e.def))
	if e.hp <= 0:
		e.alive = false
	return e
