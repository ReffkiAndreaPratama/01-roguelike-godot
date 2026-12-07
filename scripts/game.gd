class_name Game
extends Node2D

## Main game controller: world state, turn logic, input, rendering, save/load.

const TILE := 16
const VIEW_W := 1280
const VIEW_H := 720
const ORIGIN := Vector2i(16, 0)
const SAVE_PATH := "user://roguelike_save.json"
const WIN_DEPTH := 5

const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

enum State { PLAYING, DEAD, WON }

var dungeon := DungeonGen.new()
var player := Player.new()
var enemies: Array[Enemy] = []
var ground_items: Array[Item] = []
var explored_map := PackedByteArray()
var visible_map := PackedByteArray()
var messages: Array[String] = []

var state := State.PLAYING
var depth := 1
var turn := 0
var floor_seed := 0
var inventory_open := false

var ui: GameUI = null
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	new_game()


func attach_ui(p_ui: GameUI) -> void:
	ui = p_ui
	sync_ui()
	queue_redraw()


func sync_ui() -> void:
	if ui != null:
		ui.refresh(self)


# ---------------------------------------------------------------- world setup

func new_game() -> void:
	depth = 1
	turn = 0
	state = State.PLAYING
	inventory_open = false
	messages.clear()
	player = Player.new()
	_build_floor()
	_log("Welcome, adventurer. Reach depth %d to escape the dungeon." % WIN_DEPTH)
	_log("Move: WASD / arrows / HJKL   Wait: .   Inventory: I   Save: F5   Load: F9")
	sync_ui()
	queue_redraw()


func _build_floor() -> void:
	floor_seed = rng.randi()
	dungeon.generate(floor_seed)
	explored_map.resize(DungeonGen.MAP_W * DungeonGen.MAP_H)
	explored_map.fill(0)
	enemies.clear()
	ground_items.clear()
	_spawn_floor()
	_update_fov()


func _spawn_floor() -> void:
	var start_room: Rect2i = dungeon.rooms[0]
	player.pos = Vector2i(
		start_room.position.x + int(start_room.size.x / 2),
		start_room.position.y + int(start_room.size.y / 2)
	)
	var taken: Array[Vector2i] = [player.pos]

	var kinds := _enemy_kinds()
	var enemy_count := clampi(5 + depth * 2, 5, 24)
	for i in enemy_count:
		var at := _free_floor(taken)
		taken.append(at)
		enemies.append(Enemy.create(kinds[rng.randi_range(0, kinds.size() - 1)], at, depth))

	var item_count := 3 + rng.randi_range(1, 3)
	for i in item_count:
		var at2 := _free_floor(taken)
		taken.append(at2)
		ground_items.append(Item.create(_roll_item_kind(), at2, depth))


func _enemy_kinds() -> Array[String]:
	var out: Array[String] = []
	for key in Enemy.TEMPLATES:
		if int(Enemy.TEMPLATES[key]["min_depth"]) <= depth:
			out.append(str(key))
	if out.is_empty():
		out.append("rat")
	return out


func _roll_item_kind() -> Item.Kind:
	var r := rng.randf()
	if r < 0.40:
		return Item.Kind.POTION
	if r < 0.60:
		return Item.Kind.SWORD
	if r < 0.80:
		return Item.Kind.ARMOR
	return Item.Kind.SCROLL


func _free_floor(taken: Array[Vector2i]) -> Vector2i:
	var start_room: Rect2i = dungeon.rooms[0]
	for i in 4000:
		var x := rng.randi_range(1, DungeonGen.MAP_W - 2)
		var y := rng.randi_range(1, DungeonGen.MAP_H - 2)
		if dungeon.tile_at(x, y) != DungeonGen.TILE_FLOOR:
			continue
		var v := Vector2i(x, y)
		if v in taken:
			continue
		if start_room.has_point(v):
			continue
		return v
	for y in DungeonGen.MAP_H:
		for x in DungeonGen.MAP_W:
			var v := Vector2i(x, y)
			if dungeon.tile_at(x, y) != DungeonGen.TILE_FLOOR:
				continue
			if v in taken or start_room.has_point(v):
				continue
			return v
	return Vector2i(1, 1)


# ---------------------------------------------------------------- turn engine

func _act(dx: int, dy: int) -> void:
	if state != State.PLAYING:
		return
	var target: Vector2i = player.pos + Vector2i(dx, dy)
	if not dungeon.in_bounds(target.x, target.y):
		return
	if dungeon.is_wallv(target):
		_log("A cold stone wall blocks your way.")
		sync_ui()
		return
	if dx != 0 and dy != 0:
		if dungeon.is_wall(player.pos.x + dx, player.pos.y) or dungeon.is_wall(player.pos.x, player.pos.y + dy):
			return

	var enemy := _enemy_at(target)
	if enemy != null:
		_attack(player, enemy)
		_end_turn()
		return

	player.pos = target
	_pickup_at(target)
	if dungeon.tile_atv(target) == DungeonGen.TILE_STAIRS:
		_descend()
		return
	_end_turn()


