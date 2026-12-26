# Venture Lord

A 2D isometric colony survival sim set in early English North America (1580s–1620s). The player leads a new colony of about 100 colonists and must keep it alive until the next supply ship arrives. When the ship comes, the player writes a report to England, and that report decides what the next ship brings.

Full design: **GAME_PLAN.md**. Read it before working on gameplay.

History: **JAMESTOWN_HISTORY.md** is the source of truth for Jamestown from 1607 to 1617: events, people, ships, buildings and their sizes, food, seasons and the Powhatan. Check it before any decision that rests on history, and do not research again what it already settles.

## Status

Milestone 1, step 1 is built (a wild map, the calendar, woodcutting, lumber camps), and so is the first part of step 2 (a roster of named people with skills, sent to building sites and lumber camps). There are no standing jobs: people belong to a building site until its work is done, or to a lumber camp, cook fire or fishing stage until they are moved, and do everything it needs, carrying included. A building is planned in its window first, with the best people picked already (each kind takes a set number), and reaches the sim only when the player presses Build. Its lumber must all be there by then, and is set aside for it. Exploring parties find the fish and the neighbors' town, which unlocks the fishing stage and the trading post, and buying seed corn unlocks fields. Rain stops building. A corn field keeps its people until the harvest is in. People get hungry, go to a cook fire by themselves or eat cold food from the stores, which wastes it, and can starve; the player sets the rations at the governor's desk; morale is full unless someone has a complaint, each of which the player can put right, and sets how fast they work; food comes from the ship's stores and from fishing spots that can be fished out, and it spoils. Cook fires burn timber and need water, which cooks fetch from the shore or from a well. The beach is backed by marsh, which can be built on but is unhealthy to live on. Bad water makes people sick after a while; wells in green hollows are always sweet, and others go foul in high summer. The neighbors come to a trading post with seed corn and food, for copper and axes. Seed corn is never eaten or spoiled. Corn can be planted too: fields take seed corn, are hoed all summer and picked before the frost. Finished buildings can be dismantled for half their lumber, storehouses only once they are empty. Cottages open up after the storehouse, and people complain of sleeping outside. Once a field's harvest is in, the player chooses whether to keep seed for another field. Corn does best on dark earth, in patches inland under oaks. Ships come from England about three times a year with food, axes, copper and settlers, check which of the Council's orders have been carried out, and bring more next time for each one. See GAME_PLAN.md for what is next. All art is drawn by code as a placeholder.

## Engine

- **Godot 4.8**, **GL Compatibility** renderer (2D game; keeps hardware requirements low and web export possible).
- **Godot 4 APIs only. Never write Godot 3 code.** Use `CharacterBody2D` not `KinematicBody2D`, `TileMapLayer` not the deprecated `TileMap`, `@export`/`@onready` annotations, `await` not `yield`, `signal.connect(callable)`, `super()`, `deg_to_rad`.
- **GDScript**, statically typed (`var x := ...`, typed params and returns). Indent with **tabs**.
- Load scripts with `preload()` constants rather than `class_name`, so headless runs work without an editor import.
- Godot on this Mac: `/Applications/Godot.app/Contents/MacOS/Godot`

## Commands (run from the project root)

