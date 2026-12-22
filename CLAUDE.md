# Venture Lord

A historically grounded sim of early English colony building on the North American east coast, mostly the Jamestown era (1607–1610). The player is the governor, and has three years to keep the colony alive and stay in favor with the Virginia Company and the Crown. Each supply ship brings people, goods, new objectives and an evaluation.

- **docs/game-mechanics-and-overview.md** is the design: what the game is. Read it before working on gameplay.
- **GAME_PLAN.md** is how we get there: decisions beyond the design, the roadmap, and what the prototype does and taught us. Read its first half before starting anything new.
- Where they disagree, the design wins, except for GAME_PLAN.md's "Decisions beyond the design". Don't edit the design doc unless asked.

## Status

The code is a playable prototype that came before the design. It is being refactored toward the design a step at a time, not restarted. See the roadmap in GAME_PLAN.md for what is next. What follows is what the code does today, not what the game should do.

The country is hidden until someone has seen it, and dimmed where nobody can see it now. The map has hills: slopes slow people down, buildings need level ground, and nobody can climb a bluff. The roadmap is done up to step 4, food and tools, of step 5 all of it, and the first part of step 6, reputation. Milestone 1, step 1 is built (a wild map, the calendar, woodcutting, lumber camps), and so is the first part of step 2 (a roster of named people with skills, sent to building sites and lumber camps). People who fall sick stay at their work and get little done; only the dead leave it. There are no standing jobs: people belong to a building site until its work is done, or to a lumber camp, cook fire or fishing stage until they are moved, and do everything it needs, carrying included. A building is planned in its window first, with the best people picked already (each kind takes a set number), and reaches the sim only when the player presses Build. Its lumber must all be there by then, and is set aside for it. The neighbors have a town some days' walk inland, with smoke that can be seen over the mist. The Jamestown scenario is drawn from the real shape of the place: the island, half marsh, cut off by the Back River but for a neck that people wade, the creeks round it, and the far bank of the James, which nobody can reach. A river runs up into the country, salt as far as the tide reaches and fresh above that, and people cross it at fords. Exploring is one choice at a time each way, on a card with its cost, gain and risk: to the town, along the shore, up the river, or overland to the closest good soil nobody has seen. The people and food are paid for when they leave, they neither eat nor stop on the way, and they always bring back what the card promised, though some may be killed on the way home. Farther trips cost and risk more. They are on the map all the while. The shore and the river need the shallop, of which there is one, ready two days after the landing. The fishing spots near the landing place are known from the start, and a fishing stage can be built at once; they find the rest, and meet the neighbors (at Jamestown, the river that London orders discovered is the James itself, followed up to the Chickahominy), which stops the game to introduce them. After that they come to trade. Getting seed corn unlocks fields. Rain stops building. A corn field keeps its people until the harvest is in. People get hungry, go to a cook fire by themselves or eat cold food from the stores, which wastes it, and can starve; the dead lie where they fell, spreading sickness and grief and spoiling food nearby, until a graveyard's crew buries them; the player sets the rations at the governor's desk; morale is full unless someone has a complaint, each of which the player can put right, and sets how fast they work and how often they fall sick; on top of it, what content people are glad of adds up to good spirits, which make them work faster and keep sickness off; food comes from the ship's stores and from fishing spots that can be fished out. It goes bad and then rots away; bad food makes people ill and turns the barrels beside it, and the player says at the desk whether to keep it. A storehouse has 200 slots, one for each barrel or tool, and its window shows a picture of everything in them; the landing place has no limit. Axes, fish hooks and muskets lie in either, and people fetch one before they work at a lumber camp, a fishing stage or a hunter's camp. The two advisers stop the game, once for each, to warn of what will end in disaster, such as rot, foul water or winter without roofs, and the desk keeps what they said. Hungry, unhappy people steal barrels of food, from the landing place sooner than a storehouse, unless a watch house's patrols guard the stores, catch them and have them whipped. Trouble shows on the map: a thief leaves a broken barrel where he ate, a caught one sits in the watch house's stocks or is tied to its whipping post for half a day, the idle sit about on the ground, those in despair with their heads in their hands, and turkey vultures circle over the dead who have lain a day. Men in despair for days run off to the neighbors with their tools, and London counts it against the governor. Once there is a watch house, the desk can rule that whoever does not work shall not eat. Fishers and hunters eat what they catch where they catch it, and are sent home when the fish or deer are gone. Hunters bring in venison from the deer in the woods, which keep away from buildings, are thinned by hunting and felling, and come back each June. Cook fires burn timber and need water, which cooks fetch from the shore or from a well. The beach is backed by marsh, which can be built on but is unhealthy to live on. Bad water makes people sick after a while; wells in green hollows are always sweet, and others go foul in high summer. The neighbors are the Paspahegh, a real people: keep to what is known of them (see GAME_PLAN.md). They come to the closest storehouse, or the landing place, with seed corn and food, for copper and axes, and are neutral at first. For each gift of copper, they bring a choice of three on their next visit, some of which teach the colony something. Parties can also go to their town to trade there. Seed corn is never eaten or spoiled. Corn can be planted too: fields take seed corn, are hoed all summer and picked before the frost. Finished buildings can be dismantled for half their lumber, storehouses only once they are empty. Bunkhouses, each for 30, can be built from the start, and people complain of sleeping outside. Sickness goes round among those who sleep in one. A chapel eases grief and sickness nearby, more while the chaplain (at Jamestown, Robert Hunt) has no other work, and lets the desk keep the Sabbath: no work on Sundays but cooking, fishing and hunting, and faster work in the week after. Once a field's harvest is in, the player chooses whether to keep seed for another field. Corn does best on dark earth, in patches inland under oaks. Ships come from England about three times a year with food, axes, fish hooks, copper and settlers, check which of the Council's orders have been carried out, and bring more next time for each one. A letter comes with each, judging the governor: London's opinion can fall until they send a warning, and then recall the governor, which ends the game. So does the end of the three-year term, on 1 May 1610, well or badly, though the player can go on. A new game opens on London's orders at the desk, with the ship that brought the colony at anchor beside them; closing them starts the clock, and the camera goes from the ship to the shore. The ship lies at the landing place until 22 June, when Newport's sailed, and the first from England comes when it would have anyway. The first year's orders follow the Company's instructions of 1606: a storehouse, houses in a line, a watch house and the river above discovered (or, with no river, the people of the country met), then fields of corn, friendship and trade, freight of lumber for the ship to take home, and a church. The game opens on a start screen: Survival is random land, where the colony may start with more or fewer settlers, provisions, tools or copper, from a seed that can be shared, and the scenarios are fixed places, so far only Jamestown. The map is drawn in 3D from a fixed angle, and can be turned. All models and pictures are made by code as placeholders.