func _wait() -> void:
	if state != State.PLAYING:
		return
	_log("You wait, listening to the dark.")
	_end_turn()


func _end_turn() -> void:
	turn += 1
	_enemy_turn()
	_update_fov()
	_clean_enemies()
	sync_ui()
	queue_redraw()


func _update_fov() -> void:
	visible_map = FOV.compute(dungeon, player.pos, FOV.RADIUS)
	for i in explored_map.size():
		if visible_map[i] == 1:
			explored_map[i] = 1


func _idx(v: Vector2i) -> int:
	return v.y * DungeonGen.MAP_W + v.x


func _in_map(v: Vector2i) -> bool:
	return dungeon.in_bounds(v.x, v.y)


func _enemy_at(v: Vector2i) -> Enemy:
	for e in enemies:
		if e.alive and e.pos == v:
			return e
	return null


# ---------------------------------------------------------------- combat

func _atk_of(e: Entity) -> int:
	if e is Player:
		return (e as Player).total_atk()
	return e.atk


func _def_of(e: Entity) -> int:
	if e is Player:
		return (e as Player).total_def()
	return e.def


func _attack(attacker: Entity, defender: Entity) -> void:
	var dmg := maxi(1, _atk_of(attacker) + rng.randi_range(0, 2) - _def_of(defender))
	var died := defender.take_damage(dmg)

	if defender is Player:
		_log("The %s hits you for %d." % [attacker.display_name, dmg])
		if died:
			state = State.DEAD
			_log("You die on depth %d after %d turns." % [depth, turn])
		return

	_log("You hit the %s for %d." % [defender.display_name, dmg])
	if died:
		var victim := defender as Enemy
		_log("The %s dies. (+%d XP)" % [victim.display_name, victim.xp_value])
		if player.gain_xp(victim.xp_value):
			_log("You reach level %d! (+6 max HP, +1 ATK)" % player.level)


func _grant_xp(amount: int) -> void:
	if player.gain_xp(amount):
		_log("You reach level %d! (+6 max HP, +1 ATK)" % player.level)


func _clean_enemies() -> void:
	var alive: Array[Enemy] = []
	for e in enemies:
		if e.alive:
			alive.append(e)
	enemies = alive


# ---------------------------------------------------------------- enemy AI

func _enemy_turn() -> void:
	if state != State.PLAYING:
		return
	var field := _distance_field()
	var occupied: Dictionary = {}
	for e in enemies:
		if e.alive:
			occupied[e.pos] = true
	occupied[player.pos] = true

	for e in enemies:
		if not e.alive or state != State.PLAYING:
			continue
		if not _can_see(e, player.pos):
			_wander(e, occupied)
			continue

		var dx := player.pos.x - e.pos.x
		var dy := player.pos.y - e.pos.y
		if maxi(absi(dx), absi(dy)) == 1:
			_attack(e, player)
			continue

		var best: Vector2i = e.pos
		var best_d := field[_idx(e.pos)]
		for off in DIRS:
			var n: Vector2i = e.pos + off
			if not _in_map(n) or dungeon.is_wallv(n):
				continue
			if occupied.has(n):
				continue
			var d := field[_idx(n)]
			if d < 0:
				continue
			if best_d < 0 or d < best_d:
				best_d = d
				best = n
		if best != e.pos:
			occupied.erase(e.pos)
			e.pos = best
			occupied[best] = true


func _can_see(e: Enemy, target: Vector2i) -> bool:
	var d: Vector2i = target - e.pos
	if maxi(absi(d.x), absi(d.y)) > e.sight:
		return false
	return FOV.has_los(dungeon, e.pos, target)


func _wander(e: Enemy, occupied: Dictionary) -> void:
	if rng.randf() > e.wander_chance:
		return
	var off: Vector2i = DIRS[rng.randi_range(0, DIRS.size() - 1)]
	var n: Vector2i = e.pos + off
	if not _in_map(n) or dungeon.is_wallv(n):
		return
	if occupied.has(n):
		return
	occupied.erase(e.pos)
	e.pos = n
	occupied[n] = true


## Single breadth-first search from the player; enemies follow the gradient.
func _distance_field() -> PackedInt32Array:
	var field := PackedInt32Array()
	field.resize(DungeonGen.MAP_W * DungeonGen.MAP_H)
	field.fill(-1)
	var queue: Array[Vector2i] = [player.pos]
	field[_idx(player.pos)] = 0
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var next_d := field[_idx(cur)] + 1
		for off in DIRS:
			var n: Vector2i = cur + off
			if not _in_map(n) or dungeon.is_wallv(n):
				continue
			var ni := _idx(n)
			if field[ni] != -1:
				continue
			field[ni] = next_d
			queue.append(n)
	return field