- Run the game: `/Applications/Godot.app/Contents/MacOS/Godot --path .` (add `-- --seed=42` to pick the map)
- Test by hand: press `` ` `` or the Dev button in the game to change the weather, stores and axes, skip days or finish buildings. These go through `apply_command()` like any order (the `dev_` commands). When adding a system, add its controls here.
- Run a test: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/<test_name>.gd`
- Run all tests: `for t in tests/test_*.gd; do [ $t = tests/test_case.gd ] || /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://$t || echo "FAILED $t"; done`
- Check that scripts parse: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit` and read stderr for errors.
- Take screenshots: `/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tools/screenshot.gd -- --seed=1 --out=/tmp/shots --days=0,6,20 --zoom=0` (plays a simple opening; opens a window)
- After adding a script, run with `--headless --import` once so Godot writes its `.uid` file. Commit those files.

Always run the tests after changing simulation logic. After changing how something looks, take screenshots and look at them.

## Architecture: simulation separate from presentation

This is the most important rule in the project.

- **The simulation is plain data and logic.** No nodes, sprites, scenes or engine singletons in `scripts/sim/`. It holds colonists, stores, buildings, policies, neighbors, the ship window, events and the report.
- **It advances in fixed steps** via `tick(dt)` (or a whole-day step), so it works the same whether the game runs real-time, paused, or fast-forwarded.
- **It is deterministic.** All randomness goes through one seeded `RandomNumberGenerator` owned by the sim. Same seed + same player inputs = same result.
- **Player actions are commands** (assign labor, set ration level, send expedition, submit report) applied to the sim, never direct edits from UI code.
- **Presentation only reads sim state** and sends commands. Scenes in `scripts/view/` draw the map, colonists and UI from the sim each frame.
- **Sim state uses whole numbers** where it can. Godot's JSON rounds off some decimals, so a saved one can come back different.
- **Save/load is serialization** of the sim state to a `Dictionary` / JSON. Raise `SAVE_VERSION` in `colony.gd` whenever what is saved changes, so that old saves are refused and not misread.

This lets tests and balance runs simulate whole supply cycles headless, e.g. "run 200 seeds of the Jamestown 1607 scenario and report how many colonies starve before the ship arrives."

## Isometric rendering

- **Logical grid is square.** The sim works in grid coordinates (`Vector2i`) and knows nothing about isometric projection. Pathfinding uses `AStarGrid2D` on that square grid.
- **Projection happens only in the view**, through a `TileMapLayer` whose `TileSet` uses `tile_shape = TILE_SHAPE_ISOMETRIC` and `tile_layout = TILE_LAYOUT_DIAMOND_DOWN` (the default layout staggers rows and won't match the square grid), with a 2:1 tile size (placeholder 64×32). Convert with `map_to_local()` / `local_to_map()`; never hand-roll the math in more than one place.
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

## Layout

- `scripts/sim/`: pure-data simulation. Unit-tested.
  - `colony.gd`: the whole state, `tick()`, `apply_command()`, how settlers choose and do work, saving.
  - `world_map.gd`: terrain generation, trees, what blocks the way, path-finding.
  - `weather.gd`: dry spells and rain. `neighbors.gd`: the people who live here, their traders, prices and regard.
  - `settler.gd`, `building.gd`: data for one of each. `building_defs.gd`: what each kind of building is and costs. `crop.gd`: the corn in one field. `expedition.gd`: a party gone exploring.
  - `ship.gd`: when ships are due, and what each found and brought. `orders.gd`: what London wants done. `balance.gd`: every tunable number. `calendar.gd`, `names.gd`: dates and names.
- `scripts/view/`: scenes' scripts that draw the sim and handle input.
  - `main.gd`: runs the clock and turns input into commands. `hud.gd`: the bars, and opening the windows. `build_window.gd`: what can be built. `building_window.gd`: the window for one building, planned or placed. `row_grid.gd`: its tables. `roster.gd`: its page for choosing people. `people_window.gd`: everyone and how they are, and the jobs. `stores_window.gd`: goods, and everything built. `float_window.gd`: what the windows that can be dragged share. `explore_window.gd`: the quests, for sending people to explore, and what is known of the neighbors. `desk_window.gd`: the orders from London, rations, and advice. `advice.gd`: what the advisers say. `menu_window.gd`, `saves.gd`: saving and loading. `modal.gd`: what windows that cover the game share. `trade_window.gd`: while visitors are here to trade. `report_window.gd`: when explorers are back. `ship_window.gd`: when a ship is in. `portrait.gd`: the trader's likeness. `overview_map.gd`: the whole map in the corner. `plan.gd`: a building not yet placed. `dev_panel.gd`: testing controls, only in debug builds. `widgets.gd`: the panels' look and shared wording. The player reads "lumber" for what the code calls timber.
  - `objects_view.gd`: everything standing on the ground. `ground_view.gd`: terrain. `overlay_view.gd`: selection outlines. `weather_view.gd`: rain and dark skies.
  - `iso.gd`: the only place that converts between grid and screen. `placeholder_art.gd`, `field_art.gd`, `pen.gd`: code-drawn art.
- `scenes/`: `.tscn` files.
- `tests/`: headless tests extending `test_case.gd`; each exits 0 on pass, 1 on failure. `test_main_scene.gd` plays the real game through mouse and keyboard events.
- `tools/`: `screenshot.gd`; later, balance runners and asset scripts (e.g. Blender sprite rendering).

Planned: `assets/` (art, audio, fonts) and `docs/` (design notes beyond GAME_PLAN.md).

## Design pillars

- **Uncertainty:** the ship arrives within a window, not on a date.
- **Hard trade-offs:** every choice costs something.
- **Delayed consequences:** reports and relationships come back months later.
- **The report to England** is the signature mechanic: the player decides what to tell, hide and request.
- **Native peoples are actors with their own leaders, needs and memory**, never a single hostility meter.
