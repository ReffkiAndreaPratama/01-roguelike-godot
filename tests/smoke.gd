extends Node

## Headless smoke test. Run with:
##   Godot --headless --path . res://tests/smoke.tscn
## Exits with code 0 when everything passes, 1 otherwise.

const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var failures: Array[String] = []
var checks := 0
var game: Game = null
var ui: GameUI = null
var _started := false


func _ready() -> void:
	var packed := load("res://scenes/main.tscn")
	if packed == null:
		_fail("could not load main.tscn")
		_finish()
		return
	add_child(packed.instantiate())


func _process(_delta: float) -> void:
	if _started:
		return
	_started = true

	game = get_node_or_null("Main/Game") as Game
	ui = get_node_or_null("Main/UI") as GameUI
	if game == null or ui == null:
		_fail("scene nodes missing (game=%s ui=%s)" % [str(game != null), str(ui != null)])
		_finish()
		return
	if not game.is_node_ready() or not ui.is_node_ready():
		_fail("scene never became ready")
		_finish()
		return

	_check(ui.game == game, "UI holds a back-reference to Game")
	_check(game.ui == ui, "Game holds a back-reference to UI")

	_test_dungeon(game)
	_test_fov()
	_test_combat(game)
	_test_items(game)
	_test_stairs(game)
	_test_save_load(game)
	_test_play_session(game)
	_test_death(game)

	_finish()


# ------------------------------------------------------------------ dungeon

func _test_dungeon(g: Game) -> void:
	_check(g.dungeon.rooms.size() >= 2, "dungeon has rooms (%d)" % g.dungeon.rooms.size())
	_check(g.dungeon.tile_atv(g.player.pos) == DungeonGen.TILE_FLOOR, "player starts on floor")
	_check(g.dungeon.tile_atv(g.dungeon.stairs) == DungeonGen.TILE_STAIRS, "stairs exist on floor")
	_check(g.player.pos != g.dungeon.stairs, "stairs are not on the player")

	var reachable := _reachable(g, g.player.pos)
	_check(reachable.has(g.dungeon.stairs), "stairs are reachable from the start")
	for room in g.dungeon.rooms:
		var c := Vector2i(room.position.x + int(room.size.x / 2), room.position.y + int(room.size.y / 2))
		_check(reachable.has(c), "room at %s is connected" % c)

	_check(g.enemies.size() >= 5, "enemies spawned (%d)" % g.enemies.size())
	_check(g.ground_items.size() >= 3, "items spawned (%d)" % g.ground_items.size())
	var enemy_on_wall := false
	for e in g.enemies:
		if g.dungeon.is_wallv(e.pos):
			enemy_on_wall = true
	_check(not enemy_on_wall, "no enemy spawns inside a wall")

	g._build_floor()
	_check(g.dungeon.rooms.size() >= 2, "rebuilt floor has rooms")
	_check(_reachable(g, g.player.pos).has(g.dungeon.stairs), "rebuilt floor is solvable")
	g.new_game()