# ---------------------------------------------------------------- items

func _pickup_at(at: Vector2i) -> void:
	for it in ground_items:
		if it.pos == at:
			ground_items.erase(it)
			if player.inventory.size() >= 12:
				var dropped: Item = player.inventory.pop_front()
				_log("Your pack is full; you drop the %s." % dropped.display_name)
			player.inventory.append(it)
			_log("You pick up the %s. (%s)" % [it.display_name, it.desc])
			return


func _use_item(index: int) -> void:
	if state != State.PLAYING:
		return
	if index < 0 or index >= player.inventory.size():
		return
	var it: Item = player.inventory[index]

	match it.kind:
		Item.Kind.POTION:
			var healed := player.heal(it.power)
			_log("You drink the %s. (+%d HP)" % [it.display_name, healed])
			player.inventory.remove_at(index)
		Item.Kind.SWORD:
			player.atk_bonus += it.power
			player.inventory.remove_at(index)
			_log("You equip the %s. (ATK +%d)" % [it.display_name, it.power])
		Item.Kind.ARMOR:
			player.def_bonus += it.power
			player.inventory.remove_at(index)
			_log("You strap on the %s. (DEF +%d)" % [it.display_name, it.power])
		Item.Kind.SCROLL:
			_log("The %s erupts in flame!" % it.display_name)
			var targets: Array[Enemy] = []
			for e in enemies:
				if e.alive and _in_map(e.pos) and visible_map[_idx(e.pos)] == 1:
					targets.append(e)
			if targets.is_empty():
				_log("...but nothing is in sight.")
			for e in targets:
				var died := e.take_damage(it.power)
				_log("The %s burns for %d." % [e.display_name, it.power])
				if died:
					_log("The %s dies." % e.display_name)
					_grant_xp(e.xp_value)
			player.inventory.remove_at(index)
			_clean_enemies()
	_end_turn()


# ---------------------------------------------------------------- progression

func _descend() -> void:
	depth += 1
	if depth > WIN_DEPTH:
		state = State.WON
		_log("You climb out of the dungeon alive. VICTORY!")
		sync_ui()
		queue_redraw()
		return
	_log("You descend the stairs to depth %d." % depth)
	_build_floor()
	sync_ui()
	queue_redraw()


# ---------------------------------------------------------------- save / load

func save_game() -> bool:
	var tiles_arr: Array = []
	for t in dungeon.tiles:
		tiles_arr.append(t)
	var explored_arr: Array = []
	for v in explored_map:
		explored_arr.append(v)

	var enemies_arr: Array = []
	for e in enemies:
		enemies_arr.append(e.to_data())
	var items_arr: Array = []
	for it in ground_items:
		items_arr.append(it.to_data())
	var inv_arr: Array = []
	for it in player.inventory:
		inv_arr.append(it.to_data())

	var data := {
		"version": 1,
		"depth": depth,
		"turn": turn,
		"state": int(state),
		"floor_seed": floor_seed,
		"stairs": [dungeon.stairs.x, dungeon.stairs.y],
		"tiles": tiles_arr,
		"explored": explored_arr,
		"player": {
			"pos": [player.pos.x, player.pos.y],
			"hp": player.hp,
			"max_hp": player.max_hp,
			"atk": player.atk,
			"def": player.def,
			"level": player.level,
			"xp": player.xp,
			"xp_to_next": player.xp_to_next,
			"atk_bonus": player.atk_bonus,
			"def_bonus": player.def_bonus,
			"inventory": inv_arr,
		},
		"enemies": enemies_arr,
		"items": items_arr,
	}

	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed

	var tiles_raw: Array = d.get("tiles", [])
	if tiles_raw.size() != DungeonGen.MAP_W * DungeonGen.MAP_H:
		return false

	dungeon.tiles.resize(tiles_raw.size())
	for i in tiles_raw.size():
		dungeon.tiles[i] = int(tiles_raw[i])

	var explored_raw: Array = d.get("explored", [])
	explored_map.resize(DungeonGen.MAP_W * DungeonGen.MAP_H)
	explored_map.fill(0)
	for i in mini(explored_raw.size(), explored_map.size()):
		explored_map[i] = int(explored_raw[i])

	var stairs_raw: Array = d.get("stairs", [0, 0])
	if stairs_raw.size() >= 2:
		dungeon.stairs = Vector2i(int(stairs_raw[0]), int(stairs_raw[1]))

	var pd: Dictionary = d.get("player", {})
	var pp: Array = pd.get("pos", [1, 1])
	if pp.size() >= 2:
		player.pos = Vector2i(int(pp[0]), int(pp[1]))
	player.hp = int(pd.get("hp", 1))
	player.max_hp = int(pd.get("max_hp", 1))
	player.atk = int(pd.get("atk", 1))
	player.def = int(pd.get("def", 0))
	player.level = int(pd.get("level", 1))
	player.xp = int(pd.get("xp", 0))
	player.xp_to_next = int(pd.get("xp_to_next", 30))
	player.atk_bonus = int(pd.get("atk_bonus", 0))
	player.def_bonus = int(pd.get("def_bonus", 0))
	player.inventory.clear()
	var inv_raw: Array = pd.get("inventory", [])
	for entry in inv_raw:
		if entry is Dictionary:
			player.inventory.append(Item.from_data(entry))

	enemies.clear()
	for entry in d.get("enemies", []):
		if entry is Dictionary:
			enemies.append(Enemy.from_data(entry))

	ground_items.clear()
	for entry in d.get("items", []):
		if entry is Dictionary:
			ground_items.append(Item.from_data(entry))

	depth = int(d.get("depth", 1))
	turn = int(d.get("turn", 0))
	floor_seed = int(d.get("floor_seed", 0))
	var st := int(d.get("state", int(State.PLAYING)))
	state = st if (st == State.PLAYING or st == State.DEAD or st == State.WON) else State.PLAYING
	inventory_open = false

	_update_fov()
	_log("Game loaded (depth %d, turn %d)." % [depth, turn])
	sync_ui()
	queue_redraw()
	return true