## Engine

- **Godot 4.8**, **Mobile** renderer (which is for desktops too). Compatibility was about 15 times slower at animating people, so the game can't be exported to the web.
- **Godot 4 APIs only. Never write Godot 3 code.** Use `CharacterBody2D` not `KinematicBody2D`, `TileMapLayer` not the deprecated `TileMap`, `@export`/`@onready` annotations, `await` not `yield`, `signal.connect(callable)`, `super()`, `deg_to_rad`.
- **GDScript**, statically typed (`var x := ...`, typed params and returns). Indent with **tabs**.
- Load scripts with `preload()` constants rather than `class_name`, so headless runs work without an editor import.
- Godot on this Mac: `/Applications/Godot.app/Contents/MacOS/Godot`

## Commands (run from the project root)

- Run the game: `/Applications/Godot.app/Contents/MacOS/Godot --path .` (this opens the start screen, with Survival on random land and the Jamestown scenario, whose land is always the same; add `-- --seed=42` to go straight into a game on other land, and `--sea=west` or, for a cape, `--sea=south,east` to say where the sea is)
- Test by hand: press `\` or the Dev button in the game to change the weather, stores and axes, skip days or finish buildings. These go through `apply_command()` like any order (the `dev_` commands). When adding a system, add its controls here.
- In tests and tools, `dev_reveal` shows the whole country. Without it nothing can be built where nobody has been.
- Run a test: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/<test_name>.gd`
- Run all tests: `for t in tests/test_*.gd; do [ $t = tests/test_case.gd ] || /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://$t || echo "FAILED $t"; done`
- Run a slow test in parts, side by side: add `-- --part=1/4`, `-- --part=2/4` and so on. `test_exploring`, `test_colony` and `test_fields` are the slowest.
- Compare the balance of two versions: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/balance.gd -- --from=0 --to=7 --days=230` plays maps 0 to 6. Go by the days lived over 20 maps or more. Its governor plays badly, so it can't say how hard the game is. Add `--james=0` to play the scenario, and `--chapel=keep` or `--chapel=work` to build a chapel and keep the Sabbath or not.
- Check that scripts parse: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit` and read stderr for errors.
- Take screenshots: `/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tools/screenshot.gd -- --seed=1 --out=/tmp/shots --days=0,6,20 --zoom=0 --side=1` (plays a simple opening; opens a window)
- Check the map as drawn: `/Applications/Godot.app/Contents/MacOS/Godot --path . --script res://tools/check_map.gd -- --do=shots,clicks,speed --out=/tmp/shots` (close-ups of one of everything; whether clicks land where they should; frame times, with `--people=500` for a crowd). Run it after changing anything in `scripts/view/map/`.
- After adding a script, run with `--headless --import` once so Godot writes its `.uid` file. Commit those files.

