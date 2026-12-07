class_name GameUI
extends CanvasLayer

## Heads-up display: stats, health bar, message log, inventory and overlays.

const PANEL_TOP := 576
const VIEW_W := 1280
const VIEW_H := 720

const BG := Color("#12161f")
const FG_TEXT := Color("#e6edf7")
const DIM_TEXT := Color("#8fa3c0")

var game: Game = null

var root: Control = null
var stats_label: Label = null
var hint_label: Label = null
var log_label: Label = null
var hp_bg: ColorRect = null
var hp_fg: ColorRect = null
var hp_text: Label = null
var inv_panel: PanelContainer = null
var inv_label: Label = null
var overlay: ColorRect = null
var overlay_label: Label = null


func _ready() -> void:
	layer = 10
	_build()

	game = get_node("../Game") as Game
	if game != null:
		game.attach_ui(self)


func _build() -> void:
	root = Control.new()
	root.name = "Root"
	root.position = Vector2.ZERO
	root.size = Vector2(VIEW_W, VIEW_H)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bottom := ColorRect.new()
	bottom.position = Vector2(0, PANEL_TOP)
	bottom.size = Vector2(VIEW_W, VIEW_H - PANEL_TOP)
	bottom.color = BG
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)

	var divider := ColorRect.new()
	divider.position = Vector2(0, PANEL_TOP)
	divider.size = Vector2(VIEW_W, 2)
	divider.color = Color("#3b465c")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(divider)

	hint_label = _label(Vector2(16, 580), Vector2(1248, 16), 12, DIM_TEXT)
	hint_label.text = "WASD/arrows/HJKL move  ·  . or Space wait  ·  I inventory  ·  1-9 use item  ·  F5 save  ·  F9 load  ·  ESC quit"

	stats_label = _label(Vector2(16, 596), Vector2(1248, 22), 17, FG_TEXT)

	hp_bg = ColorRect.new()
	hp_bg.position = Vector2(16, 622)
	hp_bg.size = Vector2(360, 14)
	hp_bg.color = Color("#3a1620")
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bg)

	hp_fg = ColorRect.new()
	hp_fg.position = Vector2(16, 622)
	hp_fg.size = Vector2(360, 14)
	hp_fg.color = Color("#46d17a")
	hp_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_fg)

	hp_text = _label(Vector2(386, 619), Vector2(400, 18), 14, FG_TEXT)

	log_label = _label(Vector2(16, 642), Vector2(1248, 74), 13, Color("#c3cfe0"))
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_build_inventory()
	_build_overlay()


func _build_inventory() -> void:
	inv_panel = PanelContainer.new()
	inv_panel.position = Vector2(830, 44)
	inv_panel.custom_minimum_size = Vector2(430, 0)
	inv_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#12161f")
	style.border_color = Color("#3b465c")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	inv_panel.add_theme_stylebox_override("panel", style)

	inv_label = Label.new()
	inv_label.add_theme_font_size_override("font_size", 15)
	inv_label.add_theme_color_override("font_color", FG_TEXT)
	inv_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_panel.add_child(inv_label)

	inv_panel.visible = false
	root.add_child(inv_panel)


func _build_overlay() -> void:
	overlay = ColorRect.new()
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(VIEW_W, VIEW_H)
	overlay.color = Color(0.02, 0.03, 0.05, 0.84)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)

	overlay_label = Label.new()
	overlay_label.position = Vector2.ZERO
	overlay_label.size = Vector2(VIEW_W, VIEW_H)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_label.add_theme_font_size_override("font_size", 26)
	overlay_label.add_theme_color_override("font_color", FG_TEXT)
	overlay_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(overlay_label)


func _label(pos: Vector2, size: Vector2, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


# ------------------------------------------------------------------ refresh

func refresh(g: Game) -> void:
	if not is_node_ready() or root == null:
		return
	var p := g.player

	stats_label.text = "HP %d/%d      Level %d      XP %d/%d      Depth %d/%d      Turn %d      ATK %d      DEF %d" % [
		p.hp, p.max_hp,
		p.level, p.xp, p.xp_to_next,
		g.depth, Game.WIN_DEPTH,
		g.turn, p.total_atk(), p.total_def(),
	]

	var ratio := clampf(float(p.hp) / float(maxi(1, p.max_hp)), 0.0, 1.0)
	hp_fg.size.x = 360.0 * ratio
	if ratio > 0.5:
		hp_fg.color = Color("#46d17a")
	elif ratio > 0.25:
		hp_fg.color = Color("#ffb020")
	else:
		hp_fg.color = Color("#ff4d4d")

	hp_text.text = "HP %d / %d" % [p.hp, p.max_hp]

	var start := maxi(0, g.messages.size() - 4)
	log_label.text = "\n".join(g.messages.slice(start))

	inv_panel.visible = g.inventory_open
	if g.inventory_open:
		inv_label.text = _inventory_text(g)

	match g.state:
		Game.State.DEAD:
			overlay.visible = true
			overlay_label.text = "YOU DIED\n\nDepth %d  ·  Level %d  ·  %d turns\n\nPress R to adventure again" % [
				g.depth, p.level, g.turn,
			]
		Game.State.WON:
			overlay.visible = true
			overlay_label.text = "VICTORY!\n\nYou escaped the dungeon at depth %d\nin %d turns, at level %d.\n\nPress R to descend once more" % [
				g.depth, g.turn, p.level,
			]
		_:
			overlay.visible = false


func _inventory_text(g: Game) -> String:
	var p := g.player
	var lines: Array[String] = []
	lines.append("INVENTORY  (press 1-9 to use, I to close)")
	lines.append("ATK %d   DEF %d   Level %d" % [p.total_atk(), p.total_def(), p.level])
	lines.append("")
	if p.inventory.is_empty():
		lines.append("  (empty — go explore)")
	else:
		for i in p.inventory.size():
			var it: Item = p.inventory[i]
			lines.append("  %d. %s — %s" % [i + 1, it.display_name, it.desc])
	return "\n".join(lines)