# ---------------------------------------------------------------- messaging

func _log(text: String) -> void:
	messages.append(text)
	if messages.size() > 60:
		messages.pop_front()


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return

	if state != State.PLAYING:
		if key.keycode == KEY_R or key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			new_game()
		elif key.keycode == KEY_ESCAPE:
			get_tree().quit()
		return

	if key.keycode == KEY_F5:
		if save_game():
			_log("Game saved.")
		else:
			_log("Could not save the game.")
		sync_ui()
		return

	if key.keycode == KEY_F9:
		if not load_game():
			_log("No save file found.")
			sync_ui()
		return

	if key.keycode == KEY_ESCAPE:
		get_tree().quit()
		return

	if key.keycode == KEY_I:
		inventory_open = not inventory_open
		sync_ui()
		return

	if key.keycode >= KEY_1 and key.keycode <= KEY_9:
		_use_item(int(key.keycode) - int(KEY_1))
		return

	var dx := 0
	var dy := 0
	var k := key.physical_keycode
	var kc := key.keycode

	if k == KEY_A or kc == KEY_LEFT or kc == KEY_H:
		dx = -1
	elif k == KEY_D or kc == KEY_RIGHT or kc == KEY_L:
		dx = 1

	if k == KEY_W or kc == KEY_UP or kc == KEY_K:
		dy = -1
	elif k == KEY_S or kc == KEY_DOWN or kc == KEY_J:
		dy = 1

	if dx != 0 or dy != 0:
		_act(dx, dy)
		return

	if kc == KEY_PERIOD or k == KEY_PERIOD or kc == KEY_SPACE or kc == KEY_KP_5 or k == KEY_KP_5:
		_wait()


# ---------------------------------------------------------------- rendering

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var font_size := 15

	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color("#0b0e14"))

	for y in DungeonGen.MAP_H:
		for x in DungeonGen.MAP_W:
			var i := y * DungeonGen.MAP_W + x
			if explored_map[i] == 0:
				continue
			var t := dungeon.tiles[i]
			var vis := visible_map[i] == 1
			var px := ORIGIN.x + x * TILE
			var py := ORIGIN.y + y * TILE
			var at := Vector2(px + 1, py + 13)
			var col: Color
			var glyph := "."

			if t == DungeonGen.TILE_WALL:
				glyph = "#"
				col = Color("#9fb2cf") if vis else Color("#2b3342")
			elif t == DungeonGen.TILE_STAIRS:
				glyph = ">"
				col = Color("#ffd76f") if vis else Color("#57492a")
			else:
				col = Color("#5f6d84") if vis else Color("#222936")

			draw_string(font, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)

	for it in ground_items:
		if not _in_map(it.pos):
			continue
		if visible_map[_idx(it.pos)] == 1:
			_draw_glyph(font, font_size, it.pos, it.glyph, it.color)

	for e in enemies:
		if not e.alive or not _in_map(e.pos):
			continue
		if visible_map[_idx(e.pos)] == 1:
			_draw_glyph(font, font_size, e.pos, e.glyph, e.color)

	_draw_glyph(font, font_size, player.pos, player.glyph, player.color)


func _draw_glyph(font: Font, font_size: int, cell: Vector2i, glyph: String, col: Color) -> void:
	var px := ORIGIN.x + cell.x * TILE
	var py := ORIGIN.y + cell.y * TILE
	draw_string(font, Vector2(px + 1, py + 13), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
