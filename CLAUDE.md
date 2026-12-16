# Venture Lord

A 2D isometric colony survival sim set in early English North America (1580s–1620s). The player leads a new colony of about 100 colonists and must keep it alive until the next supply ship arrives. When the ship comes, the player writes a report to England, and that report decides what the next ship brings.

Full design: **GAME_PLAN.md**. Read it before working on gameplay.

## Status

Planning only. No Godot project has been created yet. When it is, update this file's Commands and Layout sections to match what actually exists.

## Engine

- **Godot 4.8**, **GL Compatibility** renderer (2D game; keeps hardware requirements low and web export possible).
- **Godot 4 APIs only. Never write Godot 3 code.** Use `CharacterBody2D` not `KinematicBody2D`, `TileMapLayer` not the deprecated `TileMap`, `@export`/`@onready` annotations, `await` not `yield`, `signal.connect(callable)`, `super()`, `deg_to_rad`.
- **GDScript**, statically typed (`var x := ...`, typed params and returns). Indent with **tabs**.
- Load scripts with `preload()` constants rather than `class_name`, so headless runs work without an editor import.
- Godot on this Mac: `/Applications/Godot.app/Contents/MacOS/Godot`

## Commands (run from the project root, once the project exists)

- Run the game: `/Applications/Godot.app/Contents/MacOS/Godot --path .`
- Run a test: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/<test_name>.gd`
- Check that scripts parse: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit` and read stderr for errors.

Always run the tests after changing simulation logic.

## Architecture: simulation separate from presentation

This is the most important rule in the project.

- **The simulation is plain data and logic.** No nodes, sprites, scenes or engine singletons in `scripts/sim/`. It holds colonists, stores, buildings, policies, neighbors, the ship window, events and the report.
- **It advances in fixed steps** via `tick(dt)` (or a whole-day step), so it works the same whether the game runs real-time, paused, or fast-forwarded.
- **It is deterministic.** All randomness goes through one seeded `RandomNumberGenerator` owned by the sim. Same seed + same player inputs = same result.
- **Player actions are commands** (assign labor, set ration level, send expedition, submit report) applied to the sim, never direct edits from UI code.
- **Presentation only reads sim state** and sends commands. Scenes in `scripts/view/` draw the map, colonists and UI from the sim each frame.
- **Save/load is serialization** of the sim state to a `Dictionary` / JSON.

This lets tests and balance runs simulate whole supply cycles headless, e.g. "run 200 seeds of the Jamestown 1607 scenario and report how many colonies starve before the ship arrives."

## Isometric rendering

- **Logical grid is square.** The sim works in grid coordinates (`Vector2i`) and knows nothing about isometric projection. Pathfinding uses `AStarGrid2D` on that square grid.
- **Projection happens only in the view**, through a `TileMapLayer` whose `TileSet` uses `tile_shape = TILE_SHAPE_ISOMETRIC` with a 2:1 tile size (placeholder 64×32). Convert with `map_to_local()` / `local_to_map()`; never hand-roll the math in more than one place.
- **Depth sorting:** enable `y_sort_enabled` on the world node. Sprite origins sit at the feet / ground contact point. Multi-tile buildings sort by their front-most (bottom) corner.
- **Colonists** use 8-direction sprite sheets. About 100 on screen is fine as individual nodes; switch to batched drawing only if profiling says so.
- **Camera:** `Camera2D` with edge/WASD pan and stepped zoom.

## Art direction

Inspired by **Age of Empires II**: a detailed, pre-rendered look rather than pixel art.

- Naturalistic but rich colors: lush grass, dense forests, sandy shores, muddy marsh.
- Small units with strong, readable silhouettes; class readable at a glance (gentleman, laborer, soldier, specialist).
- Buildings that grow visibly in detail as the colony develops.
- UI framed like period documents: parchment, wood, iron, serif lettering. The report to England looks like a letter.
- **All art is original.** Take inspiration from the style; never copy or trace Age of Empires assets.
- Likely pipeline: model in Blender and render 8 directions to sprite sheets with a Python script (how AoE II–era games made their sprites). Until then, use generated placeholder shapes.

## Layout (planned)

- `scripts/sim/`: pure-data simulation (colony, colonists, stores, policies, neighbors, Spanish attention, ship window, report). Unit-tested.
- `scripts/view/`: scenes and scripts that draw the sim and handle input.
- `scenes/`: `.tscn` files.
- `tests/`: headless tests. Each is a `SceneTree` script that exits 0 on pass, 1 on failure.
- `tools/`: balance runners and asset scripts (e.g. Blender sprite rendering).
- `assets/`: art, audio, fonts.
- `docs/`: design notes beyond GAME_PLAN.md.

## Design pillars

- **Uncertainty:** the ship arrives within a window, not on a date.
- **Hard trade-offs:** every choice costs something.
- **Delayed consequences:** reports and relationships come back months later.
- **The report to England** is the signature mechanic: the player decides what to tell, hide and request.
- **Native peoples are actors with their own leaders, needs and memory**, never a single hostility meter.
