# Venture Lord

A historically grounded sim of early English colony building on the North American east coast, mostly the Jamestown era (1607–1610). The player is the governor, and has three years to keep the colony alive and stay in favor with the Virginia Company and the Crown. Each supply ship brings people, goods, new objectives and an evaluation.

- **docs/game-mechanics-and-overview.md** is the design: what the game is. Read it before working on gameplay.
- **GAME_PLAN.md** is how we get there: decisions beyond the design, the roadmap, and what the prototype does and taught us. Read its first half before starting anything new.
- Where they disagree, the design wins, except for GAME_PLAN.md's "Decisions beyond the design". Don't edit the design doc unless asked.

## Status

The code is a playable prototype that came before the design. It is being refactored toward the design a step at a time, not restarted. See the roadmap in GAME_PLAN.md for what is next. What follows is what the code does today, not what the game should do.

The map has hills: slopes slow people down, buildings need level ground, and nobody can climb a bluff. Milestone 1, step 1 is built (a wild map, the calendar, woodcutting, lumber camps), and so is the first part of step 2 (a roster of named people with skills, sent to building sites and lumber camps). There are no standing jobs: people belong to a building site until its work is done, or to a lumber camp, cook fire or fishing stage until they are moved, and do everything it needs, carrying included. A building is planned in its window first, with the best people picked already (each kind takes a set number), and reaches the sim only when the player presses Build. Its lumber must all be there by then, and is set aside for it. Exploring parties find the fish and the neighbors' town, which unlocks the fishing stage and the trading post, and buying seed corn unlocks fields. Rain stops building. A corn field keeps its people until the harvest is in. People get hungry, go to a cook fire by themselves or eat cold food from the stores, which wastes it, and can starve; the player sets the rations at the governor's desk; morale is full unless someone has a complaint, each of which the player can put right, and sets how fast they work; food comes from the ship's stores and from fishing spots that can be fished out, and it spoils. Cook fires burn timber and need water, which cooks fetch from the shore or from a well. The beach is backed by marsh, which can be built on but is unhealthy to live on. Bad water makes people sick after a while; wells in green hollows are always sweet, and others go foul in high summer. The neighbors come to a trading post with seed corn and food, for copper and axes. Seed corn is never eaten or spoiled. Corn can be planted too: fields take seed corn, are hoed all summer and picked before the frost. Finished buildings can be dismantled for half their lumber, storehouses only once they are empty. Cottages open up after the storehouse, and people complain of sleeping outside. Once a field's harvest is in, the player chooses whether to keep seed for another field. Corn does best on dark earth, in patches inland under oaks. Ships come from England about three times a year with food, axes, copper and settlers, check which of the Council's orders have been carried out, and bring more next time for each one. All art is drawn by code as a placeholder.

## Engine

- **Godot 4.8**, **Mobile** renderer (which is for desktops too). Compatibility was about 15 times slower at animating people, so the game can't be exported to the web.
- **Godot 4 APIs only. Never write Godot 3 code.** Use `CharacterBody2D` not `KinematicBody2D`, `TileMapLayer` not the deprecated `TileMap`, `@export`/`@onready` annotations, `await` not `yield`, `signal.connect(callable)`, `super()`, `deg_to_rad`.
- **GDScript**, statically typed (`var x := ...`, typed params and returns). Indent with **tabs**.
- Load scripts with `preload()` constants rather than `class_name`, so headless runs work without an editor import.
- Godot on this Mac: `/Applications/Godot.app/Contents/MacOS/Godot`

## Commands (run from the project root)

- Run the game: `/Applications/Godot.app/Contents/MacOS/Godot --path .` (add `-- --seed=42` to pick the map, and `--sea=west` or, for a cape, `--sea=south,east` to say where the sea is)
- Test by hand: press `` ` `` or the Dev button in the game to change the weather, stores and axes, skip days or finish buildings. These go through `apply_command()` like any order (the `dev_` commands). When adding a system, add its controls here.
- Run a test: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/<test_name>.gd`
- Run all tests: `for t in tests/test_*.gd; do [ $t = tests/test_case.gd ] || /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://$t || echo "FAILED $t"; done`
- Check that scripts parse: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit` and read stderr for errors.
- Take screenshots: `/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tools/screenshot.gd -- --seed=1 --out=/tmp/shots --days=0,6,20 --zoom=0` (plays a simple opening; opens a window)
- Run the 3D test scene: `/Applications/Godot.app/Contents/MacOS/Godot --path . res://prototypes/view_3d/view_3d.tscn` (add `-- --seed=2` for another map)
- Check the 3D test scene: `/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://prototypes/view_3d/check.gd -- --do=shots,controls,clicks,speed --out=/tmp/shots`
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

## Rendering: moving from 2D to 3D

The game is moving to 3D with a fixed, angled camera, so that it still looks isometric. A test scene in `prototypes/view_3d/` has confirmed the look and the speed (GAME_PLAN.md, "What the 3D test showed"). Learn from it, and take what is good, but the game never loads anything from `prototypes/`. Until the 3D view replaces it, the 2D view is what runs: keep it working, but don't build new things on it that 3D would throw away.

**Always true**
- **No side of the map is special.** The sea can be on any side, or several. Outside `map_maker.gd`, never take it to be in the east, or inland to be west: ask `map.seaward`, `map.inland()`, `map.leftward()` or `map.is_water()`. `test_places.gd` plays with the sea all round. Run it after touching anything to do with the shore.
- **The logical grid is square.** The sim works in grid coordinates (`Vector2i`), with a whole-number height for each corner of a cell (`map.step_at()`, `map.slope_at()`). It knows nothing about the camera or the 3D world.
- **Converting between grid and world happens in one place** in the view. Never hand-roll it anywhere else.