Always run the tests after changing simulation logic. After changing how something looks, take screenshots and look at them.

## Architecture: simulation separate from presentation

This is the most important rule in the project.

- **The simulation is plain data and logic.** No nodes, sprites, scenes or engine singletons in `scripts/sim/`. It holds colonists, stores, buildings, policies, neighbors, the ship window, events and the report.
- **It advances in fixed steps** via `tick(dt)` (or a whole-day step), so it works the same whether the game runs real-time, paused, or fast-forwarded.
- **It is deterministic.** All randomness goes through one seeded `RandomNumberGenerator` owned by the sim. Same seed + same player inputs = same result.
- **Player actions are commands** (assign labor, set ration level, send expedition, submit report) applied to the sim, never direct edits from UI code.
- **Presentation only reads sim state** and sends commands. Scripts in `scripts/view/` draw the map, colonists and UI from the sim each frame.
- **Sim state uses whole numbers** where it can. Godot's JSON rounds off some decimals, so a saved one can come back different.
- **Save/load is serialization** of the sim state to a `Dictionary` / JSON. Raise `SAVE_VERSION` in `colony.gd` whenever what is saved changes, so that old saves are refused and not misread.

This lets tests and balance runs simulate whole supply cycles headless, e.g. "run 200 seeds of the Jamestown 1607 scenario and report how many colonies starve before the ship arrives."

## Rendering

