class_name DungeonGen
extends RefCounted

## Procedural dungeon generator: rooms connected by corridors.
## Produces a tile grid, a list of rooms and a stairs position.

const TILE_WALL := 0
const TILE_FLOOR := 1
const TILE_STAIRS := 2

const MAP_W := 78
const MAP_H := 36

const MAX_ROOMS := 28
const ROOM_MIN := 5
const ROOM_MAX := 11

var tiles := PackedInt32Array()
var rooms: Array[Rect2i] = []
var stairs := Vector2i.ZERO

var _rng := RandomNumberGenerator.new()


## Build a fresh dungeon for the given seed.
func generate(seed_value: int) -> void:
	_rng.seed = seed_value
	tiles.resize(MAP_W * MAP_H)
	tiles.fill(TILE_WALL)
	rooms.clear()

	var placed := 0
	var attempts := 0
	while placed < MAX_ROOMS and attempts < 600:
		attempts += 1
		var w := _rng.randi_range(ROOM_MIN, ROOM_MAX)
		var h := _rng.randi_range(ROOM_MIN, ROOM_MAX)
		var x := _rng.randi_range(1, MAP_W - w - 2)
		var y := _rng.randi_range(1, MAP_H - h - 2)
		var room := Rect2i(x, y, w, h)
		if _overlaps(room):
			continue
		_carve(room)
		if rooms.size() > 0:
			_connect(rooms[rooms.size() - 1], room)
		rooms.append(room)
		placed += 1

	if rooms.is_empty():
		var fallback := Rect2i(int(MAP_W / 2) - 4, int(MAP_H / 2) - 4, 9, 9)
		_carve(fallback)
		rooms.append(fallback)

	stairs = _room_center(rooms[rooms.size() - 1])
	set_tile(stairs, TILE_STAIRS)


func _overlaps(room: Rect2i) -> bool:
	for r in rooms:
		if r.grow(1).intersects(room):
			return true
	return false


func _carve(room: Rect2i) -> void:
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			tiles[y * MAP_W + x] = TILE_FLOOR


func _connect(a: Rect2i, b: Rect2i) -> void:
	var c1 := _room_center(a)
	var c2 := _room_center(b)
	if _rng.randf() < 0.5:
		_carve_h(c1.x, c2.x, c1.y)
		_carve_v(c1.y, c2.y, c2.x)
	else:
		_carve_v(c1.y, c2.y, c1.x)
		_carve_h(c1.x, c2.x, c2.y)


func _carve_h(x0: int, x1: int, y: int) -> void:
	for x in range(mini(x0, x1), maxi(x0, x1) + 1):
		_set_floor(x, y)


func _carve_v(y0: int, y1: int, x: int) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		_set_floor(x, y)


func _set_floor(x: int, y: int) -> void:
	if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
		return
	tiles[y * MAP_W + x] = TILE_FLOOR


func _room_center(room: Rect2i) -> Vector2i:
	return Vector2i(
		room.position.x + int(room.size.x / 2),
		room.position.y + int(room.size.y / 2)
	)


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < MAP_W and y < MAP_H


func tile_at(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return TILE_WALL
	return tiles[y * MAP_W + x]


func tile_atv(v: Vector2i) -> int:
	return tile_at(v.x, v.y)


func is_wall(x: int, y: int) -> bool:
	return tile_at(x, y) == TILE_WALL


func is_wallv(v: Vector2i) -> bool:
	return is_wall(v.x, v.y)


func set_tile(v: Vector2i, t: int) -> void:
	if in_bounds(v.x, v.y):
		tiles[v.y * MAP_W + v.x] = t
