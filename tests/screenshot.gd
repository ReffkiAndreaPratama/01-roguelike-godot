extends Node

## Captures a real screenshot of the running game.
##   Godot --path . res://tests/screenshot.tscn
## Writes res://docs/screenshot.png and quits.

const OUT := "res://docs/screenshot.png"
const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var game: Game = null
var frame := 0
var phase := 0


func _ready() -> void:
	var packed := load("res://scenes/main.tscn")
	add_child(packed.instantiate())
	DirAccess.make_dir_recursive_absolute("res://docs")


func _process(_delta: float) -> void:
	frame += 1
	if frame == 1:
		game = get_node_or_null("Main/Game") as Game
		if game == null:
			push_error("game node missing")
			get_tree().quit(1)
			return
		# Explore a little so the screenshot shows fog of war and entities.
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		for i in 120:
			if game.state != Game.State.PLAYING:
				game.new_game()
			var off: Vector2i = DIRS[rng.randi_range(0, DIRS.size() - 1)]
			game._act(off.x, off.y)
			if rng.randf() < 0.1:
				game._wait()
		game.sync_ui()
		game.queue_redraw()
		return

	if frame < 4:
		return

	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT)
	if err != OK:
		push_error("could not save screenshot")
		get_tree().quit(1)
		return
	print("screenshot written: ", OUT, "  (", img.get_width(), "x", img.get_height(), ")")
	get_tree().quit(0)