- 3D, seen from a fixed angle, so that it still looks isometric. An orthographic camera looks down at 30°, and pans, zooms in steps and turns by quarter turns (Q and E).
- **`map_view.gd` is the only way in.** The rest of the game draws the map, moves the camera and asks what is under the mouse through it, giving points on the screen or cells. The windows know nothing about 3D.
- **No side of the map is special.** The sea can be on any side, or several. Outside `map_maker.gd`, never take it to be in the east, or inland to be west: ask `map.seaward`, `map.inland()`, `map.leftward()` or `map.is_sea()`. `map.is_water()` counts rivers and fords too, and people can walk in a ford, so ask `map.is_walkable()` about getting about. `test_places.gd` plays with the sea all round. Run it after touching anything to do with the shore.
- **The logical grid is square.** The sim works in cells (`Vector2i`), with a whole-number height for each corner of a cell (`map.step_at()`, `map.slope_at()`). The middle of cell (x, y) is at (x, height, y) in the world. Get places from `land_view.gd`'s `place()`, which knows the height. Never work it out anywhere else.
- **Slopes can't be steeper** than they are (`LandView.STEP`): the ones that face away would only be a line on the screen.
- Things there are many of (trees, stumps, grass) are drawn with `MultiMeshInstance3D`, in squares of the map. Trees are never see-through: people behind trees or buildings get a line round them instead, and so does the building that is chosen or pointed at (`hidden_look.gd`). Clicks go through trees.
- People share one skeleton and one set of animations. What they wear and carry is put on it.
- The mist (`fog.gdshader`) is laid over the finished picture, so new models need nothing special to be hidden by it. Trees are the exception: they are left out where nobody has been.
- Signs over things are drawn on the screen and not in the world (`signs_view.gd`), so nothing hides them.
- Colors for vertices are linear, so they look darker as numbers than they do on the screen. `StandardMaterial3D.albedo_color` is not.

## Art direction

Inspired by **Age of Empires II**: a detailed, naturalistic look rather than pixel art, now with 3D models lit and shaded to feel like it.

- Naturalistic but rich colors: lush grass, dense forests, sandy shores, muddy marsh.
- Small units with strong, readable silhouettes; class readable at a glance (gentleman, laborer, soldier, specialist).
- Buildings that grow visibly in detail as the colony develops.
- UI framed like period documents: parchment, wood, iron, serif lettering. What London writes looks like a letter.
- **All art is original.** Take inspiration from the style; never copy or trace Age of Empires assets.
- Likely pipeline: model and animate in Blender, and bring it in as glTF. Until then, use generated placeholder shapes.

## Layout

- `scripts/sim/`: pure-data simulation. Unit-tested.
  - `colony.gd`: the whole state, `tick()`, `apply_command()`, looking up people, buildings and goods, and saving.
  - One file for each system, as static functions given the colony (`Farming.can_plant(sim)`). They change its state and keep none of their own. A new system gets its own file; don't grow `colony.gd`. The view may call the ones that only ask something, and never the ones that change anything.
    - *People:* `tasks.gd`: what each settler does from tick to tick, and walking. `crews.gd`: who works where. `morale.gd`, `health.gd`, `housing.gd`. `worship.gd`: the chapel, the chaplain and the Sabbath. `newcomers.gd`: people who join. `burial.gd`, with `body.gd`: the dead, and burying them.
    - *Work:* `construction.gd`: placing, building and dismantling. `woodcutting.gd`, `farming.gd`, `fishing.gd`, `hunting.gd`, `kitchens.gd`. `hauling.gd`: carrying, and piles on the ground. `claims.gd`: who is already fetching what. `tools.gd`: axes and fish hooks, and who has one.
    - *Food and water:* `food.gd`: eating and spoiling. `water.gd`.
    - *Beyond the colony:* `sight.gd`: what has been seen, and who can see what now. `boats.gd`: the shallop, and going by water. `Exploring.offer()` is what a trip costs, brings and risks: what it promises must always be there. `exploring.gd`, `trading.gd`, `supply.gd`: ships landing.
    - `warnings.gd`: when the advisers stop the game to say that something will end badly.
    - `discipline.gd`: theft, desertion, the watch house and the rule for the idle.
    - `dev.gd`: the `dev_` commands.
  - `world_map.gd`: what a map is: terrain, heights, trees, what blocks the way, path-finding. `map_maker.gd` and `hills.gd`: making one. `drawn_land.gd`: drawing one from shapes instead, such as `jamestown_land.gd`. `place.gd`: what sort of place to make, such as where the sea is, and the Jamestown scenario.
  - `weather.gd`: dry spells and rain. `neighbors.gd`: the people who live here, their visits, prices and regard. `peoples.gd`: who they can be. `gifts.gd`: what they give and teach.
  - `settler.gd`, `building.gd`: data for one of each. `building_defs.gd`: what each kind of building is and costs. `crop.gd`: the corn in one field. `expedition.gd`: a party gone exploring. Its people stay in `settlers`, with a `site` of less than 0.
  - `ship.gd`: when ships are due, and what each found and brought. `orders.gd`: what London wants done. `standing.gd`: what London thinks of the governor, the letters, and how a game ends. `balance.gd`: every tunable number. `calendar.gd`, `names.gd`: dates and names.
