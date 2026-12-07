# Roguelike Dungeon Crawler

A complete, turn-based roguelike built with **Godot 4.7** and GDScript. No external
art assets — the whole game is rendered as ASCII glyphs through `draw_string()`, so the
project runs anywhere with zero imports.

![screenshot](docs/screenshot.png)

## Features

- **Procedural dungeons** — room-and-corridor generation (`scripts/dungeon.gd`), rooms
  guaranteed to be connected, stairs always reachable from the start.
- **Field of view** — Bresenham line-of-sight with a radius-8 light circle
  (`scripts/fov.gd`), plus persistent exploration memory (fog of war).
- **Turn-based combat** — 8-directional movement with corner-blocking, bump-to-attack,
  randomized damage, attack/defense stats.
- **Enemy AI** — a single breadth-first distance field is computed from the player once
  per turn; every enemy that can see you follows the gradient, enemies that cannot see
  you wander. Line of sight is checked per enemy.
- **6 monster types** unlocked by depth: rat, bat, snake, skeleton, orc, troll — each
  scaled by floor depth.
- **Inventory** — healing potions, swords and armor (equippable, permanent bonuses) and
  fire scrolls that burn everything in sight. 12-slot pack.
- **Leveling** — XP thresholds, max HP / ATK / DEF growth.
- **5-floor run** — descend with `>` stairs, escape at depth 5 to win.
- **Save / load** — full JSON serialization of the map, entities, inventory and
  progress to `user://roguelike_save.json`.
- **Headless test suite** — 76 assertions covering generation solvability, FOV,
  combat, items, progression, save round-trip and a 3000-turn soak test.

## Controls

| Key | Action |
|---|---|
| `W A S D` / arrows / `H J K L` | Move (8 directions) |
| `.` or `Space` | Wait one turn |
| `I` | Toggle inventory |
| `1`–`9` | Use / equip item in that slot |
| `F5` / `F9` | Save / load |
| `R` | Restart after death or victory |
| `Esc` | Quit |

## Running

Open the project in Godot 4.7+ and press **Play**, or from a terminal:

```powershell
Godot --path . 
```

## Tests

```powershell
# logic + soak tests (headless, exits 0 on success)
Godot --headless --path . res://tests/smoke.tscn

# render check: writes docs/screenshot.png
Godot --path . res://tests/screenshot.tscn
```

## Project layout

```
project.godot          project configuration (1280x720, GL Compatibility)
scenes/main.tscn       root scene: Game (Node2D) + UI (CanvasLayer)
scripts/
  game.gd              turn engine, input, rendering, save/load
  dungeon.gd           procedural map generation
  fov.gd               line-of-sight and visibility
  entity.gd            shared entity stats and damage
  player.gd            leveling, equipment, inventory
  enemy.gd             monster templates and scaling
  item.gd              item definitions and (de)serialization
  ui.gd                HUD: stats, HP bar, message log, inventory, overlays
tests/
  smoke.tscn/.gd       76-check headless test suite
  screenshot.tscn/.gd  renders the game and captures a PNG
docs/screenshot.png    captured gameplay screenshot
```

## Design notes

- **Rendering** is a single `_draw()` pass over the tile grid: floor and wall glyphs are
  tinted by visibility (bright = seen now, dim = seen before), then items, enemies and
  the player are drawn on top. Nothing is allocated per frame.
- **Enemy pathfinding** costs one BFS per turn over the whole map instead of one search
  per enemy, so a floor with 24 monsters stays trivially cheap.
- **Serialization** writes plain JSON with explicit array conversion, so save files stay
  readable and independent of Godot's packed-array encodings.