**The 3D view (to build)**
- An orthographic `Camera3D` at a fixed angle, with edge/WASD pan, stepped zoom and quarter turns.
- The ground is a mesh built from the sim's heights, in chunks, with clear steps in height as in RollerCoaster Tycoon.
- Clicking casts a ray at the ground to find the cell.
- Trees and other things there are many of are drawn with `MultiMeshInstance3D`, not a node each.
- Colonists share one skeleton and one set of animations. Clothes and tools are attached to it.
- Fog of war comes from sim state and is only drawn by the view.

**The 2D view (today)**
- A `TileMapLayer` with `TILE_SHAPE_ISOMETRIC` and `TILE_LAYOUT_DIAMOND_DOWN`, 64×32 tiles. `iso.gd` does all the converting.
- `y_sort_enabled` on the world node. Sprite origins sit at the feet, and buildings sort by their front corner.

## Art direction

Inspired by **Age of Empires II**: a detailed, naturalistic look rather than pixel art, now with 3D models lit and shaded to feel like it.

- Naturalistic but rich colors: lush grass, dense forests, sandy shores, muddy marsh.
- Small units with strong, readable silhouettes; class readable at a glance (gentleman, laborer, soldier, specialist).
- Buildings that grow visibly in detail as the colony develops.
- UI framed like period documents: parchment, wood, iron, serif lettering. The report to England looks like a letter.
- **All art is original.** Take inspiration from the style; never copy or trace Age of Empires assets.
- Likely pipeline: model and animate in Blender, and bring it in as glTF. Until then, use generated placeholder shapes.

## Layout

- `scripts/sim/`: pure-data simulation. Unit-tested.
  - `colony.gd`: the whole state, `tick()`, `apply_command()`, looking up people, buildings and goods, and saving.
  - One file for each system, as static functions given the colony (`Farming.can_plant(sim)`). They change its state and keep none of their own. A new system gets its own file; don't grow `colony.gd`. The view may call the ones that only ask something, and never the ones that change anything.
    - *People:* `tasks.gd`: what each settler does from tick to tick, and walking. `crews.gd`: who works where. `morale.gd`, `health.gd`, `housing.gd`. `newcomers.gd`: people who join.
    - *Work:* `construction.gd`: placing, building and dismantling. `woodcutting.gd`, `farming.gd`, `fishing.gd`, `kitchens.gd`. `hauling.gd`: carrying, and piles on the ground. `claims.gd`: who is already fetching what.
    - *Food and water:* `food.gd`: eating and spoiling. `water.gd`.
    - *Beyond the colony:* `exploring.gd`, `trading.gd`, `supply.gd`: ships landing.
    - `dev.gd`: the `dev_` commands.
  - `world_map.gd`: what a map is: terrain, heights, trees, what blocks the way, path-finding. `map_maker.gd` and `hills.gd`: making one. `place.gd`: what sort of place to make, such as where the sea is.
  - `weather.gd`: dry spells and rain. `neighbors.gd`: the people who live here, their traders, prices and regard.
  - `settler.gd`, `building.gd`: data for one of each. `building_defs.gd`: what each kind of building is and costs. `crop.gd`: the corn in one field. `expedition.gd`: a party gone exploring.
  - `ship.gd`: when ships are due, and what each found and brought. `orders.gd`: what London wants done. `balance.gd`: every tunable number. `calendar.gd`, `names.gd`: dates and names.
- `scripts/view/`: scenes' scripts that draw the sim and handle input.
  - `main.gd`: runs the clock and turns input into commands. `hud.gd`: the bars, and opening the windows. `build_window.gd`: what can be built. `building_window.gd`: the window for one building, planned or placed. `row_grid.gd`: its tables. `roster.gd`: its page for choosing people. `people_window.gd`: everyone and how they are, and the jobs. `stores_window.gd`: goods, and everything built. `float_window.gd`: what the windows that can be dragged share. `explore_window.gd`: the quests, for sending people to explore, and what is known of the neighbors. `desk_window.gd`: the orders from London, rations, and advice. `advice.gd`: what the advisers say. `menu_window.gd`, `saves.gd`: saving and loading. `modal.gd`: what windows that cover the game share. `trade_window.gd`: while visitors are here to trade. `report_window.gd`: when explorers are back. `ship_window.gd`: when a ship is in. `portrait.gd`: the trader's likeness. `overview_map.gd`: the whole map in the corner. `plan.gd`: a building not yet placed. `dev_panel.gd`: testing controls, only in debug builds. `widgets.gd`: the panels' look and shared wording. The player reads "lumber" for what the code calls timber.
  - `objects_view.gd`: everything standing on the ground. `ground_view.gd`: terrain. `overlay_view.gd`: selection outlines. `weather_view.gd`: rain and dark skies.
  - `iso.gd`: the only place that converts between grid and screen. `placeholder_art.gd`, `field_art.gd`, `pen.gd`: code-drawn art.
- `scenes/`: `.tscn` files.
- `tests/`: headless tests extending `test_case.gd`; each exits 0 on pass, 1 on failure. `test_main_scene.gd` plays the real game through mouse and keyboard events.
- `tools/`: `screenshot.gd`; later, balance runners and asset scripts (e.g. exporting from Blender).

- `prototypes/`: things built to answer a question, apart from the game. Can be thrown away.
- `docs/`: the design.

Planned: `assets/` (art, audio, fonts).

## Design pillars

- **Uncertainty:** the ship arrives within a window, not on a date.
- **Hard trade-offs:** every choice costs something.
- **Delayed consequences:** reports and relationships come back months later.
- **The report to England** is the signature mechanic: the player decides what to tell, hide and request, and the Governor's Evaluation answers it.
- **Native peoples are actors with their own leaders, needs and memory**, never a single hostility meter.