- `scripts/view/`: scenes' scripts that draw the sim and handle input.
  - `start_screen.gd`: the first thing seen, with Survival, the scenarios, and carrying on a saved game. `main.gd`: runs the clock and turns input into commands. `hud.gd`: the bars, and opening the windows. `build_window.gd`: what can be built, in tabs. `building_window.gd`: the window for one building, planned or placed. `row_grid.gd`: its tables. `inventory_view.gd`: the slots of a store, and what is in them. `roster.gd`: its page for choosing people. `people_window.gd`: everyone and how they are, and the jobs. `stores_window.gd`: goods, and everything built. `float_window.gd`: what the windows that can be dragged share. `explore_window.gd`: a card for each trip there is to be had, and what is known of the neighbors. `desk_window.gd`: the orders from London, what London thinks, rations, and advice. `advice.gd`: what the advisers say. `warning_window.gd`: when one of them stops the game to say it. `adviser_portrait.gd`: their likenesses. `menu_window.gd`, `saves.gd`: saving and loading. `modal.gd`: what windows that cover the game share. `trade_window.gd`: while visitors are here, or a party is in their town, with gifts and trade. `welcome_window.gd`: when a people is first met. `report_window.gd`: when explorers are back. `ship_window.gd`: when a ship is in. `evaluation_window.gd`: the letter with it. `judgment.gd`: what London weighs, line by line. `ending_window.gd`: how the game ended. `portrait.gd`: the trader's likeness. `overview_map.gd`: the whole map in the corner. `plan.gd`: a building not yet placed. `dev_panel.gd`: testing controls, only in debug builds. `widgets.gd`: the panels' look and shared wording. The player reads "lumber" for what the code calls timber.
  - `weather_view.gd`: rain and dark skies. `pen.gd`: draws small pictures.
  - `map/`: the map in 3D. `map_view.gd`: the way in, the light, and the pictures in the build list. `eye.gd`: the camera. `land_view.gd`: the ground, the sea, and what is under the mouse. `forest_view.gd`, `buildings_view.gd` (with goods and corn), `people_view.gd` (with visitors), `birds_view.gd` (vultures over the dead), `journeys_view.gd` (the neighbors' town and its smoke), `sea_view.gd` (ships and fish), `boats_view.gd` (the shallop), `fog_view.gd` (the mist), `signs_view.gd`, `outline.gd`, `hidden_look.gd` (the line round what is hidden), `reach_view.gd` (how far a building reaches): what each shows. `tree_models.gd`, `building_models.gd`, `ship_model.gd`, `shallop_model.gd`: models made by code, with `maker.gd`. `corn_look.gd`, `signs.gd`.
- `scenes/`: `.tscn` files.
- `tests/`: headless tests extending `test_case.gd`; each exits 0 on pass, 1 on failure. `test_main_scene.gd` plays the real game through mouse and keyboard events.
- `tools/`: `screenshot.gd`, `check_map.gd`, `balance.gd`; later, asset scripts (e.g. exporting from Blender).

- `docs/`: the design.

Planned: `assets/` (art, audio, fonts).

## Design pillars

- **Uncertainty:** the ship arrives within a window, not on a date.
- **Hard trade-offs:** every choice costs something.
- **Delayed consequences:** reports and relationships come back months later.
- **London is always watching:** each ship brings the Governor's Evaluation. (A report that the player writes back is on hold: don't build it unless asked.)
- **Native peoples are actors with their own leaders, needs and memory**, never a single hostility meter.