func _reachable(g: Game, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for off in DIRS:
			var n: Vector2i = cur + off
			if not g.dungeon.in_bounds(n.x, n.y) or g.dungeon.is_wallv(n):
				continue
			if seen.has(n):
				continue
			seen[n] = true
			queue.append(n)
	return seen


# ------------------------------------------------------------------ fov

func _test_fov() -> void:
	var d := DungeonGen.new()
	d.generate(12345)
	var origin := Vector2i(1, 1)
	var vis := FOV.compute(d, origin, 4)
	_check(vis[origin.y * DungeonGen.MAP_W + origin.x] == 1, "origin is always visible")

	var far := Vector2i(70, 35)
	var idx := far.y * DungeonGen.MAP_W + far.x
	_check(idx >= 0 and idx < vis.size(), "far cell index in range")
	_check(vis[idx] == 0, "cell outside radius is not visible")

	var d2 := DungeonGen.new()
	d2.tiles.resize(DungeonGen.MAP_W * DungeonGen.MAP_H)
	d2.tiles.fill(DungeonGen.TILE_FLOOR)
	d2.set_tile(Vector2i(5, 5), DungeonGen.TILE_WALL)
	_check(FOV.has_los(d2, Vector2i(3, 5), Vector2i(5, 5)) == true, "the wall itself is seen")
	_check(FOV.has_los(d2, Vector2i(3, 5), Vector2i(7, 5)) == false, "wall blocks the line of sight")
	_check(FOV.has_los(d2, Vector2i(3, 4), Vector2i(7, 4)) == true, "clear lane stays open")


# ------------------------------------------------------------------ combat

func _test_combat(g: Game) -> void:
	g.new_game()
	g.enemies.clear()
	var foe := Enemy.create("rat", g.player.pos + Vector2i(1, 0), 1)
	g.enemies.append(foe)
	var hp_before := foe.hp
	g._act(1, 0)
	_check(foe.hp < hp_before, "attacking an adjacent enemy deals damage")
	_check(g.turn == 1, "attacking consumes a turn")

	var guard := 0
	while foe.alive and guard < 50:
		guard += 1
		g._act(1, 0)
		if g.state != Game.State.PLAYING:
			break
	_check(not foe.alive, "enemy dies after enough hits")
	_check(g.player.xp > 0, "killing grants experience (%d)" % g.player.xp)
	_check(g.enemies.is_empty(), "dead enemy is removed from the field")


func _test_items(g: Game) -> void:
	g.new_game()
	g.enemies.clear()
	g.player.hp = 1
	g.player.inventory.clear()
	g.player.inventory.append(Item.create(Item.Kind.POTION, Vector2i.ZERO, 1))
	g._use_item(0)
	_check(g.player.hp > 1, "potion heals (%d HP)" % g.player.hp)
	_check(g.player.inventory.is_empty(), "consumed potion leaves the pack")

	g.player.inventory.append(Item.create(Item.Kind.SWORD, Vector2i.ZERO, 1))
	var atk_before := g.player.total_atk()
	g._use_item(0)
	_check(g.player.total_atk() > atk_before, "sword raises attack")
	_check(g.player.inventory.is_empty(), "equipped sword leaves the pack")

	g.player.inventory.append(Item.create(Item.Kind.ARMOR, Vector2i.ZERO, 1))
	var def_before := g.player.total_def()
	g._use_item(0)
	_check(g.player.total_def() > def_before, "armor raises defense")

	g.enemies.clear()
	g.player.hp = 999
	g.player.max_hp = 999
	var victim := Enemy.create("troll", g.player.pos + Vector2i(1, 0), 1)
	g.enemies.append(victim)
	g.player.inventory.append(Item.create(Item.Kind.SCROLL, Vector2i.ZERO, 1))
	g._use_item(0)
	_check(victim.hp < victim.max_hp, "fire scroll damages a visible enemy")


# ------------------------------------------------------------------ stairs

func _test_stairs(g: Game) -> void:
	g.new_game()
	g.enemies.clear()
	var stepped := false
	for off in DIRS:
		var n: Vector2i = g.dungeon.stairs + off
		if g.dungeon.in_bounds(n.x, n.y) and not g.dungeon.is_wallv(n):
			g.player.pos = n
			g._act(g.dungeon.stairs.x - n.x, g.dungeon.stairs.y - n.y)
			stepped = true
			break
	_check(stepped, "found a walkable approach to the stairs")
	_check(g.depth == 2, "stepping on stairs descends (depth=%d)" % g.depth)
	_check(g.dungeon.tile_atv(g.player.pos) == DungeonGen.TILE_FLOOR, "player starts the new floor on floor")

	var guard := 0
	while g.state == Game.State.PLAYING and guard < 20:
		guard += 1
		g.enemies.clear()
		var st: Vector2i = g.dungeon.stairs
		var done := false
		for off in DIRS:
			var n: Vector2i = st + off
			if g.dungeon.in_bounds(n.x, n.y) and not g.dungeon.is_wallv(n):
				g.player.pos = n
				g._act(st.x - n.x, st.y - n.y)
				done = true
				break
		if not done:
			break
	_check(g.state == Game.State.WON, "reaching the surface wins the run (state=%d)" % g.state)
	g.new_game()


# ------------------------------------------------------------------ save / load

func _test_save_load(g: Game) -> void:
	g.new_game()
	g.depth = 3
	g.turn = 77
	g.player.level = 4
	g.player.xp = 12
	g.player.atk_bonus = 5
	g.player.hp = 13
	g.player.inventory.append(Item.create(Item.Kind.POTION, Vector2i.ZERO, 2))
	var enemy_pos: Vector2i = g.enemies[0].pos
	var enemy_hp: int = g.enemies[0].hp
	var tile_count: int = g.dungeon.tiles.size()

	_check(g.save_game(), "save_game succeeds")
	g.new_game()
	_check(g.depth == 1, "new game resets depth")
	_check(g.load_game(), "load_game succeeds")
	_check(g.depth == 3, "depth restored (%d)" % g.depth)
	_check(g.turn == 77, "turn restored (%d)" % g.turn)
	_check(g.player.level == 4, "level restored")
	_check(g.player.atk_bonus == 5, "equipment bonus restored")
	_check(g.player.hp == 13, "hp restored")
	_check(g.player.inventory.size() == 1, "inventory restored")
	_check(g.player.inventory[0].kind == Item.Kind.POTION, "inventory item kind restored")
	_check(g.dungeon.tiles.size() == tile_count, "tile map restored")
	_check(g.enemies.size() > 0, "enemies restored")
	_check(g.enemies[0].pos == enemy_pos, "enemy position restored")
	_check(g.enemies[0].hp == enemy_hp, "enemy hp restored")
	_check(_reachable(g, g.player.pos).has(g.dungeon.stairs), "restored floor is solvable")


# ------------------------------------------------------------------ long run

func _test_play_session(g: Game) -> void:
	g.new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 987654321
	var acts := 0
	for i in 3000:
		if g.state != Game.State.PLAYING:
			g.new_game()
		var off: Vector2i = DIRS[rng.randi_range(0, DIRS.size() - 1)]
		g._act(off.x, off.y)
		acts += 1
		if rng.randf() < 0.05:
			g._wait()
	_check(acts == 3000, "3000 turns executed without crashing")
	_check(g.turn >= 0, "turn counter is sane (%d)" % g.turn)
	_check(g.explored_map.size() == DungeonGen.MAP_W * DungeonGen.MAP_H, "explored map has full size")

	var before := g.inventory_open
	g.inventory_open = not before
	g.sync_ui()
	g.inventory_open = before
	g.sync_ui()
	_check(true, "UI refresh survives inventory toggle")


# ------------------------------------------------------------------ death

func _test_death(g: Game) -> void:
	g.new_game()
	g.enemies.clear()
	g.dungeon.tiles.fill(DungeonGen.TILE_FLOOR)
	g.player.pos = Vector2i(10, 10)
	g.player.hp = 1
	g.player.def = 0
	var foe := Enemy.create("troll", Vector2i(11, 10), 1)
	foe.atk = 50
	g.enemies.append(foe)
	g._enemy_turn()
	_check(g.state == Game.State.DEAD, "lethal blow sets the dead state")
	_check(g.player.hp == 0, "dead player has 0 HP")
	g._act(1, 0)
	_check(g.state == Game.State.DEAD, "the dead cannot act")
	g.new_game()
	_check(g.state == Game.State.PLAYING, "restart returns to play")
	_check(g.player.hp == g.player.max_hp, "restart fully heals")


# ------------------------------------------------------------------ harness

func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)
		print("FAIL  ", label)
	else:
		print("ok    ", label)


func _fail(label: String) -> void:
	failures.append(label)
	print("FAIL  ", label)


func _finish() -> void:
	print("")
	if failures.is_empty():
		print("SMOKE TEST PASSED  (%d checks)" % checks)
	else:
		print("SMOKE TEST FAILED  (%d/%d checks failed)" % [failures.size(), checks])
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)
