class_name FOV
extends RefCounted

## Field of view using line-of-sight ray casting (Bresenham).
## A cell is visible when an unobstructed line reaches it from the observer.

const RADIUS := 8


## Returns a MAP_W * MAP_H byte array where 1 = currently visible.
static func compute(dungeon: DungeonGen, origin: Vector2i, radius: int = RADIUS) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(DungeonGen.MAP_W * DungeonGen.MAP_H)
	out.fill(0)
	if not dungeon.in_bounds(origin.x, origin.y):
		return out

	var r2 := radius * radius
	var ox := origin.x
	var oy := origin.y
	for y in range(oy - radius, oy + radius + 1):
		if y < 0 or y >= DungeonGen.MAP_H:
			continue
		for x in range(ox - radius, ox + radius + 1):
			if x < 0 or x >= DungeonGen.MAP_W:
				continue
			var dx := x - ox
			var dy := y - oy
			if dx * dx + dy * dy > r2:
				continue
			var idx := y * DungeonGen.MAP_W + x
			if x == ox and y == oy:
				out[idx] = 1
			elif has_los(dungeon, origin, Vector2i(x, y)):
				out[idx] = 1
	return out


## True when a straight, unobstructed line exists between a and b.
## The origin cell itself never blocks.
static func has_los(dungeon: DungeonGen, a: Vector2i, b: Vector2i) -> bool:
	var x0 := a.x
	var y0 := a.y
	var x1 := b.x
	var y1 := b.y
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy

	while true:
		if x0 == x1 and y0 == y1:
			return true
		if not (x0 == a.x and y0 == a.y) and dungeon.is_wall(x0, y0):
			return false
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy
	return false
