extends Node3D
## Runs the game: moves the sim's clock, turns input into commands, and tells
## the views what to show.
##
## Start on a chosen map with:  Godot --path . -- --seed=42
## and the sea on other sides with:  --sea=west  or, for a cape,  --sea=south,east

const Footfall := preload("res://scripts/sim/footfall.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")
const NeedToggles := preload("res://scripts/view/need_toggles.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const NewsWords := preload("res://scripts/view/news_words.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Eye := preload("res://scripts/view/map/eye.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Health := preload("res://scripts/sim/health.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Hud := preload("res://scripts/view/hud.gd")
const MapView := preload("res://scripts/view/map/map_view.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Outline := preload("res://scripts/view/map/outline.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Households := preload("res://scripts/sim/households.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Place := preload("res://scripts/sim/place.gd")
const Saves := preload("res://scripts/view/saves.gd")
const SeaView := preload("res://scripts/view/map/sea_view.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Verdicts := preload("res://scripts/view/verdicts.gd")
const Water := preload("res://scripts/sim/water.gd")
const WeatherView := preload("res://scripts/view/weather_view.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Pace := preload("res://scripts/view/pace.gd")
const Story := preload("res://scripts/sim/story.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Trails := preload("res://scripts/sim/trails.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const War := preload("res://scripts/sim/war.gd")
const WallMenu := preload("res://scripts/view/wall_menu.gd")
const Roads := preload("res://scripts/sim/roads.gd")
const WallTool := preload("res://scripts/view/wall_tool.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
## How far each kind of building reaches, for the ring drawn round it.
const REACHES := {
	Defs.WATCH_HOUSE: B.WATCH_REACH, Defs.COOPERAGE: B.COOPER_REACH, Defs.CHAPEL: B.CHAPEL_REACH, Defs.SAIL_CHURCH: B.SAIL_REACH, Defs.MEETING_HOUSE: B.SAIL_REACH, Defs.HUNTING_CAMP: B.HUNT_REACH, Defs.OUTPOST: B.OUTPOST_SEES,
	Defs.COOK_FIRE: B.EATS_WITHIN, Defs.KITCHEN: B.EATS_WITHIN, Defs.HOUSE: B.EATS_WITHIN, Defs.WELL: B.WELL_REACH,
	Defs.PUBLIC_HOUSE: B.PUBLIC_HOUSE_WITHIN, Defs.NINE_PINS: NinePins.REACH,
	Defs.WATER_HOUSE: B.WATER_HOUSE_REACH, Defs.WATCHTOWER: W.GUARDS_COVER,
}

const GRABS := 13.0  ## Points on the screen from a corner of a palisade that still mean it.
const DRAGS := 5.0  ## Points the mouse has to move before it is dragging one.
const RAID_FROM := 50  ## Cells from the camp, for testing.
const POOR_SPOT := 25  ## Percent a place has to cost a building, to be worth marking.
const TREATS: Array[String] = [Defs.PUBLIC_HOUSE, Defs.NINE_PINS]
const COOKING: Array[String] = [Defs.COOK_FIRE, Defs.KITCHEN]
const FAREWELL := 11.0  ## Seconds. Half of it is on his ship, and then the camera draws back over the town.
const LOOKS_AT_FIRE := 1.8  ## The same for the great fire.
const BLAZE_ZOOM := 3
const LOOKS_AT_SHIP := 2.0  ## Seconds, before the page about her opens.
const BLAZES := 7.0  ## Seconds that the player watches the great fire, before it goes dark.
const FADES := 1.5  ## Seconds, the last of those, and as long again to come back.
const TOWN_ZOOM := 2  ## Step of the camera that shows all of a town. See Eye.SIZES.
const MAX_TICKS_PER_FRAME := 40
const FASTEST_SHOWN := 3  ## However fast the game runs, people don't move their legs faster than this.

const TERRAIN_NAMES := {
	WorldMap.Terrain.DEEP: "Deep water",
	WorldMap.Terrain.SHALLOW: "Shallows",
	WorldMap.Terrain.FORD: "A ford, shallow enough to wade",
	WorldMap.Terrain.SAND: "Beach",
	WorldMap.Terrain.GRASS: "Open ground",
	WorldMap.Terrain.MARSH: "Marsh, slow going and no place to live",
}

## Whether the advisers never stop the game, for tests and tools that play by themselves.
static var is_quiet := false

var sim := Colony.new()
## Which map to play. Set before adding to the tree; -1 picks one.
var map_seed := -1
var place: Place = null  ## Given by the start screen, or else from the command line.
var game_seed := -1  ## The same.
## A new game from the start screen opens on London's orders, with the ship that
## brought the colony at anchor beside them. Closing them sets the clock going.
var opening := false
## A saved game to go on with, from Saves.read(). Set before adding to the tree.
var saved := {}

var _speed := 0
var _last_speed := 1
var _desk_was_shown := false
var _clock := 0.0  ## Ticks owed, including the part-tick in progress.
var _tool := Hud.Tool.LOOK
## Buildings that do as well in one place as in another, and are started as soon as they are placed.
## The rest are only marked out, so that the player can see what the place would cost first.
const SAME_VIEW := 0.25  ## Cells that the camera may have moved between them.
const SAME_SPOT := 6.0  ## Points, within which another click means the building behind.
const STARTED_AT_ONCE: Array[String] = [Defs.CHAPEL, Defs.SAIL_CHURCH, Defs.MEETING_HOUSE, Defs.GRAVEYARD, Defs.WATCH_HOUSE, Defs.OUTPOST, Defs.FISHING_STAGE, Defs.LUMBER_CAMP]

var _kind := ""  ## What the build tool places.
var _is_repeating := false  ## Whether the last building was put up with Shift held, so that the next one of its kind is in hand until it is let go.
var _facing := 0  ## The way round it goes, in quarters. The next one starts the same way.
var _selected := 0  ## The id of the building in the window, or 0.
var _plan: Building = null  ## What is marked out and not started yet, or null. It is in the window.
var _plan_problem := ""  ## Why it can't stand there any more.
var _plan_revision := -1
var _plan_is_poor := false
var _needs_road := false  ## Whether a place is only as good as it looks once a planned road is laid, and
var _needs_road_for := 0  ## what that was worked out for.
var _saved_at := -1  ## The tick when it was last saved, or -1.
var _evaluations_read := 0  ## How many judgments the player has seen.
var _knows_ending := false  ## Whether the player has been told how it ended.
var _ships_met := 0  ## How many ships' arrivals the player has been told of.
var _meetings_seen := 0  ## How many peoples the player has been introduced to.
var _pages_read := 0  ## Of the journal.
var _farewell := 0.0  ## Seconds left of Newport sailing off, after a victory, before the window says so.
var _has_waved := false
var _blaze := 0.0  ## Seconds left of watching the great fire.
var _is_dark := false  ## It has gone dark after that, until the player has read what happened.
var _page_due := 0.0  ## Seconds until the last of them opens, while the camera goes there.
var _warnings_heard := 0  ## How many times the advisers have stopped the game to say something.
var _fire_seen := -1  ## The tick when the last fire that the player has been asked about began.
var _is_watching := false  ## The fight there is now.
var _notices_read := 0  ## Of what there has been to say about fighting.
var _walls := WallTool.new()  ## The palisade that is being planned.
var _wall_crew: Array[int] = []  ## Who would begin on it,
var _wall_crew_for := []  ## and what they were picked for.
var _mouse := Vector2.ZERO  ## Where it last moved to.
var _road_from := Colony.NOWHERE  ## Where the road that is being drawn begins,
var _road_wide := 1  ## and how many cells across it is.
var _grabbed := -1  ## The corner of it that the mouse went down on, or -1,
var _grabbed_at := Vector2.ZERO  ## and where that was.
var _reports_read := 0  ## How many explorers' reports the player has seen.
## Checking a spot searches the whole map, so only do it when something changes.
var _checked_cell := Vector2i(-1, -1)
var _checked_revision := -1
var _shift_let_go := false
var _spot_land: Array[Vector2i] = []  ## All the ground that it would take there.
var _spot_problem := ""
var _way_text := ""  ## Whose way a building would be in, where it is being placed,
var _way_for := Rect2i()  ## and the place that was worked out for.
var _spot_color := Outline.GOOD
var _trails := {}  ## The walks from the workshop, watch house or sick tent that is placed or chosen,
var _trails_for := 0  ## and what they were worked out for.
var _ward_walk := 0.0  ## Days that the sick would take to the sick tent being placed,
var _ward_walk_for := []  ## and what that was worked out for.

@onready var _map: MapView = $Map
@onready var _weather: WeatherView = $Weather
@onready var _hud: Hud = $Hud

var _near: Array[JobRating.Part] = []  ## What the building that is chosen or being placed has near, of the three.
var _view := NeedToggles.NONE  ## What the map shows of the three: a part, or all of them.
var _view_before := NeedToggles.NONE  ## What it did before the player began to place something,
var _view_for := ""  ## and what that is, or "".
var _clicked_at := Vector2.INF  ## Where the last click was, and where it was seen from.
var _clicked_from := Vector3.INF
var _shows_tracks := false  ## Where people walk, while something is being placed.
var _needs_for := 0  ## What the next few were worked out for.
var _lacking: Dictionary[int, Array] = {}  ## The places with none of each part.
var _covered: Dictionary[int, Array] = {}  ## Those that have it, and those that give it. See _work_out_needs().
var _worth: Dictionary[int, Dictionary] = {}  ## The cells that each reaches, by the view.
var _gap_shown := 0  ## The last that the player was taken to, by its id.
var _helped: Array[int] = []  ## Those that it does good to, by their ids,
var _harmed: Array[int] = []  ## and harm,
var _harmed_by: Dictionary[int, Nuisance.Kind] = {}  ## those that harm it, and how,
var _sickening: Array[int] = []  ## What makes people sick, while it is showing that,
var _givers: Array[int] = []  ## and those that give what the map is showing.
var _effects_for := []  ## What all that was worked out for.
var _ways := []  ## To the water, for a water house or a watchtower that is chosen,
var _ways_open := {}  ## the cells of them that nobody guards,
var _ways_from := []  ## and what they were worked out for.


func _ready() -> void:
	if saved.is_empty():
		sim.setup(_chosen_seed(), _chosen_place())
		if Pace.work_speed != sim.work_speed:
			sim.apply_command({"type": "dev_work", "percent": Pace.work_speed})
	else:
		sim.from_dict(saved)
		saved = {}
		_saved_at = sim.tick_count
		_reports_read = sim.reports.size()
		_meetings_seen = sim.meetings.size()
		_warnings_heard = sim.warnings.size()
		_ships_met = sim.ship.landings.size()
		_fire_seen = sim.fire.get("began", -1)
		_notices_read = sim.war.notices.size()
		_evaluations_read = sim.evaluations.size()
		_knows_ending = sim.ending in [Standing.Ending.SERVED, Standing.Ending.PRAISED, Standing.Ending.CHARTERED, Standing.Ending.WON]
		_pages_read = sim.journal.size()
		_hud.skip_news(sim)
	_map.setup(sim)
	_map.eye.look_at_place(sim.map.landing + sim.map.inland() * 3)
	if opening:
		if Story.is_told(sim):
			_map.eye.look_at_place(Fort.middle_of(sim))
		else:
			_open_on_orders.call_deferred()

	_hud.speed_chosen.connect(set_speed)
	_hud.zoomed.connect(func(by: int) -> void: _map.eye.change_zoom(by, get_viewport().get_visible_rect().size / 2.0))
	_hud.raid_shown.connect(_show_the_raid)
	_hud.news_followed.connect(_show_news_of)
	_hud.needs.chosen.connect(func(view: int) -> void: _view = view)
	_hud.needs.gap_wanted.connect(_go_to_gap)
	_hud.placing.walking_shown.connect(func(on: bool) -> void: _shows_tracks = on)
	_hud.build_toggled.connect(toggle_build)
	_hud.roads_toggled.connect(toggle_roads)
	_hud.build.closed.connect(toggle_build)
	_hud.build.set_pictures(_map.picture_of)
	Unlocked.building_picture = _map.picture_of
	Unlocked.trip_picture = _map.picture_of_trip
	_hud.building_chosen.connect(func(kind: String) -> void:
		_hud.build.hide()
		_choose_place_for(kind)
	)
	_hud.study_chosen.connect(func(kind: String) -> void: command({"type": "study", "kind": kind}))
	_hud.building_opened.connect(_go_to)
	_hud.stores_toggled.connect(toggle_stores)
	_hud.stores.closed.connect(toggle_stores)
	_hud.desk_toggled.connect(toggle_desk)
	_hud.desk.closed.connect(toggle_desk)
	_hud.menu_opened.connect(open_menu)
	_hud.menu.resumed.connect(close_menu)
	_hud.menu.save_chosen.connect(_save_game)
	_hud.menu.load_chosen.connect(_load_game)
	_hud.menu.restart_chosen.connect(_start_over)
	_hud.menu.quit_chosen.connect(func() -> void: get_tree().quit())
	_hud.menu.title_chosen.connect(_to_title)
	_hud.window.closed.connect(close_window)
	_hud.window.plan_agreed.connect(_start_plan)
	_hud.window.plan_moved.connect(func() -> void:
		var kind := _plan.kind
		close_window()
		_choose_place_for(kind)
	)
	_hud.window.wall_changed.connect(_change_wall)
	_hud.window.trees_chosen.connect(func(farm: Building, how: int) -> void:
		if farm == _plan:  # It isn't in the colony yet.
			Farms.set_trees(sim, farm, how)
			_hud.window.refresh()
		else:
			command({"type": "clear_trees", "id": farm.id, "how": how})
	)
	_hud.palisade.closed.connect(put_tool_away)
	_hud.road.closed.connect(put_tool_away)
	_hud.palisade.agreed.connect(_agree_on_wall)
	_hud.palisade.drawing_turned.connect(func() -> void:
		_hud.wall_menu.hide()
		if _walls.doing == WallTool.Doing.DRAWING:
			_walls.stop()
		else:
			_walls.draw_on()
	)
	_hud.palisade.begun_again.connect(func() -> void:
		_hud.wall_menu.hide()
		var wall := sim.building_by_id(_walls.edits)
		_walls.clear()
		if wall != null:
			_walls.change(sim, wall)
		else:
			_walls.draw_anew(sim)
	)
	_hud.wall_menu.chosen.connect(_change_corner)
	_hud.window.workers_opened.connect(put_tool_away)
	_hud.window.workers_finished.connect(_on_workers_finished)
	_hud.window.ordered.connect(command)
	_hud.window.person_shown.connect(func(id: int) -> void: _hud.person.open(sim, id))
	_hud.war.ordered.connect(func(order: Battle.Order) -> void:
		if command({"type": "alarm", "order": order}):
			_hud.war.hide()
			_map.eye.locked = false
			_watch_the_fight()
			_stop_for_player()
	)
	_hud.war.offered.connect(func(terms: int) -> void:
		if command({"type": "leave_talks"} if terms < 0 else {"type": "offer_peace", "terms": terms}):
			_hud.war.hide()
			_map.eye.locked = false
			_stop_for_player()
	)
	_hud.war.answered.connect(func(answer: int) -> void:
		if command({"type": "answer", "answer": answer}):
			_hud.war.hide()
			_map.eye.locked = false
			_stop_for_player()
	)
	_hud.war.read.connect(func() -> void:
		_hud.war.hide()
		_map.eye.locked = false
		_stop_for_player()
	)
	_hud.war.build_wanted.connect(func(kind: String) -> void:
		_hud.war.hide()
		_map.eye.locked = false
		if not _stop_for_player():
			_close_windows()
			_hud.build.open(kind)
	)
	_hud.lumber_loaded.connect(func(count: int) -> void: command({"type": "load_lumber", "count": count}))
	_hud.boards_loaded.connect(func(count: int) -> void: command({"type": "load_boards", "count": count}))
	_hud.fire.fought.connect(func(rescued: Array, pulled: Array) -> void:
		if command({"type": "fight_fire", "saved": rescued, "pulled": pulled}):
			_hud.fire.hide()
			_map.eye.locked = false
			_stop_for_player()
	)
	_hud.people_toggled.connect(toggle_people)
	_hud.people.closed.connect(toggle_people)
	_hud.people.person_chosen.connect(_find_person)
	_hud.person.find_wanted.connect(func(id: int) -> void: _find_person(id, _hud.person))
	_hud.person.closed.connect(_hud.person.hide)
	_hud.overview.show_map(sim)
	_hud.building_turned.connect(turn_building)
	_hud.overview.place_chosen.connect(func(cell: Vector2) -> void: _map.eye.look_at_place(cell))
	_hud.overview.turned.connect(_map.eye.turn)
	_hud.trade.agreed.connect(func(seeds: int, barrels: int, for_axes: int, gift: bool) -> void:
		_stop_trading({"type": "trade", "seeds": seeds, "barrels": barrels, "axes": for_axes, "gift": gift})
	)
	_hud.trade.declined.connect(func() -> void: _stop_trading({"type": "end_visit"}))
	_hud.trade.gift_chosen.connect(func(gift: int) -> void: command({"type": "choose_gift", "gift": gift}))
	_hud.ship.read.connect(func() -> void:
		_hud.ship.hide()
		_map.eye.locked = false
		_stop_for_player()
	)
	_hud.ship.chosen.connect(func(place: int) -> void:
		if command({"type": "choose_card", "place": place}):
			if not sim.hand.is_empty():  # A cargo of tar paid for another.
				_reopen_ship()
				return
			_hud.ship.hide()
			_map.eye.locked = false
			_stop_for_player()
	)
	_hud.ship.paid.connect(func(pay: int) -> void:
		if command({"type": "choose_pay", "pay": pay}):
			_reopen_ship()
	)
	_hud.welcome.closed.connect(func() -> void:
		_hud.welcome.hide()
		_map.eye.locked = false
		_map.eye.leave()
		_stop_for_player()
	)
	_hud.report.read.connect(func() -> void:
		_hud.report.hide()
		_map.eye.locked = false
		_stop_for_player()
	)
	_hud.report.build_wanted.connect(func(kind: String) -> void:
		_hud.report.hide()
		_map.eye.locked = false
		if not _stop_for_player():
			_close_windows()
			_hud.build.open(kind)
	)
	_hud.window.spoilage_asked.connect(func() -> void:
		_map.eye.locked = true
		_hud.spoilage.open(sim)
	)
	_hud.window.dismantle_asked.connect(func(building: Building, words: String) -> void:
		_map.eye.locked = true
		_hud.dismantling.open(building.id, building.title(), words)
	)
	_hud.dismantling.answered.connect(func(id: int, yes: bool) -> void:
		_map.eye.locked = false
		if yes:
			command({"type": "dismantle", "id": id})
			close_window()
	)
	_hud.window.patch_asked.connect(func(pen: Building) -> void:
		open_building(pen.id)
		set_tool(Hud.Tool.HOGS)
	)
	_hud.window.seeds_asked.connect(func(field: Building) -> void:
		_map.eye.locked = true
		_hud.seeds.open(sim, field)
	)
	_hud.seeds.closed.connect(func() -> void:
		_hud.seeds.hide()
		_map.eye.locked = false
	)
	_hud.seeds.chosen.connect(func(field: Building, kind: int) -> void:
		_hud.seeds.closed.emit()
		if field == _plan:  # It isn't in the colony yet.
			Crops.plan(field, kind)
			_hud.window.refresh()
		else:
			command({"type": "choose_crop", "id": field.id, "crop": kind})
	)
	_hud.spoilage.closed.connect(func() -> void:
		_hud.spoilage.hide()
		_map.eye.locked = false
	)
	_hud.warning.read.connect(func() -> void:
		_hud.warning.hide()
		_map.eye.locked = false
		_stop_for_player()
	)
	_hud.desk.ordered.connect(command)
	_hud.warning.ordered.connect(func(order: Dictionary) -> void:
		command(order)
		if order["type"] == "sailors_build":  # It has still to be marked out.
			_hud.warning.build_wanted.emit(order["kind"])
		else:
			_hud.warning.read.emit()
	)
	_hud.warning.build_wanted.connect(func(kind: String) -> void:
		_hud.warning.hide()
		_map.eye.locked = false
		if not _stop_for_player():
			_close_windows()
			_hud.build.open(kind)
	)
	_hud.warning.explore_wanted.connect(func() -> void:
		_hud.warning.hide()
		_map.eye.locked = false
		if not _stop_for_player() and not _hud.explore.visible:
			toggle_explore()
	)
	_hud.explore_toggled.connect(toggle_explore)
	_hud.explore.closed.connect(toggle_explore)
	_hud.explore.ordered.connect(func(order: Dictionary) -> void:
		command(order)
	)
	_hud.explore.party_shown.connect(_find_person.bind(_hud.explore))
	_hud.ending.restarted.connect(_start_over)
	_hud.ending.closed.connect(func() -> void:
		_hud.ending.hide()
		_map.eye.locked = false
	)
	_hud.chapter.restarted.connect(_start_over)
	_hud.chapter.left.connect(_leave)
	_hud.chapter.season_chosen.connect(func(season: Chapter.Season) -> void: _load_game(Saves.of_season(season)))
	_hud.desk.building_chosen.connect(_go_to)
	_hud.rank_asked.connect(func() -> void:
		if _hud.is_telling():
			return
		put_tool_away()
		_close_windows()
		_clock = 0.0
		_map.eye.locked = true
		_hud.rank.show_next(sim)
	)
	_hud.rank.read.connect(func() -> void:
		_hud.rank.hide()
		_map.eye.locked = false
		_stop_for_player()
	)
	_hud.journal.read.connect(func() -> void:
		_hud.journal.hide()
		_map.eye.locked = false
		if opening:
			_set_off()
			_map.eye.look_at_place(Fort.middle_of(sim))
		if _is_dark:
			_come_back()
		elif Fire.is_great(sim):  # That was somebody calling for buckets.
			_blaze = BLAZES
			_map.eye.locked = true
			_map.eye.glide_to(sim.building_by_id(sim.fire["first"]).middle(), BLAZE_ZOOM)
		_stop_for_player()
	)
	_hud.evaluation.read.connect(func() -> void:
		_hud.evaluation.hide()
		_map.eye.locked = false
		_stop_for_player()
	)
	if _hud.dev != null:
		_hud.dev.ordered.connect(command)
		_hud.dev.days_skipped.connect(skip_days)
		_hud.dev.raid_wanted.connect(_send_raid)
		_hud.dev.finish_chosen.connect(func(all: bool) -> void:
			command({"type": "dev_finish", "id": 0 if all else _selected})
		)


## Whether Shift is down now. Letting it go is missed if another window has the keyboard, but the mouse always knows.
func _is_shift_held() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) and not _shift_let_go


func _process(delta: float) -> void:
	if _is_repeating and not _is_shift_held():
		put_tool_away()
	if opening and _desk_was_shown and not _hud.desk.visible:
		_set_off()
	_desk_was_shown = _desk_was_shown or _hud.desk.visible
	if _page_due > 0.0:
		_page_due -= delta
		if _page_due <= 0.0:
			_hud.journal.open(sim, sim.journal[_pages_read - 1])
	_wave_him_off(delta)
	_watch_the_fire(delta)
	_hud.is_farewell = _is_scene()
	if sim.war.battle == null:
		_is_watching = false
	elif War.stops_the_clock(sim) and not _is_watching and not _is_stopped() and sim.war.battle.order != Battle.Order.WAITING:
		_watch_the_fight()  # Nobody is asked about one, unless it is in their town.
	if not _is_stopped() and not _stop_for_player():
		_clock += delta * _pace() * Pace.ticks_per_second()
	var ticks := int(_clock)
	_clock -= ticks
	ticks = mini(ticks, MAX_TICKS_PER_FRAME)  # Slow down rather than freeze.
	for i in ticks:
		if i == ticks - 1:
			_map.remember_positions(sim)
		sim.tick()
		_autosave()
		if _stop_for_player():
			break
	var shown_speed := 0 if _is_stopped() else mini(_pace(), FASTEST_SHOWN)
	var animation_delta := delta * mini(_pace(), FASTEST_SHOWN)
	var is_choosing := _tool == Hud.Tool.BUILD and _kind == Defs.LUMBER_CAMP
	_map.show_grid = _tool != Hud.Tool.LOOK
	_map.show_state(sim, _clock, delta, shown_speed, _camp_in_view(), is_choosing)
	_map.show_fishing = _tool == Hud.Tool.BUILD and _kind == Defs.FISHING_STAGE
	_map.show_earth = _tool == Hud.Tool.BUILD and _kind in [Defs.FIELD, Defs.FARM, Defs.HOMESTEAD]
	_map.show_greens = _tool == Hud.Tool.BUILD and _kind == Defs.WELL and not sim.picks_work  # There the ground is colored.
	_map.show_spring = _tool == Hud.Tool.BUILD and _kind == Defs.WATER_HOUSE
	_weather.show_state(sim.weather, Winter.is_snowing(sim), delta, animation_delta)
	if sim.building_by_id(_selected) == null:
		_selected = 0  # It was abandoned.
	_hud.palisade.visible = _tool == Hud.Tool.WALL
	_hud.road.visible = _tool == Hud.Tool.ROAD
	_hud.wall_menu.visible = _hud.wall_menu.visible and _tool == Hud.Tool.WALL
	_hud.window.visible = _tool == Hud.Tool.LOOK and not _hud.build.visible and (_selected != 0 or _plan != null)
	_check_plan()
	_hud.show_state(sim)
	_hud.show_planning(_is_planning())
	_hud.overview.show_zoom(_map.eye.can_zoom(1), _map.eye.can_zoom(-1))
	_hud.overview.refresh(_map.eye, delta)
	var shown := sim.building_by_id(_selected)
	_hud.show_dev(sim, shown != null and not shown.done and not shown.is_ruin())
	_show_mouse(get_viewport().get_mouse_position())


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
		_shift_let_go = not event.shift_pressed
	elif event is InputEventKey and event.keycode == KEY_SHIFT:
		_shift_let_go = not event.pressed
	# Wherever the button is let go, over a window too, or the road would go on following the mouse.
	if _road_from != Colony.NOWHERE and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_draw_road()


func _unhandled_input(event: InputEvent) -> void:
	if _hud.menu.visible:
		if event.is_action_pressed("ui_cancel") and not _hud.menu.go_back():
			close_menu()
		return
	if _hud.spoilage.visible and event.is_action_pressed("ui_cancel"):
		_hud.spoilage.closed.emit()
		return
	if _hud.dismantling.visible and event.is_action_pressed("ui_cancel"):
		_hud.dismantling.answer(false)
		return
	if _hud.seeds.visible and event.is_action_pressed("ui_cancel"):
		_hud.seeds.closed.emit()
		return
	if _hud.is_telling():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			# Use where the click happened. The mouse may have moved on since.
			if event.pressed:
				_press(event.position)
			else:
				_release()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _road_from != Colony.NOWHERE:
				_road_from = Colony.NOWHERE  # Only the stretch being drawn is dropped.
			elif _tool != Hud.Tool.WALL:
				put_tool_away()
			elif _walls.doing == WallTool.Doing.DRAWING and not _walls.corners.is_empty():
				_walls.back(sim)
			else:
				_back_out()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_QUOTELEFT, KEY_ASCIITILDE:  # The last two are one key.
				set_speed(_last_speed if _speed == 0 else 0)
			KEY_1:
				set_speed(1)
			KEY_2:
				set_speed(5)
			KEY_3:
				set_speed(10)
			KEY_P:
				toggle_people()
			KEY_B:
				toggle_build()
			KEY_G:
				toggle_stores()
			KEY_O:
				toggle_desk()
			KEY_X:
				toggle_explore()
			KEY_R:
				if Roads.are_known(sim) and _plan == null and _tool in [Hud.Tool.LOOK, Hud.Tool.ROAD]:  # There is nothing to turn.
					toggle_roads()
				else:
					turn_building()
			KEY_BACKSLASH:
				_hud.toggle_dev()
			KEY_ESCAPE:
				_back_out()


func set_speed(speed: int) -> void:
	if speed > 0 and sim.ending == Standing.Ending.LOST and _knows_ending:  # There is no going on, so the ways back are shown again.
		_close_windows()
		_map.eye.locked = true
		_hud.chapter.open(sim)
		return
	if _speed > 0:
		_last_speed = _speed
	_speed = speed
	_hud.show_speed(speed)


## For testing. Runs the sim on without showing what happens in between.
func skip_days(count: int) -> void:
	if _hud.window.is_choosing_workers():
		_hud.show_problem("Finish choosing workers first.")
	else:
		for i in count * B.TICKS_PER_DAY:
			sim.tick()
			if _stop_for_player():
				break
		_map.remember_positions(sim)


## How fast the clock goes. It can't be changed while Newport sails off.
func _pace() -> int:
	return 1 if _farewell > 0.0 or _blaze > 0.0 else _speed


## After a victory: his ship fires a salute and sails, the cannon on the wall answer, and the camera draws back over the town.
func _wave_him_off(delta: float) -> void:
	if _farewell > 0.0:
		var before := _farewell
		_farewell -= delta
		if before > FAREWELL / 2.0 and _farewell <= FAREWELL / 2.0:
			_map.eye.glide_to(Fort.middle_of(sim), TOWN_ZOOM - 1)


## Whether something is being shown that nothing may draw the eye from.
func _is_scene() -> bool:
	return _farewell > 0.0 or _blaze > 0.0 or _is_dark or Fire.is_great(sim) and (_page_due > 0.0 or _hud.journal.visible)


## Somebody has seen the great fire: everything stops but the flames, and the camera goes there before the page opens.
func _see_the_fire() -> void:
	put_tool_away()
	_close_windows()
	_clock = 0.0
	_map.eye.locked = true
	_pages_read = sim.journal.size()
	_map.eye.glide_to(sim.building_by_id(sim.fire["first"]).middle(), BLAZE_ZOOM, get_viewport().get_visible_rect().size.x * (_hud.journal.FROM - 1.0) / 2.0)
	_page_due = LOOKS_AT_FIRE


## The player has read that, and watches it cross the town for some seconds. Then it goes dark, the rest of it burns, and a page tells what it took.
func _watch_the_fire(delta: float) -> void:
	if _blaze <= 0.0:
		return
	_blaze -= delta
	_hud.set_veil(1.0 - _blaze / FADES)
	if _blaze > 0.0:
		return
	_is_dark = true
	_clock = 0.0
	while Fire.is_burning(sim):
		sim.tick()
	_map.remember_positions(sim)
	_map.eye.glide_to(Fort.middle_of(sim), TOWN_ZOOM)
	for entry in sim.journal:
		if int(entry["page"]) == Story.Page.FIRE:
			_hud.journal.open(sim, entry, true)
	_pages_read = sim.journal.size()


func _come_back() -> void:
	_is_dark = false
	create_tween().tween_method(_hud.set_veil, 1.0, 0.0, FADES)


## Whether the clock waits for the player to decide something.
func _is_stopped() -> bool:
	return (
		_hud.window.is_choosing_workers() or _page_due > 0.0 or _is_dark
		or _hud.is_telling() or _hud.menu.visible or _is_planning()
		or sim.ending in [Standing.Ending.RECALLED, Standing.Ending.LOST]
	)


## Whether the player is placing a building or planning a wall. Nothing happens meanwhile, and nobody interrupts.
func _is_planning() -> bool:
	return _tool != Hud.Tool.LOOK or _plan != null


func _has_ended() -> bool:
	return sim.is_lost() or sim.ending != Standing.Ending.PLAYING


func _is_trading() -> bool:
	return sim.neighbors.visit == Neighbors.Visit.HERE and not sim.neighbors.only_looks() or Trading.party_in_town(sim) != null


## Shows whatever the player must see to before the game goes on: a people met for the
## first time, visitors, explorers who are back, a letter from London, how it all ended, or
## a ship. Returns false if there is nothing.
func _stop_for_player() -> bool:
	if sim.ending == Standing.Ending.WON and not _knows_ending and not _has_waved:
		_has_waved = true
		_farewell = FAREWELL
		_close_windows()
		put_tool_away()
		_map.eye.locked = true
		_map.eye.glide_to(SeaView.berth(sim), TOWN_ZOOM)
	if _farewell > 0.0 or _blaze > 0.0 or _is_dark:
		return false
	while _warnings_heard < sim.warnings.size() and int(sim.warnings[_warnings_heard]["kind"]) in Warnings.ADVICE_ONLY:
		_warnings_heard += 1
	while _evaluations_read < sim.evaluations.size() and sim.ship.is_often and not sim.evaluations[_evaluations_read]["last"] and Standing.standing_at(sim.evaluations[_evaluations_read]["after"]) != Standing.Standing.RECALLED:
		_evaluations_read += 1
	while _pages_read < sim.journal.size() and int(sim.journal[_pages_read]["page"]) not in Story.STOPS:
		_pages_read += 1
	while _notices_read < sim.war.notices.size() and sim.war.is_only_advice(_notices_read):
		_notices_read += 1
	if sim.meetings.size() > _meetings_seen:
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		var screen := get_viewport().get_visible_rect().size
		var where := Vector2(sim.map.town) if sim.meetings[_meetings_seen]["went"] > 0 else Rect2(Trading.meeting_place(sim).rect()).get_center()
		for party in sim.parties:
			if party.is_beyond() and party.is_first and Trading.whose_town(sim, party).who == sim.meetings[_meetings_seen]["who"]:
				where = Vector2(party.route.back())
		_map.eye.visit(where, TOWN_ZOOM, screen.x * (_hud.welcome.FROM - 1.0) / 2.0)
		_hud.welcome.open(sim, sim.meetings[_meetings_seen])
		_meetings_seen += 1
	elif sim.war.battle != null and sim.war.battle.order == Battle.Order.WAITING:
		_stop_for_war(Vector2(sim.war.battle.place).lerp(Vector2(sim.war.battle.from), 0.35))
		_hud.war.open_alarm(sim)
	elif War.talks(sim) != null:
		_stop_for_war(Vector2(sim.map.town))
		_hud.war.open_talks(sim)
	elif not sim.war.demand.is_empty():
		_stop_for_war(Vector2.INF)
		_hud.war.open_demand(sim)
	elif sim.war.notices.size() > _notices_read and sim.war.leaving == null:  # Let them run off first.
		_stop_for_war(Vector2.INF)
		_hud.war.open_notice(sim, sim.war.notices[_notices_read])
		_notices_read += 1
	elif not sim.fire.is_empty() and sim.fire["began"] > _fire_seen and not (sim.fire["by_raiders"] and sim.war.battle != null):
		_fire_seen = sim.fire["began"]
		if Fire.is_great(sim) and not is_quiet:
			_see_the_fire()
			return true
		if not Fire.can_choose(sim) or Fire.only_scorches(sim) or Fire.is_great(sim):
			return false
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		var screen := get_viewport().get_visible_rect().size
		_map.eye.look_at_place(sim.building_by_id(sim.fire["first"]).middle(), screen.x * (_hud.fire.FROM - 1.0) / 2.0)
		_hud.fire.open(sim)
	elif _is_trading():
		_start_trading()
	elif sim.reports.size() > _reports_read:
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		_hud.report.open(sim, sim.reports[_reports_read])
		_reports_read += 1
	elif sim.evaluations.size() > _evaluations_read:  # One of the small ships has its letter in the same window.
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		_hud.evaluation.open(sim.evaluations[_evaluations_read])
		_evaluations_read += 1
	elif not _knows_ending and _has_ended():
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		_knows_ending = true
		if sim.ending in [Standing.Ending.WON, Standing.Ending.LOST] or Chapter.is_on(sim):
			_map.eye.look_at_place(Fort.middle_of(sim))
			_hud.chapter.open(sim)
		else:
			_hud.ending.open(sim)
	elif sim.journal.size() > _pages_read and not is_quiet:
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		var entry := sim.journal[_pages_read]
		var screen := get_viewport().get_visible_rect().size
		var aside := screen.x * (_hud.journal.FROM - 1.0) / 2.0
		if entry["page"] == Story.Page.SAILED:  # The player sees the ship before reading of her.
			_map.eye.glide_to(SeaView.berth(sim), TOWN_ZOOM, aside)
			_page_due = LOOKS_AT_SHIP
		else:
			_map.eye.look_at_place(Fort.middle_of(sim), aside)
			_hud.journal.open(sim, entry)
		_pages_read += 1
	elif sim.ship.landings.size() > _ships_met:
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		_map.eye.look_at_place(sim.map.landing)
		_hud.ship.open(sim, sim.ship.landings[_ships_met])
		_ships_met += 1
	elif (not sim.hand.is_empty() or sim.owed > 0) and not is_quiet:  # The ship that brought everyone is leaving, or a game was saved before the player chose.
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		_map.eye.look_at_place(sim.map.landing)
		_reopen_ship()
	elif sim.warnings.size() > _warnings_heard and not is_quiet:
		put_tool_away()
		_clock = 0.0
		_map.eye.locked = true
		_hud.warning.open(sim, sim.warnings[_warnings_heard])
		_warnings_heard += 1
	else:
		return false
	return true


## Stops for Captain Hale, with a place in sight beside him.
func _stop_for_war(where: Vector2) -> void:
	put_tool_away()
	_clock = 0.0
	_map.eye.locked = true
	if where.is_finite():
		var screen := get_viewport().get_visible_rect().size
		_map.eye.visit(where, TOWN_ZOOM, screen.x * (_hud.war.FROM - 1.0) / 2.0)


## Goes to where they are fighting, slowly enough to follow it.
func _watch_the_fight() -> void:
	_is_watching = true
	set_speed(1)
	if sim.war.battle != null:
		_map.eye.visit(Vector2(sim.war.battle.place).lerp(Vector2(sim.war.battle.from), 0.3), TOWN_ZOOM)


## Goes to a small raid, only if the player wants to.
func _show_the_raid() -> void:
	if sim.war.battle != null and not _map.eye.locked:
		_map.eye.glide_to(Vector2(sim.war.battle.place), TOWN_ZOOM)


## Shows the player what some news is about.
func _show_news_of(entry: Dictionary) -> void:
	var item: Dictionary = entry["item"]
	if _map.eye.locked or not NewsWords.can_show(sim, entry):
		return
	if item["kind"] == "raid":
		_show_the_raid()
	elif item["kind"] == "can_build":
		_close_windows()
		_hud.build.open(item["kinds"][0])
	elif item["kind"] == "far_smoke":
		if not _hud.explore.visible:
			toggle_explore()
	elif item.has("id"):
		_go_to(item["id"])
	elif item.has("who"):
		var who := sim.settler_by_id(item["who"])
		open_building(0)
		_close_windows()
		if sim.picks_work:
			_hud.person.open(sim, who.id)
		_map.eye.look_at_place(who.cell())
	else:
		put_tool_away()
		_map.eye.look_at_place(Vector2i(item["x"], item["y"]))


## Everything stops until the player has dealt with the visitors.
func _start_trading() -> void:
	put_tool_away()
	_clock = 0.0
	_map.eye.locked = true
	var party := Trading.party_in_town(sim)
	var where := sim.neighbors.pos if party == null else Vector2(sim.map.town)
	_map.eye.look_at_place(Vector2(party.route.back()) if party != null and party.is_beyond() else where)
	_hud.trade.open(sim)


func _stop_trading(order: Dictionary) -> void:
	if command(order):
		_hud.trade.hide()
		_map.eye.locked = false
		_stop_for_player()


## A palisade is drawn from corner to corner, and everything else is put down somewhere.
func _choose_place_for(kind: String) -> void:
	set_tool(Hud.Tool.WALL if kind == Defs.PALISADE else Hud.Tool.BUILD, kind)


## `kind` is what to build, for the build tool.
func set_tool(tool: Hud.Tool, kind := "") -> void:
	_tool = tool
	_kind = kind
	_is_repeating = false
	_checked_revision = -1
	_grabbed = -1
	_road_from = Colony.NOWHERE
	_hud.wall_menu.hide()
	if tool == Hud.Tool.WALL:
		_walls.open(sim)
	else:
		_walls.put_down(sim)
	_map.cursor.clear_area()
	_map.show_ghost(null)
	if tool in [Hud.Tool.BUILD, Hud.Tool.WALL, Hud.Tool.ROAD]:
		_hud.window.show_overview()
		_hud.explore.hide()
	_hud.show_tool(tool, tool == Hud.Tool.BUILD and Defs.can_turn(kind))


## Goes back to looking.
func put_tool_away() -> void:
	set_tool(Hud.Tool.LOOK)


## What Escape does: leaves whatever the player is in the middle of.
func _back_out() -> void:
	if _hud.build.visible:
		toggle_build()
	elif _hud.explore.visible:
		toggle_explore()
	elif _hud.wall_menu.visible:
		_hud.wall_menu.hide()
	elif _tool == Hud.Tool.WALL and _walls.doing == WallTool.Doing.MOVING:
		_walls.drop_corner()
		_walls.work_out(sim)
	elif _tool == Hud.Tool.WALL and _walls.doing == WallTool.Doing.DRAWING and not _walls.corners.is_empty():
		_walls.stop()
	elif _tool != Hud.Tool.LOOK:
		put_tool_away()
	elif _hud.window.is_choosing_workers():
		_hud.window.close_workers()
	elif _hud.desk.visible:
		toggle_desk()
	elif _hud.stores.visible:
		toggle_stores()
	elif _hud.people.visible:
		toggle_people()
	elif _hud.person.visible:
		_hud.person.hide()
	elif _hud.window.visible:
		close_window()
	else:
		open_menu()


## Closes whichever window is open. Only one ever is, so each calls this before it opens.
func _close_windows() -> void:
	open_building(0)
	_hud.stores.hide()
	_hud.desk.hide()
	if _hud.people.visible:
		toggle_people()


## Opens the window for a building in the colony. Use 0 to close it.
func open_building(id: int) -> void:
	if id != 0:
		_close_windows()
	put_tool_away()
	_hud.explore.hide()
	_hud.build.hide()
	_hud.person.hide()
	_selected = id
	_plan = null
	_hud.window.show_overview()
	if id != 0:
		_hud.window.show_building(sim, sim.building_by_id(id))


func toggle_stores() -> void:
	_toggle(_hud.stores)


func toggle_desk() -> void:
	_toggle(_hud.desk)


func _toggle(window: Control) -> void:
	var was_open := window.visible
	_close_windows()
	window.visible = not was_open


## Opens the window for a building, with the building itself in sight beside it.
func _go_to(id: int) -> void:
	open_building(id)
	_map.eye.look_at_place(sim.building_by_id(id).cell)


func toggle_people() -> void:
	if not _hud.people.visible:
		_close_windows()
	_hud.toggle_people(sim)
	if not _hud.people.visible:
		_hud.people.chosen = -1
		_map.pointed_at = -1


## Opens or closes the list of what can be built.
## Starts drawing roads, or goes back to the game.
func toggle_roads() -> void:
	if _tool == Hud.Tool.ROAD:
		put_tool_away()
		return
	_close_windows()
	set_tool(Hud.Tool.ROAD)


func toggle_build() -> void:
	if _hud.build.visible:
		_hud.build.hide()
		return
	_close_windows()
	_hud.build.open()


## Opens or closes the window for sending people to explore.
func toggle_explore() -> void:
	if _hud.explore.visible:
		_hud.explore.hide()
	else:
		_close_windows()
		_hud.explore.open(sim)


func open_menu() -> void:
	put_tool_away()
	_map.eye.locked = true
	_hud.menu.open(str(sim.rng.seed), _saved_at == sim.tick_count, not sim.is_lost())


func close_menu() -> void:
	_hud.menu.hide()
	_map.eye.locked = false


func _save_game() -> void:
	close_menu()
	if Saves.write(Saves.SAVED, sim):
		_saved_at = sim.tick_count
		_hud.show_note("Saved.")
	else:
		_hud.show_problem("The game couldn't be saved.")


func _load_game(slot: String) -> void:
	var game := Saves.read(slot)
	if game.is_empty():
		close_menu()
		_hud.show_problem("That game couldn't be loaded.")
	else:
		_start_over(game)


## Keeps a copy at the start of each month, and another of each season of a chapter. Only in the real game: tests and tools
## put this scene inside something else.
func _autosave() -> void:
	if get_tree().current_scene != self or sim.is_lost() or War.stops_the_clock(sim):
		return
	if sim.tick_count % B.TICKS_PER_DAY == 0 and Calendar.date(sim.day())["day"] == 1:
		Saves.write(Saves.AUTO, sim)
		if Chapter.is_turning(sim):
			Saves.write(Saves.of_season(Chapter.season(sim)), sim)


## Puts a new game in place of this one, or a saved one. Everything on screen is
## made afresh, so nothing is left over from the old colony.
func _leave() -> void:
	var tree := get_tree()
	var start: Node = (load("res://scenes/start.tscn") as PackedScene).instantiate()
	tree.root.add_child.call_deferred(start)
	tree.set_deferred("current_scene", start)
	queue_free()


func _start_over(game := {}) -> void:
	var tree := get_tree()
	var was_current := tree.current_scene == self
	var next := (load(scene_file_path) as PackedScene).instantiate()
	next.saved = game
	next.place = place  # The same sort of game again, with other people and weather.
	var parent := get_parent()
	parent.remove_child.call_deferred(self)
	parent.add_child.call_deferred(next)
	if was_current:
		tree.set_deferred("current_scene", next)
	queue_free()


## The orders on the left, and beside them the landing place, with the ship at anchor.
func _open_on_orders() -> void:
	toggle_desk()
	await get_tree().process_frame
	var screen := get_viewport().get_visible_rect().size
	_map.eye.look_at_place(_berth_and_camp(), (_hud.desk.get_rect().end.x + screen.x) * 0.5 - screen.x * 0.5)


func _berth_and_camp() -> Vector2:
	return (Vector2(sim.map.landing) + SeaView.berth(sim)) / 2.0


## Once the orders are read the clock starts.
func _set_off() -> void:
	opening = false
	set_speed(1)
	var note := "The men are ashore. The colony is yours to govern."
	if sim.ship.at == Ship.At.HERE:
		var sails := (sim.tick_count + sim.ship.ticks_left) / B.TICKS_PER_DAY
		note = "The men are ashore. The ship sails for England on %s." % Calendar.text(sails).trim_suffix(" 1607")
	if not Story.is_opening(sim):  # The objectives say it there.
		_hud.show_note(note)


## Back to the start screen.
func _to_title() -> void:
	var tree := get_tree()
	var title: Node = load("res://scenes/start.tscn").instantiate()
	tree.root.add_child.call_deferred(title)
	tree.set_deferred("current_scene", title)
	get_parent().remove_child.call_deferred(self)
	queue_free()


## Shows the player where someone is, beside the window that asked and not behind it.
func _find_person(id: int, asked: Control = null) -> void:
	if sim.settler_by_id(id) == null:
		return
	_map.pointed_at = id
	var screen := get_viewport().get_visible_rect().size
	var window := (_hud.people if asked == null else asked).get_rect()
	var aside := (window.end.x + screen.x) * 0.5
	if window.position.x > screen.x - window.end.x:
		aside = window.position.x * 0.5
	_map.eye.look_at_place(sim.settler_by_id(id).pos, aside - screen.x * 0.5)


func close_window() -> void:
	open_building(0)


## Marks out a building here, with the best people for it, and opens its window. It says what
## the place would cost, and there the player can choose other people, start it or drop it.
## With Shift held it is started at once, and another can be placed.
func _place(kind: String, cell: Vector2i) -> void:
	var problem := Construction.placement_problem(sim, kind, cell, false, _facing)
	if problem != "":
		_hud.show_problem(problem)
		return
	var plan := Construction.plan_building(sim, kind, cell, _facing)
	var workers := Crews.suggest_workers(sim, plan)
	if kind in STARTED_AT_ONCE or _is_shift_held():
		_start(plan, workers)
		return
	open_building(0)
	_plan = plan
	_plan_revision = -1
	_hud.window.show_plan(sim, plan, workers)
	_check_plan()


## Starts a building, and closes the window: its people see to the rest. With Shift held, the player goes on to place
## another. It shows red while the colony can't pay for it.
func _start(plan: Building, workers: Array[int]) -> void:
	var trees: Array[Vector2i] = []
	if not command({
		"type": "place_building", "kind": plan.kind, "cell": plan.cell, "trees": trees,
		"facing": plan.facing, "workers": workers, "crop": plan.crop.kind if plan.crop.planned else -1, "clearing": plan.clearing,
	}):
		return
	close_window()
	_map.drive_pegs(plan.rect())
	if not _is_shift_held() or Construction.waits_for(sim, plan.kind) != Defs.Unlock.NONE:
		return
	set_tool(Hud.Tool.BUILD, plan.kind)
	_is_repeating = true


func _start_plan() -> void:
	if _plan != null:
		_start(_plan, _hud.window.crew)


## Whether what is marked out can still be started: people die, lumber is used, and others
## build. Leaves out whoever has been sent elsewhere since.
func _check_plan() -> void:
	if _plan == null:
		return
	if sim.revision != _plan_revision:
		_plan_revision = sim.revision
		_plan_problem = Construction.placement_problem(sim, _plan.kind, _plan.cell, false, _plan.facing)
		_plan_is_poor = _has_drawback(_plan)
		_hud.window.is_poor_spot = _plan_is_poor
		_hud.window.needs_road = _is_for_a_road(_plan)
	_hud.window.crew.assign(_hud.window.crew.filter(func(id: int) -> bool: return sim.settler_by_id(id) != null))
	var none: Array[Vector2i] = []
	_hud.window.problem = _plan_problem if _plan_problem != "" else Construction.start_problem(sim, _plan, _hud.window.crew, none)


func _on_workers_finished(workers: Array[int], chosen: bool) -> void:
	if chosen and _plan != null:
		_hud.window.crew = workers.duplicate()
	elif chosen:
		command({"type": "send_workers", "id": _selected, "workers": workers})


## The camp whose trees should stand out, or 0.
func _camp_in_view() -> int:
	var building := sim.building_by_id(_selected)
	return building.id if building != null and building.kind == Defs.LUMBER_CAMP else 0


func command(order: Dictionary) -> bool:
	var problem := sim.apply_command(order)
	if problem != "":
		_hud.show_problem(problem)
	return problem == ""


func _press(at: Vector2) -> void:
	var cell := _map.cell_at(at)
	if _tool == Hud.Tool.LOOK and _map.sign_clicked(at) != 0:  # It is over something out of sight.
		_go_to(_map.sign_clicked(at))
		_hud.window.turn_to_need()
		return
	match _tool:
		Hud.Tool.WALL:
			_press_wall(cell, at)
		Hud.Tool.BUILD:
			if sim.building_at(cell) != null:
				open_building(sim.building_at(cell).id)
			else:
				_place(_kind, _footprint(cell).position)
		Hud.Tool.ROAD:
			if WorldMap.WHOLE.has_point(cell):
				_road_from = cell
		Hud.Tool.HOGS:
			var farm := sim.building_at(cell)
			if command({"type": "send_hogs", "id": _selected, "farm": farm.id if farm != null else 0}):
				put_tool_away()
		_:
			if _plan != null and _plan.rect().has_point(cell) and not _hud.window.is_choosing_workers():
				_check_plan()
				_start_plan()  # A click on what is marked out does what "Build here" does, so that a double click places it.
				return
			var building := _next_at(at)
			var who := _map.settler_at(sim, at) if sim.picks_work and (building == null or building.is_open() or building.kind == Defs.LANDING) else null
			if who != null and not _hud.window.is_choosing_workers():
				open_building(0)
				_close_windows()
				_hud.person.open(sim, who.id)
			elif _map.are_visitors_at(at):
				open_building(Trading.meeting_place(sim).id)
			elif building != null:
				open_building(building.id)
			elif _plan == null and _map.is_ship_at(at) and Story.is_told(sim) and not _hud.window.is_choosing_workers():
				_close_windows()
				_hud.desk.show_orders()
			elif _plan == null and (sim.map.roads.has(cell) or sim.map.road_plan.has(cell)) and not _hud.window.is_choosing_workers():
				toggle_roads()
			elif not _hud.window.is_choosing_workers():
				open_building(0)


## The building that a click means. Clicking the same spot again goes on to what is behind it, and after the last to the first.
func _next_at(at: Vector2) -> Building:
	var there := _map.buildings_at(sim, at)
	var is_again := at.distance_to(_clicked_at) < SAME_SPOT and _map.eye.global_position.distance_to(_clicked_from) < SAME_VIEW
	_clicked_at = at
	_clicked_from = _map.eye.global_position
	if there.is_empty():
		return null
	var was := there.find(sim.building_by_id(_selected)) if is_again else -1
	return there[(was + 1) % there.size()]


func _release() -> void:
	if _grabbed >= 0:
		_let_go_of_corner()


# --- Drawing a road ----------------------------------------------------------


## The cells between where the button went down and the mouse, or the one under it.
func _road_cells() -> Array[Vector2i]:
	var cell := _map.cell_at(_mouse)
	return Roads.line(_road_from if _road_from != Colony.NOWHERE else cell, cell, _road_wide)


func _is_removing_road() -> bool:
	return _hud.road.removes.button_pressed or _is_shift_held()


func _draw_road() -> void:
	command({"type": "take_up_road" if _is_removing_road() else "plan_road", "cells": _road_cells()})
	_road_from = Colony.NOWHERE


## Green where there will be a road, and red where something is in the way, which is left out, or where one would be taken up.
func _show_road() -> void:
	var is_drawing := _road_from != Colony.NOWHERE
	var good: Array[Vector2i] = []
	var bad: Array[Vector2i] = []
	var why := ""
	if is_drawing or get_viewport().gui_get_hovered_control() == null:  # The mouse may be on its way to a button.
		var cells := _road_cells()
		if _is_removing_road():
			bad = cells.filter(func(cell: Vector2i) -> bool: return sim.map.roads.has(cell) or sim.map.road_plan.has(cell))
		else:
			good = Roads.can_have(sim, cells)
			bad = cells.filter(func(cell: Vector2i) -> bool: return Roads.problem(sim, cell) != "")
			why = "There is a road here already." if bad.is_empty() else Roads.problem(sim, bad[0])
	_map.outline_cells(_map.cursor, good, Outline.GOOD)
	_map.outline_cells(_map.selection, bad, Outline.BAD)
	_hud.road.refresh(sim, good, is_drawing, _is_removing_road(), why)


# --- Planning a palisade -----------------------------------------------------


func _change_wall(wall: Building) -> void:
	if wall == null:
		return
	_close_windows()
	set_tool(Hud.Tool.WALL, Defs.PALISADE)
	_walls.change(sim, wall)


## Corners are put down one after another while it is drawn. After that, pressing one takes hold of
## it: moving the mouse then drags it, and letting go at once opens its menu.
func _press_wall(cell: Vector2i, at: Vector2) -> void:
	_hud.wall_menu.hide()
	match _walls.doing:
		WallTool.Doing.DRAWING:
			_walls.press(sim, cell)
		WallTool.Doing.MOVING:
			_walls.hover(sim, cell)
			_walls.set_corner()
		_:
			var spot := _wall_spot(at)
			if spot["kind"] == WallTool.Spot.CORNER:
				_grabbed = spot["index"]
				_grabbed_at = at
			elif spot["kind"] != WallTool.Spot.NONE:
				_hud.wall_menu.open(_walls, spot)


func _let_go_of_corner() -> void:
	if _walls.doing == WallTool.Doing.MOVING:
		_walls.set_corner()
	elif _grabbed < _walls.corners.size():
		_hud.wall_menu.open(_walls, {"kind": WallTool.Spot.CORNER, "cell": _walls.corners[_grabbed], "index": _grabbed})
	_grabbed = -1


## The part of what is planned that is under this place on the screen.
func _wall_spot(at: Vector2) -> Dictionary:
	return _walls.spot_at(_map.cells_at(at), maxf(1.0, _map.cells_in_points(GRABS)))


## What the menu beside a part of it says to do.
func _change_corner(what: WallMenu.What) -> void:
	var spot: Dictionary = _hud.wall_menu.spot
	_hud.wall_menu.hide()
	match what:
		WallMenu.What.MOVE:
			_walls.take_corner(spot["index"])
		WallMenu.What.REMOVE_CORNER:
			_walls.remove_corner(sim, spot["index"])
			if _walls.corners.is_empty():
				_walls.draw_anew(sim)
		WallMenu.What.ADD_CORNER:
			var index := _walls.add_corner(sim, spot["cell"])
			if index >= 0:
				_hud.wall_menu.open(_walls, {"kind": WallTool.Spot.CORNER, "cell": spot["cell"], "index": index})
		WallMenu.What.GATE:
			var problem := _walls.turn_gate(sim, spot["cell"])
			if problem != "":
				_hud.show_problem(problem)


## The best people for what is planned. Those who are at work on the wall already stay with it.
func _crew_for_wall() -> Array[int]:
	if _walls.made == null:
		return []
	var now := [sim.revision, _walls.edits]
	if now != _wall_crew_for:
		_wall_crew_for = now
		_wall_crew.clear()
		if _walls.edits != 0:
			_wall_crew = sim.workers_at(_walls.edits)
		if _wall_crew.is_empty():
			_wall_crew = Crews.suggest_workers(sim, _walls.made)
	return _wall_crew


func _agree_on_wall() -> void:
	var order := {
		"type": "raise_palisade" if _walls.edits == 0 else "modify_palisade", "id": _walls.edits, "corners": _walls.corners.duplicate(),
		"gates": _walls.made.gates.duplicate(), "bulwarks": _walls.made.bulwarks.duplicate(), "workers": _crew_for_wall().duplicate(),
	}
	if command(order):
		var id := _walls.edits if _walls.edits != 0 else Palisade.standing(sim)[-1].id
		_walls.clear()
		open_building(id)


## The palisade that is planned, or the one in the window, with what a bulwark protects of it.
func _show_walls(cell: Vector2i, mouse: Vector2) -> void:
	_map.wall_sides.clear()
	var selected := sim.building_by_id(_selected)
	if _tool == Hud.Tool.WALL:
		if _grabbed >= 0 and _walls.doing != WallTool.Doing.MOVING and mouse.distance_to(_grabbed_at) > DRAGS:
			_walls.take_corner(_grabbed)
		if not _hud.wall_menu.visible and get_viewport().gui_get_hovered_control() == null:
			_walls.hover(sim, cell)
		else:
			_walls.work_out(sim)
		if _hud.wall_menu.visible:
			_hud.wall_menu.follow(_map.screen_at(Vector2(_hud.wall_menu.spot["cell"])), _hud.palisade.get_global_rect())
		_hud.palisade.refresh(sim, _walls, _crew_for_wall().size())
	if _tool == Hud.Tool.WALL:
		var is_drawing := _walls.doing == WallTool.Doing.DRAWING
		var held := Colony.NOWHERE
		if _walls.doing == WallTool.Doing.MOVING:
			held = _walls.corners[_walls.moving]
		elif _hud.wall_menu.visible:
			held = _hud.wall_menu.spot["cell"]
		elif not is_drawing and _walls.made != null:
			held = _wall_spot(mouse)["cell"]
		_map.palisade.show_plan(sim, _walls.made, _walls.wrong, held, _walls.in_trees)
		if _walls.made != null and not is_drawing and _tool == Hud.Tool.WALL:
			_map.wall_sides.assign(Palisade.stretches(_walls.made, _walls.covered))
		if not _walls.wrong.is_empty():
			_map.outline_cells(_map.cursor, _walls.wrong.keys(), Outline.BAD)
		elif is_drawing:
			_map.outline(_map.cursor, Rect2i(_walls.snap(sim, cell), Vector2i.ONE), Outline.AREA)
		elif _tool == Hud.Tool.WALL:
			_map.cursor.clear_area()
		if _tool == Hud.Tool.WALL:
			_show_open(_walls.does.get("walk", []))
		return
	var wall := selected if selected != null and selected.kind == Defs.PALISADE else null
	if selected != null and selected.kind == Defs.BULWARK:
		wall = Palisade.wall_at(sim, selected.cell)
	_map.palisade.show_plan(sim, null)
	if wall != null and wall.done and not wall.dismantling:
		_map.wall_sides.assign(Palisade.stretches(wall, Palisade.cover_now(sim, wall)))


## Puts a red line round the buildings that raiders could still walk to, once the wall is up.
func _show_open(those: Array) -> void:
	var cells: Array[Vector2i] = []
	for each: Building in those:
		cells.append_array(WorldMap.cells_in(each.rect()))
	if cells.is_empty():
		_map.selection.clear_area()
	else:
		_map.outline_cells(_map.selection, cells, Outline.BAD)


func _describe_wall(cell: Vector2i) -> String:
	if not _walls.wrong.is_empty():
		return _walls.wrong.values()[0] if not _walls.wrong.has(cell) else _walls.wrong[cell]
	return ""


## For testing. They come from about there, if there is a way.
func _send_raid(size: int, side: Vector2i) -> void:
	var order := {"type": "dev_raid", "size": size}
	if side != Vector2i.ZERO:
		order["from"] = (sim.map.landing + side * RAID_FROM).clamp(WorldMap.WHOLE.position, WorldMap.WHOLE.end - Vector2i.ONE)
	command(order)


func _show_mouse(mouse: Vector2) -> void:
	var cell := _map.cell_at(mouse)
	_show_walls(_map.cell_at(_mouse), _mouse)
	if _tool == Hud.Tool.WALL:
		pass
	elif _tool == Hud.Tool.BUILD:
		var rect := _footprint(cell)
		if rect.position != _checked_cell or sim.revision != _checked_revision:
			_checked_cell = rect.position
			_checked_revision = sim.revision
			_spot_problem = Construction.placement_problem(sim, _kind, rect.position, false, _facing)
			var plan := Construction.plan_building(sim, _kind, rect.position, _facing)
			_spot_color = _color_for(plan)
			var is_poor_colony := false
			if _spot_problem == "" and _is_repeating:  # The Build window lets nobody begin with too little, but they may run out.
				var none: Array[Vector2i] = []
				_spot_problem = Construction.start_problem(sim, plan, Crews.suggest_workers(sim, plan), none)
				is_poor_colony = _spot_problem != ""
			_spot_land = WorldMap.cells_in(plan.rect())  # The field of a farm has colors of its own.
			_map.show_ghost(plan if _spot_problem == "" or is_poor_colony else null, _has_drawback(plan), is_poor_colony)
			_map.show_field(plan if plan.is_farm() else null, sim, _spot_color if _spot_problem == "" else Outline.BAD)
		_map.outline_cells(_map.cursor, _spot_land, _spot_color if _spot_problem == "" else Outline.BAD)
	elif _tool == Hud.Tool.ROAD:
		_show_road()
	elif _tool == Hud.Tool.HOGS and sim.building_by_id(_selected) != null:
		var farm := sim.building_at(cell)
		if farm != null and farm.is_farm():
			_map.outline_cells(_map.cursor, farm.ground(), Outline.GOOD if Hogs.farm_problem(sim, sim.building_by_id(_selected), farm) == "" else Outline.BAD)
		else:
			_map.cursor.clear_area()
	elif _is_herd_out():
		_map.outline_cells(_map.cursor, Hogs.farm_of(sim, sim.building_by_id(_selected)).ground(), Outline.SELECTED)
	else:
		_map.cursor.clear_area()
	if _tool != Hud.Tool.BUILD:
		_map.show_field(_plan if _plan != null and _plan.is_farm() else null, sim, Outline.POOR if _plan_is_poor else Outline.GOOD)
	_show_tracks(cell)
	_hud.show_under_mouse(_describe(cell, mouse))
	_map.signs.avoid = _hud.corner() if _hud.overview.is_visible_in_tree() else Rect2()

	_show_reach(cell)
	_show_needs(cell)
	_show_effects(cell)
	if _effects_for.is_empty():  # Nothing is chosen: from what gives the thing that the map is showing, to those that have it.
		_map.show_arcs_between(_covered[_view][0] if sim.picks_work and _view in _covered else [], _view, hash(["view", _view]))
	_show_placing(cell, mouse)
	_show_ways(cell)
	var selected := sim.building_by_id(_selected)
	var is_over_map := _tool == Hud.Tool.LOOK and get_viewport().gui_get_hovered_control() == null
	var pointed := _map.building_at(sim, mouse) if is_over_map else null
	_map.buildings.point_out([_selected, pointed.id if pointed != null else 0], _givers, _sickening)
	_map.hovered = _map.signs.hand_at(mouse) if is_over_map else 0
	if _map.hovered == 0 and pointed != null:
		_map.hovered = pointed.id
	_map.choose(sim, selected if _tool == Hud.Tool.LOOK and _plan == null else null)
	if _tool == Hud.Tool.BUILD:
		_map.selection.clear_area()
	elif _tool in [Hud.Tool.WALL, Hud.Tool.ROAD]:
		pass
	elif _plan != null:
		_map.show_marked_out(_plan, _plan_is_poor, get_process_delta_time())
		_map.outline(_map.selection, _plan.rect(), Outline.POOR if _plan_is_poor else Outline.GOOD)
	elif selected != null and selected.kind == Defs.PALISADE:
		_map.outline_cells(_map.selection, Palisade.cells(selected), Outline.SELECTED)
	elif selected != null:
		_map.outline_cells(_map.selection, selected.ground(), Outline.SELECTED)
	else:
		_map.selection.clear_area()


## Where people walk, while a building is being placed, and whose way it would be in. Only if the player asks.
func _show_tracks(cell: Vector2i) -> void:
	_map.on_rounds.clear()
	if _tool == Hud.Tool.ROAD:  # So that the player sees where one is wanted.
		_map.tracks.show_tracks(sim, Rect2i())
		return
	var chosen := sim.building_by_id(_selected)
	if _tool == Hud.Tool.LOOK and _plan == null and chosen != null:  # Who works there.
		_map.on_rounds.assign(sim.workers_at(chosen.id))
	var is_choosing := _tool == Hud.Tool.BUILD
	var walked_from := _walked_from(cell)
	if walked_from != null:
		_map.tracks.show_trails(_trails_of(walked_from), Trails.limits(walked_from.kind), _trails_for)
		_way_text = ""
		_way_for = Rect2i()
		_hud.window.way_text = ""
		return
	if not _shows_tracks or not sim.picks_work or not is_choosing and _plan == null:
		_map.tracks.hide_tracks()
		_way_text = ""
		_way_for = Rect2i()
		_hud.window.way_text = ""
		return
	var rect := _footprint(cell) if is_choosing else _plan.rect()
	if not Footfall.blocks(_kind if is_choosing else _plan.kind) or is_choosing and _spot_problem != "":
		rect = Rect2i()
	if rect != _way_for:  # It takes a moment to work out.
		_way_for = rect
		var found := Footfall.detour(sim, rect) if rect.has_area() else {"trips": 0, "farther": 0}
		_way_text = ""
		if Footfall.is_in_the_way(found):
			var trips := "%d trips a day" % found["trips"]
			_way_text = "In the way of %s, which would be %s" % [trips, "much longer" if found["farther"] < 0 else "%s longer" % Widgets.feet(found["farther"])]
	_hud.window.way_text = _way_text
	_map.tracks.show_tracks(sim, rect if _way_text != "" else Rect2i())


## The workshop, watch house or sick tent that is being placed or is chosen, whose walks show.
func _walked_from(cell: Vector2i) -> Building:
	var place := _plan
	if _tool == Hud.Tool.BUILD:
		place = _plan_at(cell) if _spot_problem == "" and Trails.has_any(sim, _kind) else null
	elif _tool != Hud.Tool.LOOK:
		place = null
	elif place == null:
		place = sim.building_by_id(_selected)
	return place if place != null and Trails.has_any(sim, place.kind) and not place.dismantling and not place.is_ruin() else null


## Answers something about a place, with the roads that are only planned if it isn't finished itself.
func _as_it_will_be(place: Building, ask: Callable) -> Variant:
	return ask.call() if place.done else sim.map.as_if_laid(ask)


## Whether a place has something near, gives something to others or has short walks only because of a road that isn't laid yet.
func _is_for_a_road(plan: Building) -> bool:
	if not sim.picks_work or sim.map.road_plan.is_empty():
		return false
	var now := hash([plan.kind, plan.rect(), sim.revision, sim.day(), sim.map.road_changes])
	if now != _needs_road_for:  # It takes a moment to work out.
		_needs_road_for = now
		var does := func() -> Array: return [JobRating.parts_for(sim, plan, true).size(), _helped_by(plan).size()]
		_needs_road = does.call() != sim.map.as_if_laid(does)
		if not _needs_road and Trails.has_any(sim, plan.kind):
			var has_long := func(walks: Dictionary) -> bool:
				var sum := Trails.sum_up(walks["trips"], plan.kind)
				return sum["far"] > 0 or sum["average"] > Trails.limits(plan.kind).x
			_needs_road = has_long.call(Trails.of(sim, plan)) and not has_long.call(Trails.planned(sim, plan))
	return _needs_road


## Kept until something is built or a day has gone by, as it takes a moment to work out.
func _trails_of(place: Building) -> Dictionary:
	var now := hash([place.kind, place.rect(), place.done, sim.buildings.size(), sim.day(), sim.map.road_changes])
	if now != _trails_for:
		_trails_for = now
		_trails = Trails.of(sim, place) if place.done else Trails.planned(sim, place)
	return _trails


## Whether a hog pen is chosen whose hogs are at work somewhere.
func _is_herd_out() -> bool:
	var pen := sim.building_by_id(_selected)
	return _tool == Hud.Tool.LOOK and pen != null and pen.kind == Defs.HOG_PEN and Hogs.farm_of(sim, pen) != null


func _middle_of(rect: Rect2i) -> Vector2:
	return Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0


## A ring for how far a building reaches, while one is being placed or is chosen, and
## for a watch house, which stores it would guard, and for a well, who gets water from it or
## would. Others of its kind have fainter ones. Whatever is being placed, there are rings round the cook fires and
## kitchens too, to show where people would get hot meals.
func _show_reach(cell: Vector2i) -> void:
	var kind := ""
	var rect := Rect2i()
	var selected := sim.building_by_id(_selected)
	if _tool == Hud.Tool.BUILD:
		kind = _kind
		rect = _footprint(cell)
	elif _plan != null:
		kind = _plan.kind
		rect = _plan.rect()
	elif selected != null:
		kind = selected.kind
		rect = selected.rect()
	var radius: float = B.HOGS_ROAM if _tool == Hud.Tool.HOGS else _reach_of(kind)
	_map.guarded.clear()
	_map.watered.clear()
	_map.show_wells([], 0.0)
	if sim.picks_work:  # See _show_effects().
		_map.reach.hide_ring()
		_map.show_other_reaches([], 0.0)
		_map.show_food([], 0.0)
		if kind == Defs.WELL and not (_plan == null and _tool == Hud.Tool.LOOK and selected.dismantling):  # Those it saves from foul water have no sign for that.
			var well := _plan_at(cell) if _tool == Hud.Tool.BUILD else _plan if _plan != null else selected
			_map.watered.assign(_as_it_will_be(well, func() -> Array[Building]: return Water.served_by(sim, well)).map(func(each: Building) -> int: return each.id))
		if _tool == Hud.Tool.HOGS:
			_map.show_reach(_middle_of(rect), radius)
		return
	var is_placing := _tool == Hud.Tool.BUILD or _plan != null
	var cooking: Array[Vector2] = []
	if is_placing or kind in COOKING:
		cooking = _where_they_cook(Rect2i() if _tool == Hud.Tool.BUILD else rect)
	_map.show_food(cooking, B.EATS_WITHIN)
	if radius <= 0.0:
		_map.reach.hide_ring()
		_map.show_other_reaches([], 0.0)
		return
	var middle := _middle_of(rect)
	_map.show_reach(middle, radius)
	var others: Array[Vector2] = []
	for other in sim.buildings:
		if kind != Defs.HOUSE and kind not in COOKING and other.kind == kind and other.rect() != rect:
			others.append(_middle_of(other.rect()))
	_map.show_other_reaches(others, radius)
	var may_be_a_kitchen: bool = kind == Defs.KITCHEN or kind == Defs.COOK_FIRE and sim.picks_work
	if is_placing and (may_be_a_kitchen or kind == Defs.HOUSE):  # A kitchen has to be inside one of these, and a house had better be.
		var wells := Water.wells(sim).map(func(each: Building) -> Vector2: return _middle_of(each.rect()))
		if kind == Defs.KITCHEN:
			wells.append_array(sim.buildings.filter(func(each: Building) -> bool: return each.done and WaterHouse.is_one(each)).map(func(each: Building) -> Vector2: return _middle_of(each.rect())))
		_map.show_wells(Array(wells, TYPE_VECTOR2, "", null), B.KITCHEN_REACH if may_be_a_kitchen else float(B.WELL_REACH))
	if kind in [Defs.WELL, Defs.WATER_HOUSE]:
		var well := _plan if _plan != null else selected
		if _tool == Hud.Tool.BUILD:
			well = _plan_at(cell)
		if not well.dismantling:
			_map.watered.assign(Water.served_by(sim, well).map(func(each: Building) -> int: return each.id))
	if kind == Defs.WATCH_HOUSE:
		for store in sim.buildings:
			if store.is_food_store() and Vector2(store.rect().get_center()).distance_to(Vector2(rect.get_center())) <= radius:
				_map.guarded.append(store.id)


## Where people choose their own work: the three things that make a good place to work, one at a time or all together, for as long as
## the player likes. Placing something shows the one that it gives, or all of them if it is only a place to work.
func _show_needs(cell: Vector2i) -> void:
	_hud.needs.visible = sim.picks_work
	if not sim.picks_work:
		return
	var placing := _kind if _tool == Hud.Tool.BUILD else _plan.kind if _plan != null else ""
	if placing != _view_for:
		if _view_for == "":
			_view_before = _view
		_view_for = placing
		_view = _view_before if placing == "" else _view_for_placing(placing)
	_map.water.hide()
	_map.shore.hide()
	if placing not in ["", Defs.WELL, Defs.PALISADE] and placing not in Defs.BY_THE_WATER:  # A well has red of its own there.
		_map.shore.show_shore(sim.map)
	if placing in [Defs.WELL, Defs.COOK_FIRE, Defs.KITCHEN]:
		_map.water.show_water(sim.map, placing != Defs.WELL)
	_work_out_needs()
	var counts: Dictionary[int, int] = {}
	for part in _lacking:
		counts[part] = _lacking[part].size()
	counts[NeedToggles.SICK] = Health.count_ill(sim)
	_hud.needs.show_state(_view, counts)
	_map.gaps.clear()
	_map.sick_from.clear()
	_sickening.clear()
	_givers.clear()
	_map.is_quiet = _is_scene() or placing != "" or _view != NeedToggles.NONE and not _shows_chosen()  # The signs over what is chosen are in its window too.
	_map.worth.hide()
	_map.reached.hide()
	if _view == NeedToggles.NONE or _shows_chosen():  # One thing at a time: what is chosen comes first.
		return
	if _view == NeedToggles.SICK:
		_map.sick_from.assign(Health.sources(sim))
		for source in _map.sick_from:
			_sickening.append(source["place"])
		return
	if _view == NeedToggles.ALL:
		_map.worth.show_worth(_worth[_view], JobRating.Part.size(), _needs_for)
		return
	_map.show_reached(_worth[_view])
	_map.gap_part = _view as JobRating.Part
	_map.gaps.assign(_lacking[_view])
	_givers.assign(_covered[_view][1])


## Whether a building that stands is chosen, so that the map shows what it does and not where one of the three things is.
func _shows_chosen() -> bool:
	var chosen := sim.building_by_id(_selected) if _tool == Hud.Tool.LOOK and _plan == null else null
	return chosen != null and not chosen.dismantling and not chosen.is_ruin()


## What the map shows by itself while a kind of building is being placed.
func _view_for_placing(kind: String) -> int:
	if kind == Defs.HOMESTEAD:
		return JobRating.Part.FAITH
	if JobRating.part_of(kind) >= 0:
		return JobRating.part_of(kind)
	return NeedToggles.NONE  # What has a place to work at gets bands instead: see _show_bands().


## It takes a moment, so only when something has been built, taken down, opened or closed.
func _work_out_needs() -> void:
	var there := []
	for each in sim.buildings:
		there.append([each.id, each.kind, each.done, each.dismantling, each.closed, each.is_shut(), each.has_cabin()])
	there.append(sim.map.road_changes)
	var now := hash(there)
	if now == _needs_for:
		return
	_needs_for = now
	sim.map.as_if_laid(_work_out_each_need)  # What is being built counts, so roads do too.


func _work_out_each_need() -> void:
	var ids := func(those: Array[Building]) -> Array: return those.map(func(each: Building) -> int: return each.id)
	for part: JobRating.Part in JobRating.Part.values():
		_lacking[part] = ids.call(JobRating.lacking(sim, part))
		var pairs := []
		for each in sim.buildings:  # Those still being built will have it too.
			if each.dismantling or each.closed or each.is_ruin() or part not in JobRating.wants(each):
				continue
			var from := JobRating.closest(sim, each.rect(), part, true)
			if from != null and JobRating.is_near(sim, each.rect(), from):
				pairs.append([from.id, each.id, Reach.gap(from.rect(), each.rect(), sim.map) / JobRating.within(from.kind)])
		_covered[part] = [pairs, ids.call(JobRating.givers(sim, part))]
		_worth[part] = JobRating.covered(sim, part)
	_worth[NeedToggles.ALL] = JobRating.worth(sim)


## Takes the player to the next place that has none of something, or makes people sick, with the map showing where there is some.
func _go_to_gap(part: int) -> void:
	var those: Array = _lacking.get(part, [])
	if part == NeedToggles.SICK:
		_view = part
		those = Health.sources(sim).map(func(each: Dictionary) -> int: return each["place"]).filter(func(id: int) -> bool: return id != 0)
	if those.is_empty():
		return
	_gap_shown = those[(those.find(_gap_shown) + 1) % those.size()]
	_view = part
	_map.eye.look_at_place(sim.building_by_id(_gap_shown).cell)


## The same window again, with what is still to be chosen.
func _reopen_ship() -> void:
	if sim.ship.landings.is_empty() or not sim.ship.is_often:
		_hud.ship.open_farewell(sim)
	else:
		_hud.ship.open(sim, sim.ship.landings.back())


## The window for finding a place.
func _show_placing(cell: Vector2i, mouse: Vector2) -> void:
	if not sim.picks_work or _tool != Hud.Tool.BUILD:
		_hud.placing.hide()
		return
	if get_viewport().gui_get_hovered_control() != null and _hud.placing.visible:
		return  # The mouse is on its way to a button, and not to a place.
	var plan := _plan_at(cell)
	var others := [Widgets.nearby(sim, plan), _way_text].filter(func(each: String) -> bool: return each != "")
	var look := Widgets.WAX if _spot_problem != "" else Widgets.AMBER if _spot_color == Outline.POOR else Widgets.INK
	_hud.placing.walking.visible = not Trails.has_any(sim, plan.kind)  # Their own walks show instead.
	var says := func(text: String) -> String: return Widgets.with_road(text) if _spot_problem == "" and _is_for_a_road(plan) else text
	_as_it_will_be(plan, func() -> void: _hud.placing.show_place(plan.def()["name"], _near, JobRating.rated_for(plan), _serves_text(plan), says.call(_describe(cell, mouse)), look, ". ".join(others)))


## How many places a building would give something that they have none of now.
func _serves_text(plan: Building) -> String:
	var part := JobRating.part_of(plan.kind)
	if part < 0:
		return ""
	var more := _helped.filter(func(id: int) -> bool:
		var place := sim.building_by_id(id)
		return place != null and part not in JobRating.parts(sim, place.rect(), true)
	).size()
	return "Serves no more places than now" if more == 0 else "Serves %s more" % ("1 place" if more == 1 else "%d places" % more)


static func _months(days: int) -> String:
	return "about %d months" % maxi(1, roundi(days / 30.0))


## What the building that is chosen or being placed does, while people choose their own work: the cells that it reaches, the others
## that it helps in green or harms in red, and over itself, a picture for each of the three things, green if it has that near.
func _show_effects(cell: Vector2i) -> void:
	var place := _plan if _plan != null else sim.building_by_id(_selected)
	if _tool == Hud.Tool.BUILD:
		place = _plan_at(cell)
	elif _tool != Hud.Tool.LOOK or not sim.picks_work:
		place = null
	if place == null or not sim.picks_work or place.dismantling or place.is_ruin():
		_clear_effects()
		return
	_as_it_will_be(place, _show_effects_of.bind(place))


func _show_effects_of(place: Building) -> void:
	var is_placing := _tool == Hud.Tool.BUILD or _plan != null
	var rect := place.rect()
	var now := [place.id, place.kind, rect, is_placing, sim.revision, sim.day(), _view, _needs_for]
	if now != _effects_for:
		_effects_for = now
		_work_out_effects(place)
	var nuisance := Nuisance.of(sim, place.kind)
	var within := Nuisance.within(nuisance) if nuisance != Nuisance.Kind.NONE else _reach_of(place.kind)
	var reached: Dictionary[Vector2i, int] = {}
	if within > 0.0:
		for each in Reach.cells(rect, within, sim.map if nuisance == Nuisance.Kind.NONE and _goes_by_road(place.kind) else null):
			reached[each] = 1
	_map.show_reach_of(reached, nuisance != Nuisance.Kind.NONE)
	var stumps: Array[Vector2i] = []
	if place.kind == Defs.TAR_KILN:
		stumps = Exports.stumps_near(sim, place)
	_map.show_picked(stumps)
	_show_bands(place)
	var pulls: Dictionary[int, float] = {}
	for id in _helped:
		var other := sim.building_by_id(id)
		if other != null:
			pulls[id] = Reach.gap(rect, other.rect(), sim.map if _goes_by_road(place.kind) else null) / maxf(1.0, _reach_of(place.kind))
	_map.show_arcs(rect, place.kind, hash([place.id, place.kind]), pulls, _harmed, _harmed_by)
	if not is_placing and _map.bands.visible:
		_map.show_icons(Rect2i(), [], [], false)  # The bands and the window say it.
		return
	if is_placing:
		_map.show_icons(Rect2i(), [], [], false)  # The window says it.
		for id in _helped:  # They would have it.
			_map.gaps.erase(id)
		return
	_map.show_icons(rect, _near, JobRating.rated_for(place), _map.gaps.has(place.id))


## On trial: while a place of work is being placed or is chosen, a rubber band to the closest of each of the three that it
## needs. What there is none of anywhere has a snapped one, so that nothing it lacks is left out.
func _show_bands(place: Building) -> void:
	var to: Dictionary[int, Array] = {}
	for part in JobRating.wants(place):
		var closest := JobRating.closest(sim, place.rect(), part, not place.done)
		if closest == null:
			to[part] = [0, INF]
			continue
		to[part] = [closest.id, Reach.gap(closest.rect(), place.rect(), sim.map) / JobRating.within(closest.kind)]
	_map.show_bands(place.rect(), to)


func _clear_effects() -> void:
	_effects_for = []
	_helped.clear()
	_harmed.clear()
	_harmed_by.clear()
	_map.show_bands(Rect2i(), {})
	_map.lit.hide()
	_map.picked.hide()
	_map.show_icons(Rect2i(), [], [], false)


func _work_out_effects(place: Building) -> void:
	var rect := place.rect()
	var ids := func(those: Array[Building]) -> Array: return those.filter(func(each: Building) -> bool: return each.rect() != rect).map(func(each: Building) -> int: return each.id)
	_helped.assign(ids.call(_helped_by(place)))
	_harmed.clear()
	_harmed_by.clear()
	# What isn't there yet counts what else is still being built.
	_near = JobRating.parts_for(sim, place, not place.done)
	# A store counts as having rats however few there are yet, as they will come.
	_harmed.assign(ids.call(Nuisance.harmed_by(sim, place.kind, rect)))
	for source in Nuisance.sources(sim, place.kind, rect, true):
		if source.rect() != rect:
			_harmed_by[source.id] = Nuisance.FROM[source.kind]


## Those that a building does good to by being where it is, or will once they are built.
func _helped_by(place: Building) -> Array[Building]:
	if place.kind == Defs.WELL:
		return sim.buildings.filter(func(each: Building) -> bool:
			return each.def()["job"] == Defs.Job.COOK and not each.dismantling and not each.is_ruin() and Water.reaches(sim, place.rect(), each)
		)
	if place.kind in TREATS:
		return Needs.treats(sim, place.kind, place.rect())
	return JobRating.served(sim, place.kind, place.rect())


## Whether it reaches farther along a road. See reach.gd.
func _goes_by_road(kind: String) -> bool:
	return kind == Defs.WELL or kind in TREATS or JobRating.part_of(kind) >= 0


## How far a building reaches. Where people choose their own work, what gives them a bed, food or a church counts
## for the places of work within one distance, whichever it is, and that is what is lit.
func _reach_of(kind: String) -> float:
	if sim.picks_work and kind in Staff.KINDS:
		return 0.0  # Those who work there go anywhere.
	if sim.picks_work and kind == Defs.WELL:
		return B.WELL_SERVES
	return JobRating.within(kind) if sim.picks_work and JobRating.part_of(kind) >= 0 else REACHES.get(kind, 0.0)


## The middles of the cook fires and kitchens that have cooks or are being built, but for one that stands at `but_for`.
func _where_they_cook(but_for: Rect2i) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for each in sim.buildings:
		if each.kind in COOKING and not each.dismantling and each.rect() != but_for and not Kitchens.is_unmanned(sim, each):
			found.append(_middle_of(each.rect()))
	return found


## The way to the water, while a water house is being placed or is chosen, and the ways that a watchtower could guard.
func _show_ways(cell: Vector2i) -> void:
	var place := _plan if _plan != null else sim.building_by_id(_selected)
	if _tool == Hud.Tool.BUILD:
		place = _plan_at(cell) if _kind in [Defs.WATER_HOUSE, Defs.WATCHTOWER] else null
	if place == null or place.kind not in [Defs.WATER_HOUSE, Defs.WATCHTOWER] or place.dismantling:
		_map.show_ways([], {})
		_ways_from = []
		return
	var now := [place.id, place.cell, sim.revision, sim.day()]  # It takes a moment to work out.
	if now != _ways_from:
		_ways_from = now
		_ways = []
		_ways_open = {}
		for house: Building in [place] if place.kind == Defs.WATER_HOUSE else sim.buildings.filter(func(each: Building) -> bool: return each.done and WaterHouse.is_one(each)):
			_ways.append(WaterHouse.route(sim, house))
		if Ambush.is_possible(sim):
			for way: Array[Vector2i] in _ways:
				for open in Ambush.open_part(sim, way, place if place.kind == Defs.WATCHTOWER and not place.done else null):
					_ways_open[open] = true
	_map.show_ways(_ways, _ways_open)


## The outline for a building that could go where it is.
func _color_for(plan: Building) -> Color:
	return Outline.POOR if _has_drawback(plan) else Outline.GOOD


## Whether the sick would take too long to a sick tent here. It is kept, as finding the way takes a moment.
func _is_ward_far(plan: Building) -> bool:
	var now := [plan.rect(), sim.revision, sim.day()]
	if now != _ward_walk_for:
		_ward_walk_for = now
		_ward_walk = sim.map.as_if_laid(func() -> float: return Needs.walk_to_ward(sim, plan.rect()), true)
	return _ward_walk < 0.0 or _ward_walk > B.WARD_FAR


## Whether a building could go where it is, but wouldn't do as well as it might:
## food would spoil, or corn would do badly or not grow this year. What it would do to others is no fault of the place either: red
## arrows and a line in the window say that. Nor is a bed, food or church being far off, where people choose their own work: the bands show it. Foul water is no fault of the ground for a cook fire, as a well mends it.
func _has_drawback(plan: Building) -> bool:
	return _as_it_will_be(plan, _finds_drawback.bind(plan))


func _finds_drawback(plan: Building) -> bool:
	if plan.kind in [Defs.WORKSHOP, Defs.WATCH_HOUSE] and sim.picks_work and Widgets.is_long_walk(Trails.sum_up(_trails_of(plan)["trips"], plan.kind)):
		return true
	if plan.kind in Defs.WARDS and sim.picks_work and (_is_ward_far(plan) or not Nuisance.harmed_by(sim, plan.kind, plan.rect()).is_empty()):
		return true
	return Widgets.too_close(sim, plan) != "" or plan.is_damp_store() or plan.is_bad_on_marsh(sim.picks_work) or (plan.kind == Defs.WELL and not plan.sweet) or (
		plan.kind == Defs.HOMESTEAD and not Homesteads.is_good_place(sim, plan)
	) or (
		plan.kind == Defs.FIELD and (plan.crop.soil < B.GOOD_SOIL or (not sim.picks_work and not Farming.grows_this_year(sim, plan)))
	) or (plan.kind == Defs.TAR_KILN and Exports.stumps_near(sim, plan).size() * Exports.GIVES < Exports.CARGO) or (not sim.picks_work and plan.kind in [Defs.HUNTING_CAMP, Defs.FISHING_STAGE] and Effectiveness.is_far_from_meals(sim, plan)) or (
		sim.picks_work and plan.kind == Defs.FISHING_STAGE and Widgets.is_poor_fishing(sim, Fishing.fish_left(sim, plan))
	) or (plan.kind in [Defs.COOK_FIRE, Defs.KITCHEN, Defs.LUMBER_CAMP, Defs.SMOKEHOUSE, Defs.HOUSE, Defs.COOPERAGE, Defs.WATER_HOUSE, Defs.WATCHTOWER] and Effectiveness.of_spot(sim, plan).any(
		func(each: Dictionary) -> bool: return each["cost"] >= POOR_SPOT and not (each["why"] == Effectiveness.Why.FOUL_WATER and plan.kind in COOKING)
	))


func _describe(cell: Vector2i, mouse: Vector2) -> String:
	if _tool == Hud.Tool.WALL:
		return _describe_wall(cell)
	if _tool == Hud.Tool.ROAD:
		return ""  # Its window says it.
	if _tool == Hud.Tool.HOGS:
		var pen := sim.building_by_id(_selected)
		var why_not := Hogs.farm_problem(sim, pen, sim.building_at(cell)) if pen != null else ""
		return why_not if why_not != "" or pen == null else "Its soil as good as at first in about %s" % Widgets.days(Hogs.days_for(sim, pen))
	if _tool == Hud.Tool.BUILD:
		if _spot_problem != "":
			# What is under the trees is worth knowing before they are cut.
			var wooded := _kind in [Defs.FIELD, Defs.FARM] and sim.map.is_explored(cell) and sim.map.dark.has(cell)
			return "Dark earth, the best for corn. " + _spot_problem if wooded else _spot_problem
		var too_close := Widgets.too_close(sim, _plan_at(cell))
		if too_close != "":
			return too_close
		if _kind == Defs.STOREHOUSE:
			var damp := _plan_at(cell).damp
			return "Marsh nearby, food will spoil faster" if damp > 0 else "Dry ground, food will keep well"
		if _kind == Defs.OUTPOST:
			return "You would see all inside the ring. Food lies in the open here, and spoils"
		if _kind == Defs.HOUSE:
			var house := _plan_at(cell)
			var ground := "Marsh, and unhealthy" if house.is_boggy_home() else "Dry ground"
			var table := "They'd eat with your cooks" if Households.has_cooks_near(sim, _middle_of(house.rect())) else "They'd eat at home, with %s" % Widgets.home_water(sim, house)
			var near := Housing.workers_near(sim, house)
			return "%s. %s close by. %s" % [ground, "Nobody works" if near == 0 else ("1 person works" if near == 1 else "%d people work" % near), table]
		if _kind == Defs.HOMESTEAD:
			var home := _plan_at(cell)
			return "%s, %s. About %s a year for you" % [
				"Partly dark earth" if home.crop.soil >= Homesteads.GOOD_GROUND and home.crop.soil < B.GOOD_SOIL else Widgets.sentence(Widgets.soil(home.crop.soil)), "with somewhere to pray near" if Homesteads.has_church(sim, home, true) else "but nowhere to pray near", Widgets.barrels(Homesteads.a_year(sim, home, true))
			]
		if _kind in Defs.SHARED_HOMES:
			if not sim.picks_work and _spot_color != Outline.POOR and Rats.bother(sim, _plan_at(cell)):
				return "Dry ground, but close enough to the stores for their rats to run about it"
			var ground := "Marsh: whoever lives here will fall sick more often" if _spot_color == Outline.POOR else "Dry ground, healthy to live on"
			return ground + (". " + Widgets.beds_text(sim, _kind) if sim.picks_work else "")
		if _kind == Defs.WELL and sim.picks_work:
			return "%s. It would last %s" % ["Good water" if _plan_at(cell).sweet else "Fair water, and foul in July and August", _months(Fittings.days_left(sim, _plan_at(cell)))]
		if _kind == Defs.WELL:
			if _plan_at(cell).sweet:
				return "A green hollow: sweet water all the year round"
			return "Ordinary ground: better than the shore, but it may turn in hot weather"
		if _kind in Defs.WARDS:
			var ward := _plan_at(cell)
			var is_far := _is_ward_far(ward)
			var walk := "%s for the sick to walk here" % Widgets.sentence(Widgets.about(_ward_walk))
			if ward.boggy:
				return "Marsh: a sick house here would do half as much good"
			if not Nuisance.harmed_by(sim, ward.kind, ward.rect()).is_empty():
				return "Too close to a home or a well. Just outside the line is far enough"
			if is_far:
				return "The sick can't get here" if _ward_walk < 0.0 else walk + ". That is too long. Come closer to town"
			return walk + ". Far enough from homes and wells"
		if _kind == Defs.NINE_PINS:
			return "Those who sleep inside the line would come to play"
		if _kind == Defs.PUBLIC_HOUSE:
			return "Those who sleep inside the line would come here"
		if _kind in [Defs.COOK_FIRE, Defs.KITCHEN]:
			var plan := _plan_at(cell)
			if plan.is_bad_on_marsh(sim.picks_work):
				return "Marsh: whoever eats here will fall sick more often"
			var source := Water.water_for(sim, plan)
			if source.is_empty():
				return "No water to be had near here"
			var workings := Effectiveness.spot_workings(sim, plan)
			return "Would feed about %d: food %s away, and %s water %s" % [
				Verdicts.near(Kitchens.could_feed(plan, workings)), Widgets.feet(workings["food"]), Widgets.WATERS[source["water"]], Widgets.feet(source["far"])
			]
		if _kind == Defs.WATER_HOUSE:
			var house := _plan_at(cell)
			var from := WaterHouse.source(sim, house)
			if from.is_empty():
				return "Nobody knows of any water near enough that is fit to carry"
			var near := WaterHouse.cooks_near(sim, house).size()
			return "%s would draw from it. %s" % ["No cooks" if near == 0 else "1 cooking place" if near == 1 else "%d cooking places" % near, Widgets.fetched_from(sim, house)]
		if _kind == Defs.WATCHTOWER:
			var all: int = _ways.reduce(func(total: int, way: Array) -> int: return total + way.size(), 0)
			if all == 0:
				return "Nobody could creep up on people inside the ring"
			return "The way to the water would be safe" if _ways_open.is_empty() else "%s of the way to the water would still be open to attack" % Widgets.sentence(Widgets.feet(_ways_open.size())).trim_suffix(".")
		if _kind == Defs.TAR_KILN:
			var stumps := Exports.stumps_near(sim, _plan_at(cell)).size()
			return "%s, for %d barrels of tar" % [Widgets.stumps_text(stumps), stumps * Exports.GIVES]
		if _kind == Defs.LUMBER_CAMP:
			return "%d trees close by" % Effectiveness.trees_near(sim, _plan_at(cell))
		if _kind == Defs.HUNTING_CAMP:
			var camp := _plan_at(cell)
			var sharing := Hunting.camps_sharing(sim, camp)
			var deer := "About %d deer within reach, and %s" % [Hunting.deer_near(sim, camp) / B.DEER, Widgets.fowl_state(camp.wet)]
			return deer if sharing == 0 else "%s. Shared with %s" % [deer, "another camp" if sharing == 1 else "%d other camps" % sharing]
		if _kind in [Defs.WORKSHOP, Defs.WATCH_HOUSE] and sim.picks_work:
			return Widgets.walks_text(Trails.sum_up(_trails_of(_plan_at(cell))["trips"], _kind))
		if _kind == Defs.COOPERAGE:
			var near := Coopering.stores_near(sim, _plan_at(cell).rect())
			if near.is_empty():
				return "No stores are close enough for a cooper to see to"
			return "%s close enough to see to, with %s of food" % ["1 store" if near.size() == 1 else "%d stores" % near.size(), Widgets.barrels(Coopering.barrels_near(sim, _plan_at(cell).rect()))]
		if _kind == Defs.DIGGINGS:
			return "The refiners see something shining here"
		if _kind == Defs.SMOKEHOUSE:
			var workings := Smoking.workings(sim, _plan_at(cell))
			return "The nearest store is %s away, and lumber %s" % [Widgets.feet(workings["catch"]), Widgets.feet(workings["wood"])]
		if _kind == Defs.FISHING_STAGE:
			var dock := _plan_at(cell)
			return "Here: %s" % Widgets.spot_state(sim, Fishing.fish_left(sim, dock))
		if _kind == Defs.FIELD and _spot_color == Outline.GOOD and not sim.picks_work:
			return "Dark earth, the best for corn"
		if _kind in [Defs.FIELD, Defs.FARM]:
			var field := _plan_at(cell)
			if field.is_farm():
				return Widgets.farm_ground(sim, field)
			if sim.picks_work:
				return "%s%s" % [{"ordinary": "Thin soil", "marsh": "Marsh, where everything does badly"}.get(Widgets.soil(field.crop.soil), "Dark earth, the best there is"), ". A hillside, so it would be dug in rows" if field.crop.on_hill else ""]
			if not Farming.can_plant(sim):
				return "Corn won't grow here until next year"
			if not Farming.grows_this_year(sim, field):
				return "It may be too late to plant here this year"
			return "Thin soil, corn will do poorly" if Widgets.soil(field.crop.soil) == "ordinary" else "Marsh, corn will do badly"
	for spot in sim.map.fish.keys().filter(func(spot: Vector2i) -> bool: return Fishing.knows_fish(sim, spot)):
		if WorldMap.distance(spot, cell) < 2.0 and _tool != Hud.Tool.BUILD:
			return "Fishing spot: %s" % Widgets.spot_state(sim, sim.map.fish[spot] / float(B.MOST_FISH))
	var settler := _map.settler_at(sim, mouse)
	if settler != null:
		return _describe_settler(settler)
	if _map.are_visitors_at(mouse) and sim.neighbors.party_size() > B.VISITORS:
		return "%s of the %s, with a hundred armed men" % [sim.neighbors.people()["leader"], sim.neighbors.people()["name"]]
	if _map.are_visitors_at(mouse):
		return "%s and others of the %s, %s" % [
			sim.neighbors.people()["speaker"], sim.neighbors.people()["name"], Widgets.regard(sim.neighbors.regard)
		]
	if _map.is_ship_at(mouse) and Lading.is_loading(sim):
		return "A ship from England, waiting for a cargo: %d of %d loads" % [Lading.aboard(sim), sim.ship.hold]
	if _map.is_ship_at(mouse):
		return "A ship from England"
	if _map.camp.has_tent(cell):
		return _describe_camp()
	if not sim.map.in_bounds(cell):
		return ""
	if not sim.map.is_explored(cell):
		return "Nobody has been there yet"
	var building := _map.building_at(sim, mouse)
	if building != null:
		return Widgets.site_line(sim, building)
	if sim.map.roads.has(cell):
		return "Road: people walk twice as fast"
	if sim.map.road_plan.has(cell):
		return "A road is to go here%s" % (", once there is lumber for it" if sim.map.terrain_at(cell) == WorldMap.Terrain.MARSH and Construction.lumber_to_spare(sim) < Roads.LOGS else "")
	if sim.map.marked.has(cell):
		var owner := sim.building_by_id(sim.map.marked[cell])
		return "Tree, marked for the %s" % owner.title().to_lower()
	if sim.map.trees.has(cell):
		return "Oak, on dark earth" if sim.map.dark.has(cell) else "Tree"
	if sim.map.dark.has(cell):
		return "Dark earth, rich and deep"
	if cell == sim.map.spring:
		return "The spring, cold and clear all the year round"
	if sim.map.rill.has(cell):
		return "A rill, from the spring"
	if sim.map.hollows.has(cell):
		return "Green hollow, with ferns and rushes"
	if sim.map.is_water(cell):
		var kind := sim.map.terrain_at(cell)
		var what: String = "River" if sim.map.river.has(cell) and kind != WorldMap.Terrain.FORD else TERRAIN_NAMES[kind]
		return "%s: %s" % [what, Widgets.water_here(sim, cell)]
	if sim.map.slope_at(cell) >= B.STEEP:
		return "A bluff, too steep to climb"
	if sim.map.slope_at(cell) > 0:
		return "A slope, slow to walk up"
	return TERRAIN_NAMES[sim.map.terrain_at(cell)]


func _describe_camp() -> String:
	var idle := sim.idle_count()
	return "Tents: %s with no roof%s, and %s idle in the colony" % [
		Widgets.people(sim.settlers.size() - Housing.housed(sim)),
		", out in the cold" if Health.cold(sim) > 0 else "", Widgets.people(idle) if idle > 0 else "nobody"
	]


func _describe_settler(settler: Settler) -> String:
	var parts: Array[String] = [settler.name]
	if Widgets.trade(settler) != "":
		parts.append(Widgets.trade(settler))
	parts.append(Widgets.person_doing(sim, settler))
	if Widgets.person_state(settler) != "":
		parts.append(Widgets.person_state(settler))
	else:
		parts.append(Widgets.mood(settler.morale, settler.spirits))
	return ", ".join(parts)


## The cells the building would cover, centred on the mouse.
func _footprint(cell: Vector2i) -> Rect2i:
	var size := Defs.size_of(_kind, _facing)
	return Rect2i(Farms.corner_for(cell, _facing) if _kind == Defs.FARM else cell - size / 2, size)


## What is being placed, as it would be with the mouse here.
func _plan_at(cell: Vector2i) -> Building:
	return Construction.plan_building(sim, _kind, _footprint(cell).position, _facing)


## Turns what is being placed a quarter of the way round.
func turn_building() -> void:
	if _tool == Hud.Tool.BUILD and Defs.can_turn(_kind):
		_facing = (_facing + 1) % 4
		_checked_revision = -1


## Jamestown, unless other land has been asked for: with "--sea" to say where the sea is, or
## with a seed for the map.
func _chosen_place() -> Place:
	if place != null:
		return place
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--sea="):
			return WarWords.allow_if_asked(Place.by_the_sea(argument.trim_prefix("--sea=")))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			return WarWords.allow_if_asked(Place.new())
	return WarWords.allow(Place.jamestown()) if map_seed < 0 else Place.new()


func _chosen_seed() -> int:
	if game_seed >= 0:
		return game_seed
	if map_seed >= 0:
		return map_seed
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			return argument.trim_prefix("--seed=").to_int()
	return randi()
