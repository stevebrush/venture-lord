extends "res://scripts/view/float_window.gd"
## The window for one building, from when it is placed: how it is getting on, who works
## there and what is in it. Drag it by its title.

signal workers_opened
## For a building that is only marked out: go ahead, or put it somewhere else.
signal plan_agreed
signal plan_moved
## The list of people has closed. `chosen` is false if they backed out.
signal workers_finished(workers: Array[int], chosen: bool)
## Something for the sim to do. See Colony.apply_command().
## The player wants it taken down, and has to be asked. `words` say what becomes of it.
signal dismantle_asked(building: Building, words: String)
signal ordered(command: Dictionary)
## The player wants to change a palisade. See wall_tool.gd.
signal wall_changed(wall: Building)
signal patch_asked(pen: Building)  ## The player wants to choose where its hogs go.
signal trees_chosen(farm: Building, how: int)  ## A Farms.Trees, for a farm or a plan of one.
signal seeds_asked(field: Building)  ## The player wants to choose what is sown in a field, or in a plan of one.
signal person_shown(id: int)  ## The player wants to know who someone there is.
signal spoilage_asked  ## The player wants to know why food goes bad.

const Asks := preload("res://scripts/view/asks.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const AskNotes := preload("res://scripts/view/ask_notes.gd")
const UpgradeStrip := preload("res://scripts/view/upgrade_strip.gd")
const Children := preload("res://scripts/sim/children.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Trails := preload("res://scripts/sim/trails.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Households := preload("res://scripts/sim/households.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Mining := preload("res://scripts/sim/mining.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Health := preload("res://scripts/sim/health.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Meals := preload("res://scripts/sim/meals.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const OutputPage := preload("res://scripts/view/output_page.gd")
const PeoplePage := preload("res://scripts/view/people_page.gd")
const Roster := preload("res://scripts/view/roster.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const UpkeepPage := preload("res://scripts/view/upkeep_page.gd")
const Verdicts := preload("res://scripts/view/verdicts.gd")
const Water := preload("res://scripts/sim/water.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const SKILLED := {B.Skill.CARPENTER: "carpenters", B.Skill.WOODSMAN: "woodsmen", B.Skill.CHAPLAIN: "chaplains", B.Skill.BAKER: "bakers", B.Skill.COOPER: "coopers"}
const MANY_TREES := 101  ## Nobody needs to know of more in reach of a lumber camp than this.
enum Tab { OVERVIEW, SETTINGS, PEOPLE, OUTPUT, UPKEEP }

## Always in this order, for every building that has something to say on each.
const TABS := {Tab.OVERVIEW: "Overview", Tab.SETTINGS: "Settings", Tab.PEOPLE: "People", Tab.OUTPUT: "Output", Tab.UPKEEP: "Upkeep"}
const WIDTH := 440.0
const OPEN_WIDTH := 84.0  ## So that the buttons after these stay where they are, whatever these say.
const PLACES_WIDTH := 104.0
const SPOILS_BADLY := 1.0 / 7  ## Barrels a day, from which it is worth a warning.
const LOSS_TELLS := 0.1  ## Barrels a week, from which a cause is named.
const LOSES_BADLY := 10  ## Percent of a store in a week, from which it shows red.
const FOOD_NAMES := {B.Good.CATCH: "fish and meat", B.Good.FOOD: "provisions", B.Good.CORN: "corn", B.Good.VEGETABLES: "vegetables", B.Good.WHEAT: "wheat"}
## What is done about the trees in a farm, and what the button for it says.
const TREES := {
	Farms.Trees.FELL: ["Each takes 4 days to fell", "Fell them"],
	Farms.Trees.RING: ["Ringed, they give half a crop", "Ring the bark"],
	Farms.Trees.LEAVE: ["Left alone, with nothing sown there", "Leave them"],
}
const HARDLY_ANY := 90  ## Days for one barrel, beyond which it isn't worth a number.
const SPREAD_TELLS := 120  ## Percent, before bad barrels are worth a word.
const RAIN_TELLS := 12  ## Days before there is anything to say about the rain.

var _sim: Colony
var _building: Building
var crew: Array[int] = []  ## Who would build it, while it is only marked out.
var problem := ""  ## Why it can't be started yet.

var _overview: VBoxContainer
var _tab := Tab.OVERVIEW
var _tabs: Dictionary[int, Button] = {}
var _tab_line: Container
var upgrades := UpgradeStrip.new()  ## What can be added to it.
var asks := AskNotes.new(WIDTH)  ## The signs that hang over it, and why.
var _tab_dots: Dictionary[int, Control] = {}
var _about: Label  ## What it is for.
var _page: VBoxContainer  ## Everything on the first tab that isn't a button.
var _people: PeoplePage
var _output: OutputPage
var _settings: RowGrid
var _upkeep: UpkeepPage
var _status: Label
var _verdict: Label  ## How well it works, at the end of the same line.
var _verdict_gap: Control
var _reasons: Array[Label] = []  ## What would make it work better.
var _progress: ProgressBar
var _drawback: Label
var _nearby: Label  ## What it would do to others.
var needs_road := false  ## Whether the place is only as good as it looks once a planned road is laid.
var is_poor_spot := false  ## Whether the ground is outlined in yellow, while a building is being placed.
var way_text := ""  ## While a building is being placed: whose way it would be in. See Footfall.detour().
var _rows: RowGrid
var _inventory: InventoryView
var _bar: HBoxContainer  ## The buttons, always in the same place under the title, above anything that changes.
var _asked: HFlowContainer  ## Those that only some buildings have, below it,
var _buttons: Dictionary[String, Button] = {}  ## by what they say,
var _does: Dictionary[String, Callable] = {}  ## and what each does.
var _stop: Button
var change: Button  ## For a palisade,
var _free: Button
var staffing: HBoxContainer  ## Where people choose their own work: whether it is open to them, and to how many.
var _open: Button
var _staffed: HBoxContainer  ## How many may work there.
var _fewer: Button
var _more: Button
var _places: Label
var _dismantle: Button
var _bar_gap: Control
var _roster: Roster
var _planning: HBoxContainer
var _build: Button
var _problem: Label


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_overview = VBoxContainer.new()
	_overview.custom_minimum_size.x = WIDTH
	_overview.add_theme_constant_override("separation", 8)
	body.add_child(_overview)
	_roster = Roster.new()
	_roster.finished.connect(func(workers: Array[int], chosen: bool) -> void:
		_overview.visible = true
		workers_finished.emit(workers, chosen)
	)
	body.add_child(_roster)
	_make_overview()


func show_building(sim: Colony, building: Building) -> void:
	_sim = sim
	_building = building
	show_overview()


## Opens on a building that isn't started yet, with the people picked for it.
func show_plan(sim: Colony, plan: Building, workers: Array[int]) -> void:
	show_building(sim, plan)
	crew = workers


func _turn_to_first_tab() -> void:
	_tab = Tab.OVERVIEW


## Which pages there are for this building, given everything there is to say of it.
func _pages(rows: Array[Dictionary]) -> Array[Tab]:
	var found: Array[Tab] = [Tab.OVERVIEW]
	if not _has_tabs():
		return found
	if _has_places() or rows.any(func(row: Dictionary) -> bool: return row.get("tab") == Tab.SETTINGS):
		found.append(Tab.SETTINGS)
	if PeoplePage.has_any(_building):
		found.append(Tab.PEOPLE)
	if OutputPage.has_any(_building):
		found.append(Tab.OUTPUT)
	if Repairs.wears(_building) and Repairs.breaks_down(_sim):
		found.append(Tab.UPKEEP)
	return found


## Only what is finished has pages. Whatever is planned, being built or in ruins has one thing to say.
func _has_tabs() -> bool:
	return _sim.picks_work and not _is_plan() and _building.done and not _building.dismantling and not _building.is_ruin()


func _has_places() -> bool:
	return _building.takes_workers() and Choosing.most_places(_building) > 1 and not Staff.is_place(_sim, _building)  # The game works out how many those need.


## Turns to the first page with a red dot, for whoever clicked a sign over it.
func turn_to_need() -> void:
	refresh()
	for tab: Tab in _tab_dots:
		if _tab_dots[tab].visible and _tabs[tab].visible:
			_tab = tab
			refresh()
			return


func _is_plan() -> bool:
	return _building.id == Building.PLANNED


func _workers() -> Array[int]:
	return crew if _is_plan() else _sim.workers_at(_building.id)


func is_choosing_workers() -> bool:
	return _roster.visible


## Goes back from the list of people, as if the player had.
func close_workers() -> void:
	_roster.close()


## Puts the list of people away without a word.
func show_overview() -> void:
	_roster.visible = false
	_overview.visible = true


## Brings everything up to date.
func refresh() -> void:
	if _building == null:
		return
	_title.text = _building.title()
	var page := "%d %s %s %s" % [_building.id, _building.done, _building.dismantling, _building.is_ruin()]
	if page != shown_page:
		shown_page = page
		let_go()
	if _roster.visible:
		stay_on_screen()
		return
	_progress.visible = not _building.done and not _is_plan() and not _building.is_ruin()
	_show_building_state()
	stay_on_screen()


func _well_text() -> String:
	if _sim.picks_work:
		if not _building.done:
			return "%s in July and August.\nIt would last %s here" % [
				"Sweet, but poor" if _building.sweet else "Sweet when it is new, but foul", _well_time(),
			]
		if Nuisance.in_well(_sim, _building) != Nuisance.Kind.NONE:
			return "Foul. It is too close to the %s" % Widgets.FOULS[Nuisance.in_well(_sim, _building)]
		var left := Fittings.days_left(_sim, _building)
		if left == 0:
			return "Foul for good. Dig another, and take this one down"
		var text := Widgets.sentence(Widgets.WATERS[Water.well_water(_sim, _building)])
		if _building.sweet:
			text += ", all the year round" if _building.fitted else ". Only poor in July and August"
		else:
			text += ". Never foul, only poor in July and August" if _building.fitted else ". Foul every July and August"
		return "%s.\nIt will last %s more" % [text, _well_time()]
	return "Sweet, from a spring" if _building.sweet else "Good enough, but it may turn in hot weather"


func _well_time() -> String:
	var left := Fittings.days_left(_sim, _building)
	return "about %d months" % roundi(left / 30.0) if left >= 60 else Widgets.days(left)


## Where the water for a kitchen or a house comes from, and how good it is.
func _source_text() -> String:
	var source := Water.drunk_at(_sim, _building) if _building.kind == Defs.HOUSE or Water.carries_water(_building) else Water.water_for(_sim, _building)
	if source.is_empty():
		return "None to be had"
	var well: Building = source["well"]
	var text := "%s, from %s" % [
		Widgets.sentence(Widgets.WATERS[source["water"]]),
		("the river" if source["is_river"] else "the shore") if well == null else "the %s" % well.title().to_lower(),
	]
	if well != null and not well.done:
		text += ", once it is dug"
	return text + (", carried here" if well != null and Water.carries_water(_building) else "")


## Who sleeps here, for want of a bed near enough, or "" if nobody does.
func _camped_text() -> String:
	var count := _sim.workers_at(_building.id).filter(func(id: int) -> bool:
		return Camp.sleeps_out(_sim, _sim.settler_by_id(id))
	).size()
	if count == 0:
		return ""
	var means := "The cold will make them sick" if Health.cold(_sim) > 0 else "Sickness doesn't pass between them and the town"
	return "%s in tents here, too far from a bed.\n%s" % [Widgets.people(count), means]


## When a field can be planted.
func _planting_text() -> String:
	if not Farming.can_plant(_sim):
		return "From %s" % Calendar.day_text(B.PLANT_FROM)
	return "By %s, %s left" % [Calendar.day_text(B.PLANT_BY), Widgets.days(_days_to_plant())]


func _days_to_plant() -> int:
	return Calendar.days_until(_sim.day(), B.PLANT_BY) + 1


## Something the player should know about the place, while they can still give it up.
func _ground_text() -> String:
	return Widgets.too_close(_sim, _building) + "." if Widgets.too_close(_sim, _building) != "" else _ground()


func _ground() -> String:
	if _building.is_damp_store():
		return "Marsh nearby: food would spoil %s as on dry ground." % _times_as_fast()
	if _building.kind == Defs.STOREHOUSE:
		return "Dry ground: food will keep as well here as anywhere."
	if _building.kind == Defs.OUTPOST:
		return "In the open: food would spoil %s as in a dry storehouse." % _times_as_fast()
	if _building.is_bad_on_marsh(_sim.picks_work) and _building.kind not in [Defs.COOK_FIRE, Defs.KITCHEN]:
		return "This is marsh: %s" % ("a sick house here would do half as much good." if _building.kind in Defs.WARDS else "whoever lives here will fall sick more often.")
	if _building.kind in [Defs.COOK_FIRE, Defs.KITCHEN, Defs.LUMBER_CAMP, Defs.HUNTING_CAMP, Defs.WATER_HOUSE, Defs.WATCHTOWER]:
		return Verdicts.of_spot(_building, Effectiveness.of_spot(_sim, _building))
	if _building.kind == Defs.WELL and _sim.picks_work:
		return ""
	if _building.kind == Defs.WELL and not _building.sweet:
		return "Ordinary ground. The water may turn in hot weather, though not as badly as the shore's."
	if not _building.is_field():
		return ""
	if _sim.picks_work:
		return _slope_text()
	var spring := Calendar.day_text(B.PLANT_FROM)
	var lines: Array[String] = []
	match Widgets.soil(_building.crop.soil):
		"ordinary":
			lines.append("Thin soil. Corn would do far better on dark earth.")
		"marsh":
			lines.append("Marsh: corn does badly with wet feet.")
	var days := Construction.days_to_build(_sim, _building, _workers())
	if days < 0:
		days = Construction.days_for(_building, _building.workers_full() * _sim.work_speed / 100.0)
	if not Farming.can_plant(_sim):
		lines.append("Nothing will grow here until next year. The seed will wait in the ground until %s." % spring)
	elif days > _days_to_plant() - 1:
		lines.append("It may not be dug in time to plant this year. The seed would wait until %s." % spring)
	return "\n".join(lines)


## What the ground is like, for any crop.
func _slope_text() -> String:
	if _building.is_farm():
		return Widgets.farm_ground(_sim, _building) + "."
	var lines: Array[String] = []
	match Widgets.soil(_building.crop.soil):
		"ordinary":
			lines.append("Thin soil. Everything does better on dark earth.")
		"marsh":
			lines.append("Marsh: everything does badly with wet feet.")
	if _building.crop.on_hill:
		lines.append("A hillside, dug in rows along the hill. They hold about a fifth less.")
	return "\n".join(lines)


## How food keeps here against a storehouse on dry ground, bad barrels aside.
func _times_as_fast() -> String:
	return _times(Food.place_rate(_sim, _building) / float(B.SPOIL_STORED))


func _times(times: float) -> String:
	if roundi(times) == 2 and times >= 2.0:
		return "twice as fast"
	return "%s times as fast" % (str(roundi(times)) if times >= 2.0 else "%.1f" % times)


# --- How it is ---------------------------------------------------------------


func _show_building_state() -> void:
	var doing := Widgets.doing(_sim, _building) if not _is_plan() else "marked out, and not started"
	if doing == "" and _has_tabs():
		doing = "at work" if not _workers().is_empty() else "in good order"
	_status.visible = doing != ""
	if doing != "":
		_status.text = Widgets.sentence(doing)
		var wanting := not _is_plan() and Widgets.is_wanting(_sim, _building)
		Widgets.tint(_status, Widgets.WAX if wanting else Widgets.INK)
	_progress.value = floorf((1.0 - _building.progress() if _building.dismantling else _building.progress()) * 100.0)
	_drawback.text = _ground_text() if not _building.done and not _building.dismantling and not _building.ruined else ""
	if _is_plan() and needs_road:
		_drawback.text = Widgets.with_road(_drawback.text)
	_drawback.visible = _drawback.text != ""
	Widgets.tint(_drawback, Widgets.INK if _is_plan() and _sim.picks_work and not is_poor_spot else Widgets.AMBER)
	var others: Array[String] = []
	if not _building.done and not _building.dismantling and not _building.ruined:
		others.append(Widgets.nearby(_sim, _building))
		others.append(way_text if _is_plan() else "")
	others = others.filter(func(each: String) -> bool: return each != "")
	_nearby.text = "Nearby: %s." % ". ".join(others)
	_nearby.visible = not others.is_empty()
	change.visible = Palisade.is_part(_building) and not _building.dismantling
	var rows := _plan_rows() if _is_plan() else _clearing_rows() if _building.dismantling else _ruin_rows() if _building.is_ruin() else _finished_rows() if _building.done else _site_rows()
	upgrades.show_state(_sim, _building)
	_show_tabs(rows)
	upgrades.visible = upgrades.visible and _tab == Tab.OVERVIEW
	if _is_plan() or _tab != Tab.OVERVIEW:
		asks.hide()
	else:
		asks.show_state(_sim, _building)
	_status.visible = _status.visible and _tab == Tab.OVERVIEW and not (_sim.picks_work and asks.visible and _is_said_above())
	_show_verdict()
	if _tab == Tab.UPKEEP:
		rows = UpkeepPage.rows_for(_sim, _building, func(command: Dictionary) -> void: ordered.emit(command))
	elif _has_tabs():
		rows = rows.filter(func(row: Dictionary) -> bool: return row.get("tab", Tab.OVERVIEW) == _tab)
	_show_buttons(rows)
	match _tab:
		Tab.OVERVIEW:
			_rows.show_rows(rows)
		Tab.PEOPLE:
			_people.show_state(_sim, _building)
		Tab.OUTPUT:
			_output.show_state(_building, rows)
		Tab.SETTINGS:
			_settings.show_rows(rows)
		Tab.UPKEEP:
			_upkeep.show_state(_sim, _building, rows)
	_planning.visible = _is_plan()
	_problem.visible = _is_plan()
	_problem.text = problem if problem != "" else "Ready to build"
	Widgets.tint(_problem, Widgets.WAX if problem != "" else Widgets.INK_FADED)
	_build.disabled = problem != ""
	_inventory.visible = (_building.is_food_store() or _building.done and _building.job() == Defs.Job.COOK) and not _is_plan()
	if _inventory.visible:
		_inventory.show_stock(_building)
	_stop.visible = not _building.done and not _is_plan() and not _building.dismantling and not _building.ruined
	_show_staffing()
	_free.visible = not _sim.picks_work and not _sim.workers_at(_building.id).is_empty()
	var why_not := Dismantling.problem(_building)
	_dismantle.visible = (_building.done or _building.is_ruin()) and _building.kind not in [Defs.LANDING, Defs.BULWARK]
	_dismantle.disabled = why_not != ""
	_dismantle.tooltip_text = why_not
	_bar.visible = _tab == Tab.OVERVIEW and _bar.get_children().any(func(each: Control) -> bool: return each.visible and each != _bar_gap)


## Whether a sign's own words already say what the building is doing, or why it isn't.
func _is_said_above() -> bool:
	return Asks.of(_sim, _building).any(func(kind: Signs.Kind) -> bool: return kind in [Signs.Kind.NEEDS_PEOPLE, Signs.Kind.NEEDS_TREES, Signs.Kind.NEEDS_MENDING, Signs.Kind.NOT_NEEDED])


func _show_tabs(rows: Array[Dictionary]) -> void:
	var pages := _pages(rows)
	_tab_line.visible = pages.size() > 1
	if not pages.has(_tab):
		_tab = Tab.OVERVIEW
	for each in _tabs:
		_tabs[each].visible = pages.has(each)
		_tabs[each].set_pressed_no_signal(each == _tab)
	_tab_dots[Tab.UPKEEP].visible = pages.has(Tab.UPKEEP) and UpkeepPage.is_wanting(_sim, _building)
	_tab_dots[Tab.SETTINGS].visible = rows.any(func(row: Dictionary) -> bool: return row.get("tab") == Tab.SETTINGS and row.get("dot", false))
	_page.visible = _tab == Tab.OVERVIEW
	_people.visible = _tab == Tab.PEOPLE
	_output.visible = _tab == Tab.OUTPUT
	_settings.visible = _tab == Tab.SETTINGS
	_upkeep.visible = _tab == Tab.UPKEEP
	_about.text = Widgets.purpose(_building.kind, true) if _has_tabs() and _tab == Tab.OVERVIEW else ""
	_about.visible = _about.text != ""


## Every button that the rows have goes under the title, where nothing they say can move it.
func _show_buttons(rows: Array[Dictionary]) -> void:
	var wanted: Array[String] = []
	for row in rows:
		if not row.has("button"):
			continue
		var said: String = row["button"]
		wanted.append(said)
		if not _buttons.has(said):
			var made := Widgets.button(said)
			made.pressed.connect(func() -> void: _does[said].call())
			made.set_meta("dot", Widgets.dot(made))
			_asked.add_child(made)
			_buttons[said] = made
		_buttons[said].disabled = row.get("shut", false)
		_buttons[said].get_meta("dot").visible = row.get("dot", false)
		_does[said] = row["action"]
		row.erase("button")
	for said in _buttons:
		_buttons[said].visible = wanted.has(said)
	for i in wanted.size():
		if _buttons[wanted[i]].get_index() != i:
			_asked.move_child(_buttons[wanted[i]], i)
	_asked.visible = not wanted.is_empty()


## What raiders have burned, where there are no carpenters to fix it.
func _burned_row() -> Dictionary:
	var id := _building.id
	var on := not _building.renewing
	var cost := Repairs.lumber_to_renew(_building)
	return {
		"heading": "Rebuild", "text": "It takes %d lumber, and you have %d to spare" % [cost, maxi(0, Construction.lumber_to_spare(_sim))] if on else "%d%% done" % (_building.renewed * 100 / Repairs.FULL),
		"button": "Rebuild it" if on else "Stop rebuilding", "dot": on, "action": func() -> void: ordered.emit({"type": "renew", "id": id, "on": on}),
	}


## Worn right out, or burned. It can be built again where it stands, or cleared away.
func _ruin_rows() -> Array[Dictionary]:
	var id := _building.id
	var cost := int(_building.def()["timber"])
	var rows: Array[Dictionary] = []
	if _building.kind == Defs.PALISADE:
		rows.append({
			"heading": "Rebuild", "text": "What burned takes %d lumber, as it comes in" % _building.timber_missing(), "button": "Rebuild it", "dot": true,
			"action": func() -> void: ordered.emit({"type": "renew", "id": id, "on": true}),
		})
		return rows
	if _building.holds_anything():
		rows.append(_workers_row())
		var inside: Array[String] = []
		if _building.food() > 0:
			inside.append("%s of food, spoiling in the open" % Widgets.barrels(_building.food()))
		if _building.amount(B.Good.TIMBER) > 0:
			inside.append("%d loads of lumber" % _building.amount(B.Good.TIMBER))
		rows.append({"heading": "Inside", "text": "\n".join(inside) if not inside.is_empty() else "Tools and goods"})
	if _building.renewing:
		rows.append({
			"heading": "Rebuild", "text": "Once it is empty" if _building.holds_anything() else "Once there are %d loads of lumber to spare" % cost,
			"button": "Stop rebuilding", "action": func() -> void: ordered.emit({"type": "renew", "id": id, "on": false}),
		})
		return rows
	rows.append({
		"heading": "Rebuild", "text": "It takes %d lumber, and you have %d to spare" % [cost, maxi(0, Construction.lumber_to_spare(_sim))],
		"button": "Rebuild it", "shut": Construction.lumber_problem(_sim, _building.kind) != "", "dot": true,
		"action": func() -> void: ordered.emit({"type": "renew", "id": id, "on": true}),
	})
	return rows


## How well it works, and what would make it work better.
func _show_verdict() -> void:
	var found := Effectiveness.of(_sim, _building)
	_verdict.text = Verdicts.NAMES[found["verdict"]]
	_verdict.visible = _verdict.text != "" and _tab == Tab.OVERVIEW  # Its reasons are only there.
	_verdict_gap.visible = _status.visible
	Widgets.tint(_verdict, Verdicts.COLORS[found["verdict"]])
	var reasons: Array[Dictionary] = found["reasons"]
	for i in _reasons.size():
		_reasons[i].visible = i < reasons.size()
		if _reasons[i].visible:
			_reasons[i].text = Verdicts.text(_building, reasons[i])
	if _has_tabs() and _building.kind in Effectiveness.KINDS:  # One line that is always there: the worst, and then the next once that is put right.
		for i in range(1, _reasons.size()):
			_reasons[i].hide()
		_reasons[0].show()
		if reasons.is_empty():
			_reasons[0].text = "Nothing holds it back" if found["verdict"] == Effectiveness.Verdict.WELL else ""


## What it would take, and what the place is like. Nothing is spent until the player agrees.
func _plan_rows() -> Array[Dictionary]:
	var def := _building.def()
	var count := crew.size()
	var row := {"heading": "Workers", "text": "%s chosen" % Widgets.people(count) if count > 0 else "Nobody chosen", "button": "Choose workers", "action": _open_workers}
	var rows: Array[Dictionary] = []
	if not _sim.picks_work:
		rows.append(row)
	rows.append_array(_rating_rows())
	if int(def["timber"]) > 0:
		rows.append({"heading": "Lumber", "text": "%d, of the %d you have to spare" % [def["timber"], maxi(0, Construction.lumber_to_spare(_sim))]})
	var days := Construction.days_to_build(_sim, _building, crew)
	if _sim.picks_work and _building.kind != Defs.PALISADE:
		days = Construction.days_for(_building, _building.workers_full() * _sim.work_speed / 100.0)
	if days >= 0:
		rows.append({"heading": "Time", "text": Widgets.sentence(Widgets.about(days)) + (", plus carrying the lumber" if int(def["timber"]) > 0 else "")})
	if _sim.picks_work and _building.kind in Defs.SHARED_HOMES:
		rows.append({"heading": "Beds", "text": Widgets.beds_text(_sim, _building.kind)})
	rows.append_array(_place_rows())
	if Patience.breaks_word(_sim, _building.kind, _building.cell):
		rows.append({"heading": "Your word", "text": "You told the %s that you\nwouldn't build this. They will see it" % _sim.neighbors.people()["name"]})
	if _sim.picks_work and int(def["homes"]) > 0 and _building.kind != Defs.HOMESTEAD:
		rows.append({"heading": "Comfort", "text": _comfort_text()})
	if _building.kind == Defs.HOUSE:
		rows.append({"heading": "Water", "text": _source_text()})
	elif _building.kind == Defs.WELL:
		rows.append({"heading": "Water", "text": _well_text()})
	elif _building.kind == Defs.HUNTING_CAMP:
		rows.append_array(_game_rows())
	elif _building.kind == Defs.FISHING_STAGE:
		rows.append({"heading": "Fish", "text": Widgets.sentence(Widgets.spot_state(_sim, Fishing.fish_left(_sim, _building)))})
	return rows


## While it is taken down: who is at it, and what they still have to carry off.
func _clearing_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [_workers_row()]
	var claims := Claims.of(_sim)
	var things := _building.slots_taken()
	if things > 0:
		var to := Dismantling.place_for(_sim, _building, B.Good.FOOD, claims)
		rows.append({"heading": "Inside", "text": "%d barrels and tools to carry to the %s" % [things, to.title().to_lower()]})
	var lumber := _building.amount(B.Good.TIMBER)
	if lumber > 0:
		var to := Dismantling.place_for(_sim, _building, B.Good.TIMBER, claims)
		rows.append({"heading": "Lumber", "text": "%d to carry to the %s" % [lumber, to.title().to_lower()]})
	return rows


## What to do when more fish and venison comes in than anyone can use.
func _waste_rows() -> Array[Dictionary]:
	if not Food.wastes_catch(_sim):
		return [{"heading": "Waste", "text": "None. The cooks can use all of it"}] if _sim.picks_work else []
	if _sim.picks_work and Asks.of(_sim, _building).has(Signs.Kind.TOO_MUCH):  # The sign at the top says it.
		return []
	return [{"heading": "Waste", "tint": Widgets.WAX, "text": "More fish and venison is coming in than the cooks can use.\nHave fewer people here, or a smokehouse near the stores"}]


## What a hunter's camp has to hunt.
func _game_rows() -> Array[Dictionary]:
	return [
		{"heading": "Deer", "text": "About %d within reach. Felling trees near them,\nor building there, drives them off" % (Hunting.deer_near(_sim, _building) / B.DEER)},
		{"heading": "Wildfowl", "text": Widgets.sentence(Widgets.fowl_state(_building.wet))},
	]


## What a field or a cooking place would have to do with where it stands.
func _place_rows() -> Array[Dictionary]:
	if _building.is_field() and _sim.picks_work:
		return _crop_rows()
	if _building.is_field():
		return [
			{"heading": "Planting", "text": _planting_text()},
			{"heading": "Harvest", "text": "About %s, in a good year" % Widgets.barrels(B.FIELD_HARVEST * _building.crop.soil / 100)},
		]
	if _building.kind == Defs.HOMESTEAD:
		return _homestead_rows()
	if _building.kind == Defs.PALISADE:
		return WarWords.wall_rows(_sim, _building)
	if _building.kind in [Defs.COOK_FIRE, Defs.KITCHEN]:
		return [{"heading": "Water", "text": _source_text()}]
	if _building.kind == Defs.WATER_HOUSE:
		return _carrying_rows()
	if _building.kind == Defs.WATCHTOWER and not _sim.picks_work:
		return [{"heading": "Matchlocks", "text": "%d that nobody has, and each man here needs one" % Militia.arms_free(_sim)}]
	return []


## Where a water house gets its water, and how that compares with what the cooks use.
func _carrying_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var way := WaterHouse.route(_sim, _building)
	if _building.done:
		var there := _building.amount(B.Good.WATER)
		rows.append({"heading": "Casks", "text": "Dry. The cooks fetch their own" if there == 0 else "%d of %d barrels, %s" % [there, B.WATER_HOUSE_HOLDS, Widgets.WATERS[WaterHouse.quality(_building)]]})
	if way.is_empty():
		return rows
	rows.append({"heading": "Fetches", "text": Widgets.fetched_from(_sim, _building)})
	var used := WaterHouse.used_a_day(_sim, _building)
	var wanted := WaterHouse.hands_wanted(_sim, _building, way)
	if wanted > 0:
		var text := "About %s a week for the cooks near it.\n%s could carry that" % [Widgets.barrels(ceili(used * 7.0)), Widgets.sentence(Widgets.people(wanted)).trim_suffix(".")]
		if _building.done and not _sim.workers_at(_building.id).is_empty():
			text += ". These bring about %d" % roundi(WaterHouse.brought_a_day(_sim, _building, way) * 7.0)
		rows.append({"heading": "Needed", "text": text})
	if not _building.done and Ambush.is_possible(_sim):  # The verdict says so after that.
		var open := Ambush.open_part(_sim, way).size()
		rows.append({"heading": "The way", "text": "Safe all along it" if open == 0 else "Nobody guards %s of it" % Widgets.feet(open)})
	return rows


func _site_rows() -> Array[Dictionary]:
	var def := _building.def()
	var rows: Array[Dictionary] = [_workers_row() if not Homesteads.is_one(_building) else _couple_row()]
	rows.append_array(_rating_rows())
	if _building.kind == Defs.LUMBER_CAMP:
		rows.append(_trees_row("The closest ones", "%d to cut first"))
	if int(def["timber"]) > 0:
		var timber := "%d of %d loads here" % [_building.delivered, def["timber"]]
		var coming := _sim.on_the_way(_building, B.Good.TIMBER)
		if _sim.picks_work:
			timber += ", and %d on the way" % coming
		elif coming > 0:
			timber += "\n%d on the way" % coming
		if not _sim.picks_work and _building.timber_unused() > 0:
			timber += "\n%d not used yet" % _building.timber_unused()
		rows.append({"heading": "Lumber", "text": timber})
	var days := Construction.days_to_build(_sim, _building, _sim.workers_at(_building.id))
	if days >= 0:
		if _building.kind == Defs.PALISADE:
			days = Palisade.days_left(_building, _sim.workers_at(_building.id).size() * _sim.work_speed / 100.0)
		var left := Widgets.sentence(Widgets.about(days))
		if _building.timber_missing() > 0 and _building.kind != Defs.PALISADE:
			left += ", plus carrying the lumber"
		rows.append({"heading": "Time left", "text": left})
	elif _sim.picks_work:
		rows.append({"heading": "Time left", "text": "Nobody is at work on it"})
	rows.append_array(_place_rows())
	return rows


func _finished_rows() -> Array[Dictionary]:
	var def := _building.def()
	var rows: Array[Dictionary] = []
	if _building.broken and not Repairs.breaks_down(_sim):
		rows.append(_burned_row())
	if _building.emptying:
		rows.append(_emptying_row())
	elif _building.job() == Defs.Job.MOVE:
		rows.append(_moving_row())
	elif Staff.is_place(_sim, _building):
		rows.append_array(_staff_rows())
		rows.append_array(_rating_rows())
	elif _building.takes_workers():
		rows.append(_workers_row())
		rows.append_array(_rating_rows())
	if _building.kind == Defs.LUMBER_CAMP:
		rows.append(_trees_row("None in reach", "%d to cut next"))
	if _building.kind == Defs.LUMBER_CAMP or _building.amount(B.Good.TIMBER) > 0 and _building.keeps(B.Good.TIMBER):
		var lumber := "%d loads" % _building.amount(B.Good.TIMBER)
		if _building.kind == Defs.LUMBER_CAMP and Woodcutting.trees_off(_sim, _building) > 0.0 and not _sim.workers_at(_building.id).is_empty():
			lumber += "\nAbout %d more a week" % Woodcutting.loads_a_week(_sim, _building, Woodcutting.trees_off(_sim, _building))
		elif _building.kind == Defs.LUMBER_CAMP:
			lumber += "\nNone coming in"
		rows.append({"heading": "Lumber", "text": lumber})
	rows.append_array(_added_rows())
	if _building.job() == Defs.Job.FARM:
		rows.append_array(_field_rows())
	if _building.kind == Defs.HOMESTEAD:
		rows.append(_couple_row())
		rows.append_array(_homestead_rows())
		return rows
	if _building.kind == Defs.HOG_PEN:
		rows.append(_hogs_row())
	if _building.job() == Defs.Job.BURY:
		rows.append({"heading": "Graves", "text": "%d buried, %s" % [_building.graves, Widgets.graves_left(_building)]})
	if _building.kind == Defs.PALISADE:
		rows.append_array(WarWords.wall_rows(_sim, _building))
	if _building.kind == Defs.WATER_HOUSE:
		rows.append_array(_carrying_rows())
	if _building.job() == Defs.Job.GUARD:
		rows.append_array(WarWords.guard_rows(_sim, _building))
	if _building.job() == Defs.Job.COOPER:
		rows.append_array(_cooper_rows())
	if _building.job() == Defs.Job.SPLIT:
		rows.append_array(_yard_rows())
	if _building.job() == Defs.Job.DIG:
		var dug := "%d of the %d loads that London wants" % [_sim.ship.ore, B.ORDER_ORE]
		if not _sim.workers_at(_building.id).is_empty():
			dug += "\nAbout %d a week from these pits" % Mining.a_week(_sim, _building)
		rows.append({"heading": "Ore", "text": dug})
		rows.append({"heading": "The ship", "text": "%d of %d loads aboard" % [Lading.aboard(_sim), _sim.ship.hold]})
	if _building.keeps(B.Good.CATCH):
		var food := "%d barrels" % _building.food()
		if int(def["slots"]) >= 0:
			food = "%d of %d barrels" % [_building.food(), def["slots"]]
		match _building.job():
			Defs.Job.COOK when _sim.picks_work:
				rows.append_array(_quality_rows())
			Defs.Job.COOK:
				var meals := "%d ready" % (_building.cooked / B.MEAL)
				if not Kitchens.is_unmanned(_sim, _building):
					meals += "\nEnough for everyone for %s" % Widgets.days(int(Food.days_of_meals(_sim)))
				rows.append({"heading": "Meals", "text": meals})
				if not _sim.workers_at(_building.id).is_empty():
					rows.append({"heading": "Feeds", "text": _feeds_text()})
				rows.append(_to_cook_row(food))
				if _building.kind == Defs.KITCHEN:
					rows.append({"heading": "Ovens", "text": _ovens_text()})
				if Farming.eat_seed_problem(_sim) == "":
					rows.append({
						"heading": "Seed corn", "text": "There is nothing else to eat",
						"button": "Cook the seed corn",
						"action": func() -> void: ordered.emit({"type": "eat_seed"}),
					})
				rows.append({"heading": "Water", "text": _source_text()})
				rows.append({"heading": "Firewood", "text": "%d loads, enough for %d meals" % [
					_building.amount(B.Good.TIMBER), _meals_of_wood()
				]})
			Defs.Job.FISH:
				var count := _sim.workers_at(_building.id).size()
				rows.append({"tab": Tab.OUTPUT, "heading": "Catch", "text": "Up to %s a week\n%s waiting to be carried" % [
					Widgets.barrels(Fishing.a_week(_sim, count * Fishing.times(_building))), Widgets.barrels(_building.amount(B.Good.CATCH))
				]})
				rows.append_array(_waste_rows())
				rows.append({"heading": "Fish", "text": "%s\n%s" % [
					Widgets.sentence(Widgets.spot_state(_sim, Fishing.fish_left(_sim, _building))), _fishing_advice(count)
				]})
			Defs.Job.HUNT:
				var hunters := _sim.workers_at(_building.id).size()
				rows.append({"tab": Tab.OUTPUT, "heading": "Catch", "text": "Up to %s a week\n%s waiting to be carried" % [
					Widgets.barrels(Hunting.a_week(_sim, _building, hunters)), Widgets.barrels(_building.amount(B.Good.CATCH))
				]})
				rows.append_array(_waste_rows())
				rows.append_array(_game_rows())
			Defs.Job.SMOKE:
				rows.append_array(_smoking_rows())
			_ when _sim.picks_work:
				rows.append(_loses_row())
				rows.append(_slots_row())
			_:
				rows.append_array(_spoiling_rows())
				rows.append_array(_spoiled_rows())
				rows.append(_slots_row())
				if _building.rats > 0:
					rows.append({"heading": "Rats", "text": _rats_text()})
				if _building.amount(B.Good.SEED) > 0:
					rows.append({"heading": "Seed corn", "text": "Plant from %s to %s" % [
						Calendar.day_text(B.PLANT_FROM), Calendar.day_text(B.PLANT_BY),
					]})
	if Water.carries_water(_building):
		rows.append({"heading": "Water", "text": _source_text()})
	if _camped_text() != "":
		rows.append({"heading": "Sleep", "text": _camped_text()})
	var sickened: Array[String] = []
	var signs := Asks.of(_sim, _building)
	var before := Asks.drank_before(_sim, _building)
	if before > 0:
		sickened.append("%d still sick from bad water they drank earlier. The water is good now" % before)
	for each in Health.sources(_sim) if _sim.picks_work else []:
		if before > 0 and each["group"] == Health.Group.WATER:
			continue
		if each["place"] == _building.id and not signs.has(Signs.SICKENS[each["group"]]) and not (each["group"] == Health.Group.WATER and (signs.has(Signs.Kind.NEEDS_WELL) or signs.has(Signs.Kind.POOR_WATER))):
			sickened.append("%d caught it here" % each["count"] if each["group"] == Health.Group.CAUGHT else "%d still sick from %s" % [each["count"], Widgets.GROUPS[each["group"]]])
	if not sickened.is_empty():
		rows.append({"heading": "Sickness", "text": ", ".join(sickened)})
	elif _sim.picks_work and _building.kind in Defs.SHARED_HOMES and not signs.any(func(kind: Signs.Kind) -> bool: return kind in Signs.SICKENS.values() or kind == Signs.Kind.POOR_WATER):
		rows.append({"heading": "Sickness", "text": "Nobody has caught any here"})
	if _building.kind == Defs.WELL:
		rows.append({"heading": "Water", "text": _well_text()})
	if _building.job() == Defs.Job.MEND:
		var waiting := Repairs.waiting(_sim, _building)
		rows.append({
			"heading": "Waiting", "tint": Widgets.WAX if waiting.x > 0 else Widgets.INK,
			"text": "No buildings" if waiting.x == 0 else "%s, the longest for %s" % ["1 building" if waiting.x == 1 else "%d buildings" % waiting.x, Widgets.days(waiting.y)],
		})
	if _building.job() == Defs.Job.TAR:
		rows.append({"heading": "Tar", "text": Widgets.tar_text(_sim)})
		rows.append({"heading": "Stumps", "text": "%s, and %d here to burn\nEach makes %d barrels" % [Widgets.stumps_text(Exports.stumps_near(_sim, _building).size()), _building.amount(B.Good.STUMP), Exports.GIVES]})
	if PublicHouse.is_one(_building):
		rows.append_array(_ale_rows())
	if _building.kind in Defs.WARDS and _building.done and not _building.upgrading:
		var bedless := Needs.without_a_bed(_sim)
		var coming := Needs.visitors(_sim, _building).size()
		var lying := Needs.patients(_sim, _building)
		rows.append({"heading": "Beds", "text": "%d in bed, %d walking here, %d free%s" % [lying, coming - lying, Needs.SEATS[_building.kind] - coming, "\n" + Widgets.bedless(bedless) if bedless > 0 and not Asks.of(_sim, _building).has(Signs.Kind.NO_SICK_BED) else ""]})
		var walk := Needs.walk_to_ward(_sim, _building.rect())
		var is_far := walk < 0.0 or walk > B.WARD_FAR
		rows.append({"heading": "Walk", "text": "The sick can't get here" if walk < 0.0 else "%s from the middle of town, for the sick%s" % [Widgets.sentence(Widgets.about(walk)), ".\nToo far: they can infect others until they arrive" if is_far else ""], "tint": Widgets.AMBER if is_far else Widgets.INK})
		var cause := Widgets.not_for_a_tent(_sim)
		if cause != "":
			rows.append({"heading": "Cause", "text": cause, "tint": Widgets.AMBER})
		if _building.kind == Defs.SICK_HOUSE:
			rows.append({"heading": "Nursing", "text": "The sick get well twice as fast, and half as many die" if Needs.is_kept(_sim, _building) else "Nobody nurses them. Only the beds help"})
		if _building.boggy and _building.kind == Defs.SICK_HOUSE:
			rows.append({"heading": "Ground", "text": "Marsh. The beds do half as much good", "tint": Widgets.WAX})
	elif NinePins.is_one(_building):
		var here := Needs.visitors(_sim, _building).filter(func(each: Settler) -> bool: return each.staying > 0).size()
		rows.append({"heading": "Watching", "text": Widgets.people(here) if here > 0 else "Nobody just now"})
		rows.append({"heading": "Matches", "text": "Saturday afternoons, if it is dry" if NinePins.in_season(_sim) else "None until April"})
	elif _sim.picks_work and Needs.SEATS.has(_building.kind) and not _building.upgrading:
		var inside := Needs.visitors(_sim, _building).filter(func(each: Settler) -> bool: return each.staying > 0).size()
		rows.append({"heading": "Visitors", "text": "%d now, with room for %d" % [inside, Needs.SEATS[_building.kind]]})
	if _building.kind in Defs.CHURCHES and not _building.upgrading:
		var how := "Grief and sickness are a little easier to bear near it.\nIf someone read the prayers it would help more, a chaplain most"
		if _building.kind in Defs.LESSER_CHURCHES and Worship.is_read(_sim, _building):
			how = "Grief and sickness are a little easier to bear near it.\nA proper chapel would do about twice as much"
		elif Worship.read_by_chaplain(_sim, _building):
			how = "Grief and sickness are far easier to bear near it"
		elif Worship.is_read(_sim, _building):
			how = "Grief and sickness are easier to bear near it, and\nwould be more so with a chaplain here"
		rows.append({"heading": "Prayers", "text": "%s\n%s" % [Widgets.prayers_text(_sim, _building), how]})
	if int(def["homes"]) > 0 or _building.has_cabin():
		var living := _sim.settlers.filter(func(each: Settler) -> bool: return each.home == _building.id).size()
		if _sim.picks_work and _building.kind != Defs.HOMESTEAD:
			rows.append({"heading": "Beds" if not _building.has_cabin() else "Cabin", "text": "%d of %d beds taken" % [living, _building.homes()]})
		else:
			rows.append({"heading": "Houses", "text": "%d of the %d people it has room for" % [living, def["homes"]]})
	if _sim.picks_work and int(def["homes"]) > 0:
		rows.append({"heading": "Comfort", "text": _comfort_text()})
	if def.has("hearth"):
		rows.append({"heading": "Fire", "text": _hearth_text()})
	if _building.kind in Defs.SHARED_HOMES and (_sim.picks_work or _building.boarded or Clapboard.may_board(_sim, _building)):
		rows.append(_walls_row())
	if _building.kind == Defs.HOUSE:
		var near := _sim.settlers.filter(func(each: Settler) -> bool:
			return each.home == _building.id and Housing.work_near(_sim, each, _building)
		).size()
		rows.append({"heading": "Work", "text": "%s of them %s close by" % ["None" if near == 0 else str(near), "works" if near == 1 else "work"]})
		rows.append({"heading": "Kept by", "text": _keeper_text()})
		rows.append({"heading": "Corn loft", "text": _loft_text()})
		rows.append({"heading": "Water", "text": _source_text()})
	return rows


## What has been split, and what there is to split. The homes burn the same lumber.
func _yard_rows() -> Array[Dictionary]:
	var made := "%d loads ready" % _sim.clapboard
	if not _sim.workers_at(_building.id).is_empty():
		made += "\nAbout %d more a week" % Clapboard.a_week(_sim, _building)
	var left := "%d loads to spare" % maxi(0, Construction.lumber_to_spare(_sim))
	var to_burn := Winter.until_spring(_sim)
	if to_burn > 0:
		left += "\nHomes will burn about %d more this winter" % to_burn
	return [{"heading": "Clapboard", "text": made}, {"heading": "Lumber", "text": left}]


## Marks a row as one for the page of settings.
func _setting(row: Dictionary) -> Dictionary:
	row["tab"] = Tab.SETTINGS
	return row


## What has been added to it. What still could be is in the strip above the tabs: see upgrade_strip.gd.
func _added_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if _building.carted:
		rows.append({"heading": "Carts", "text": "Everyone here has one"})
	if _building.trained:
		rows.append({"heading": "Training", "text": "Whoever serves here fights better"})
	if _building.is_farm():
		if _building.fitted:
			rows.append({"heading": "Corn hills", "text": "Corn gives a fifth more, for less hoeing"})
		if _building.crop.has_scarecrow:
			rows.append({"heading": "Scarecrow", "text": "It keeps the crows off"})
		if _building.crop.has_dog:
			rows.append({"heading": "Dog", "text": "It keeps the deer off"})
	elif _building.fitted:
		var is_moving := _building.kind == Defs.BULWARK and Fittings.is_cannon_moving(_sim, _building)
		rows.append({
			"heading": {Defs.STOREHOUSE: "Casks", Defs.WELL: "Lining", Defs.BULWARK: "Cannon", Defs.CHAPEL: "Bells"}.get(_building.kind, "Cabin"),
			"text": {
				Defs.STOREHOUSE: "Tight, with cats about. Half as much spoils", Defs.WELL: "Stone",
				Defs.BULWARK: "Being moved to another bulwark" if is_moving else "Mounted. It takes %d men to fire it" % W.CANNON_CREW,
				Defs.CHAPEL: "Those who work near rest on Sundays, and work faster all week",
			}.get(_building.kind, "Its crew sleep here. %d beds, and nobody else can have one" % _building.homes()),
		})
	return rows


## What there is to drink at a public house, and whether they brew more.
func _ale_rows() -> Array[Dictionary]:
	var id := _building.id
	var text := "%d drinks ready" % _building.ale if _building.ale > 0 else "None ready"
	if _sim.casks > 0:
		text += ", and %s from England" % Widgets.casks(_sim.casks)
	elif _building.ale == 0:
		text += ". People still come, for less"
	if not PublicHouse.can_brew(_sim):
		return [{"heading": "Ale", "text": text + "\nNobody knows how to brew more. A brewer may offer to stay off a ship"}]
	if _building.is_dry:
		text += "\nNobody brews, and the cooks use the wheat"
	elif PublicHouse.lacks_wheat(_sim, _building):
		text += "\nThere is no wheat to brew with. A barrel makes %d" % PublicHouse.DRINKS
	else:
		text += "\n%s of wheat kept to brew with. Each makes %d" % [Widgets.barrels(_sim.total_stored(B.Good.WHEAT)), PublicHouse.DRINKS]
	return [{"heading": "Ale", "text": text}, _setting({
		"heading": "Brewing", "text": "No. The cooks use the wheat" if _building.is_dry else "Yes, with any wheat in the stores",
		"button": "Brew ale" if _building.is_dry else "Stop brewing",
		"action": func() -> void: ordered.emit({"type": "brew", "id": id, "on": _building.is_dry}),
	})]


func _walls_row() -> Dictionary:
	return {"heading": "Walls", "text": "Brick. Warm, and no fire can take it" if _building.bricked else "Clapboard, which keeps some warmth in" if _building.boarded else "Mud, and drafty"}


## Whose homestead it is, or will be.
func _couple_row() -> Dictionary:
	var names: Array[String] = []
	for id in _sim.workers_at(_building.id):
		names.append(_sim.settler_by_id(id).name)
	return {"heading": "Couple", "text": Widgets.listed(names) if not names.is_empty() else "Nobody. The next couple with no homestead will take it"}


func _homestead_rows() -> Array[Dictionary]:
	var has_church := Homesteads.has_church(_sim, _building, not _building.done)
	return [
		{"heading": "Sends you", "text": "About %s of corn, every October" % Widgets.barrels(Homesteads.a_year(_sim, _building, not _building.done))},
		RatingLook.church_row(has_church),
		{"heading": "Needs", "text": "Nothing from you, once it is built"},
		{"heading": "Children", "text": _children_text(has_church)},
		{"heading": "Ground", "text": Widgets.sentence(Widgets.soil(_building.crop.soil)) + (". Dark earth would give twice as much" if _building.crop.soil < B.GOOD_SOIL else "")},
	]


func _children_text(has_church: bool) -> String:
	var names: Array[String] = []
	for child in Children.at(_sim, _building):
		names.append(String(child["name"]).get_slice(" ", 0))
	if names.is_empty():
		return "None yet" if has_church else "None. They want somewhere to pray first"
	return "%s, who will come to town at a year old" % Widgets.listed(names)


func _comfort_text() -> String:
	if _building.kind == Defs.HOUSE:
		return "People rest well here, tire more slowly,\nand put up with more"
	return "%s sleep close together, so sickness %s" % (["Thirty", "spreads fast"] if _building.kind == Defs.BUNKHOUSE else ["Only eight", "spreads little"])


## The wood people have at home, how long it will last, and what they burn.
func _hearth_text() -> String:
	var a_winter := 0
	for month: int in [11, 12, 1, 2, 3]:
		a_winter += B.HEARTH[month - 1] * Calendar.MONTH_DAYS[month - 1]
	a_winter = a_winter * int(_building.def()["hearth"]) / 10000
	if _building.bricked:
		a_winter = a_winter * B.BRICK_BURNS / 100
	elif _building.boarded:
		a_winter = a_winter * B.BOARDED_BURNS / 100
	if not Winter.is_season(_sim):
		return "Burns about %d loads of lumber a winter" % a_winter
	var here := "%d loads of wood here" % _building.amount(B.Good.TIMBER)
	if _building.is_cold and _building.broken:
		return "It does no good until the building is fixed"
	if _building.is_cold:
		return "Out, with no wood to burn" if _building.amount(B.Good.TIMBER) == 0 else "%s, to be lit tonight" % here
	if _sim.picks_work:
		var lasts := Winter.days_left(_sim, _building)
		return "%s, enough for %s%s" % [here, Widgets.days(lasts), ", as the frost burns twice as much" if Winter.is_frost(_sim) else ""] if Winter.burns(_building, _sim.day(), Winter.is_frost(_sim)) > 0 else "%s, for the cold to come" % here
	var burns := Winter.burns(_building, _sim.day(), Winter.is_frost(_sim))
	if burns == 0:
		return "%s, for the cold to come" % here
	return "%s, enough for %s\n%s" % [
		here, Widgets.days(Winter.days_left(_sim, _building)),
		"The frost makes them burn twice as much" if Winter.is_frost(_sim) else "They fetch it from your lumber themselves",
	]


## Who keeps the house, or why nobody does, and what comes of it.
func _keeper_text() -> String:
	var keeper := Households.keeper_of(_sim, _building)
	if keeper != null:
		return "%s\nA barrel makes %d meals, not %d, and fewer fall sick" % [keeper.name, B.KEPT_BARREL / B.MEAL, B.HOME_BARREL / B.MEAL]
	var has_women := _sim.settlers.any(func(each: Settler) -> bool: return each.is_woman and each.home == _building.id)
	return "Nobody, as %s\nIf kept, a barrel would make %d meals, not %d,\nand fewer would fall sick" % [
		"its women are at work or sick" if has_women else "no women live here", B.KEPT_BARREL / B.MEAL, B.HOME_BARREL / B.MEAL,
	]


## What a household has of its own, and what they are doing with it.
func _loft_text() -> String:
	var text := "%d of %d barrels, their own" % [_building.food(), B.LOFT]
	if _sim.settlers.all(func(each: Settler) -> bool: return each.home != _building.id):
		return text
	var eating := Households.eating_at(_sim, _building)
	if eating > 0:
		text += "\n%s here now" % ("1 person eats" if eating == 1 else "%d people eat" % eating)
	elif _building.food() > 0:
		text += "\nKept for when they need it"
	if _building.food() > B.LOFT - B.LOAD[B.Good.CORN]:
		return text
	if _sim.ration != B.Ration.FULL:
		return text + "\nNot filled while rations are cut"
	if Food.days_of_food(_sim) < B.LOFT_OPENS:
		return text + "\nNot filled until the stores hold %d days of food" % int(B.LOFT_OPENS)
	return text + "\nThey are filling it"


## How full a store is. What is in it shows in the case below.
func _slots_row() -> Dictionary:
	var taken := _building.slots_taken()
	var most: int = _building.def()["slots"]
	if most < 0:
		return {"heading": "Slots", "text": "%d taken. There is always room for more" % taken}
	var row := {"heading": "Slots", "text": "%d of %d taken" % [taken, most]}
	if taken >= most:
		row["text"] += ". It is full"
	var waiting := _sim.buildings[0].fresh()
	if waiting > 0 and not _sim.picks_work and not _building.emptying and _building.kind != Defs.OUTPOST:
		row["text"] += "\n%s more at the landing place" % Widgets.barrels(waiting)
	if (taken > 0 or _sim.picks_work) and not _building.emptying and not _building.upgrading and _building.kind != Defs.OUTPOST:
		row["shut"] = taken == 0
		row["button"] = "Move everything out"
		row["action"] = _move_goods
	return row


## How the corn is doing, and what it is likely to come to.
func _field_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if _building.is_farm() and _building.food() > 0:
		rows.append({"heading": "Waiting", "text": "%s, to go to the stores" % Widgets.sentence(Widgets.barrels(_building.food()))})
	var crop := _building.crop
	match crop.state:
		Crop.State.NONE:
			if crop.last >= 0:
				rows.append({"tab": Tab.OUTPUT, "heading": "Last harvest", "text": Widgets.barrels(crop.last)})
			if _sim.picks_work:
				rows.append_array(_crop_rows())
			elif Farming.can_plant(_sim):
				rows.append({"heading": "Planting", "text": _planting_text()})
		Crop.State.SOWING:
			rows.append({"heading": "Planting", "text": "%d%% done" % (_building.making * 100 / B.SOW_TICKS)})
		Crop.State.GROWING:
			var rain := "Too soon to tell"
			if crop.days >= RAIN_TELLS:
				rain = Widgets.sentence(Widgets.rainfall(crop.rain()))
			if crop.hoeing() > 0:
				rows.append({"heading": "Weeds", "text": Widgets.sentence(Widgets.weeds(crop.care()))})
			rows.append({"heading": "Rain", "text": rain})
			rows.append({"heading": "Ground", "text": Widgets.sentence(Widgets.ground(crop) if _sim.picks_work else Widgets.soil(crop.soil))})
			rows.append({"heading": "Harvest", "text": "About %s,\nwith the people here now" % (
				Widgets.barrels(Farming.harvest_forecast(_sim, _building))
			)})
			rows.append_array(_tree_rows())
		Crop.State.RIPE:
			rows.append({"heading": "Harvest", "text": "%d of %s still to pick" % [
				crop.left, Widgets.barrels(crop.size)
			]})
			if not crop.is_hardy():
				rows.append({"heading": "Frost", "text": "In %s. It kills what is left" % (
					Widgets.days(Calendar.days_until(_sim.day(), B.FROST))
				)})
	if _building.food() > 0 and not _building.is_farm():
		rows.append({"heading": "Here", "text": "%s of %s" % [Widgets.barrels(_building.food()), FOOD_NAMES[Food.first_food(_building)]]})
	if _building.amount(B.Good.SEED) > 0:
		rows.append({"heading": "Seed corn", "text": "%s, ready to plant" % Widgets.barrels(_building.amount(B.Good.SEED))})
	return rows


## What taking it down would give and cost.
func _dismantling_text() -> String:
	var lines: Array[String] = []
	var lumber := Dismantling.lumber_back(_building)
	if lumber > 0:
		var of := "" if _building.kind == Defs.PALISADE or _building.carted or _building.boarded_with_lumber else " of the %d" % _building.def()["timber"]
		lines.append("The people here, and some who are idle, would take it down and carry off %d%s lumber it is built of." % [lumber, of] if of != "" else "The people here, and some who are idle, would take all of it down, and carry off %d loads of lumber." % lumber)
	else:
		lines.append("The people here, and some who are idle, would take it down.")
	var claims := Claims.of(_sim)
	if _building.kind == Defs.LUMBER_CAMP and _building.amount(B.Good.TIMBER) > 0:
		lines.append("All %d loads kept here would go to the %s. None are lost." % [
			_building.amount(B.Good.TIMBER), Dismantling.place_for(_sim, _building, B.Good.TIMBER, claims).title().to_lower()
		])
	if _building.has_weir:
		lines.append("The weir here would be lost.")
	if _building.carted:
		lines.append("The carts here would be lost.")
	if _building.kind == Defs.CLAPBOARD_YARD and _sim.clapboard > 0:
		lines.append("The clapboard already split is kept.")
	if _building.kind in [Defs.STOREHOUSE, Defs.OUTPOST] and _building.slots_taken() > 0:
		lines.append("Everything in it would be carried to the %s first." % Dismantling.place_for(_sim, _building, B.Good.FOOD, claims).title().to_lower())
	if _building.is_field():
		if _building.crop.state != Crop.State.NONE:
			lines = ["What grows here would be lost, and its seed with it."]
		elif _building.amount(B.Good.SEED) > 0:
			lines = ["%s of seed corn can be planted somewhere else." % Widgets.barrels(_building.amount(B.Good.SEED))]
	var living := _sim.settlers.filter(func(each: Object) -> bool: return each.home == _building.id).size()
	if living > 0:
		lines.append("%s would have to sleep outside, unless there are beds elsewhere." % Widgets.people(living))
	if _building.kind == Defs.HOUSE and _building.food() > 0:
		lines.append("The %s in its loft would be carried to your stores." % Widgets.barrels(_building.food()))
	if _building.kind == Defs.STOREHOUSE and _sim.buildings.filter(func(each: Building) -> bool:
		return each.done and each.kind == Defs.STOREHOUSE
	).size() == 1:
		lines.append("It is your only storehouse.")
	if _building.cooked >= B.MEAL:
		var back := Kitchens.barrels_back(_sim, _building)
		var ready := Widgets.meals(_building.cooked / B.MEAL)
		if back > 0:
			var what := "%s of provisions" if Kitchens.good_back(_building) == B.Good.FOOD else "%s of rotten provisions"
			lines.append("Its %s would go back into %s." % [ready, what % Widgets.barrels(back)])
		else:
			lines.append("Its %s would be lost, as there are too few to fill a barrel." % ready)
	return " ".join(lines)


## How many hogs are in a pen, and a way to eat some.
func _hogs_row() -> Dictionary:
	var here := Hogs.here(_sim, _building)
	if _sim.picks_work:
		return _herd_row(here)
	if here == 0:
		return {"heading": "Hogs", "text": "None"}
	var more := "They are breeding"
	if Hogs.a_month(_sim) > 0:
		more = "About %d more a month" % Hogs.a_month(_sim)
	elif not Hogs.are_breeding(_sim):
		more = "Too few to breed" if _sim.hogs < 2 else "Too thin to breed before the autumn" if _sim.day() < B.HOGS_BREED_FROM else "No room for more"
	var count := 1 if here < 10 else 5
	return {
		"heading": "Hogs", "text": "%d of %d\n%s\nEach is %s of pork" % [here, B.HOGS_IN_PEN, more, Widgets.barrels(B.HOG_BARRELS)],
		"button": "Slaughter %d" % count,
		"action": func() -> void: ordered.emit({"type": "slaughter", "count": count}),
	}


## Where the hogs are and what comes of it, and a way to send them out or call them home.
func _herd_row(here: int) -> Dictionary:
	var id := _building.id
	var row := {"heading": "Hogs", "text": "%d of %d" % [here, Hogs.room_in_one(_sim)]}
	var is_kept := Hogs.is_kept(_sim, _building)
	if Hogs.is_out(_building):
		row["text"] += ", in a field\n" + ("%s left" % Widgets.sentence(Widgets.days(Hogs.days_for(_sim, _building, _building.rooted))) if is_kept else "Nobody is minding them, so nothing gets done")
		row["button"] = "Call them home"
		row["action"] = func() -> void: ordered.emit({"type": "call_hogs", "id": id})
		return row
	row["text"] += ", at home\n" + ("A barrel of pork about every %s" % Widgets.days(maxi(1, ceili(B.HOGS_PORK / float(maxi(1, here))))) if is_kept else "Nobody is minding them, so there is no pork")
	row["button"] = "Send them to a field"
	row["shut"] = here == 0 or _building.is_shut()
	row["action"] = func() -> void: patch_asked.emit(_building)
	return row


## What is in a storehouse, and the people to carry it out.
func _emptying_row() -> Dictionary:
	if not _sim.workers_at(_building.id).is_empty():
		return _carriers_row()
	var id := _building.id
	return {
		"heading": "Emptying", "text": "Nothing new is put in here",
		"button": "Use it again",
		"action": func() -> void: ordered.emit({"type": "empty_store", "id": id, "on": false}),
	}


## Sends everyone who is idle to carry what is here to a storehouse. It takes no skill,
## and it can't wait, so there is nobody to choose.
func _move_goods() -> void:
	ordered.emit({"type": "move_goods", "id": _building.id})


## Who is moving what is here, and a way to send whoever else is idle by now.
func _carriers_row() -> Dictionary:
	var row := {"heading": "Moving", "text": "%s at it" % Widgets.people(_sim.workers_at(_building.id).size())}
	var able := Crews.able_to_carry(_sim).size()
	if able > 0 and not _sim.picks_work and Hauling.left_to_fetch(_sim, _building) > 0:
		row["button"] = "Send %d more" % able
		row["action"] = _move_goods
	return row


## The landing place, or an outpost: what could be moved, and the people to do it.
func _moving_row() -> Dictionary:
	if not _sim.workers_at(_building.id).is_empty():
		return _carriers_row()
	var count := Hauling.to_move(_sim, _building)
	if count != Vector2i.ZERO and _sim.picks_work and _building.kind == Defs.LANDING:
		return {"heading": "To move", "text": "%s to a storehouse" % Widgets.goods(count)}
	if count != Vector2i.ZERO:
		return {
			"heading": "To move", "text": "%s to a storehouse" % Widgets.goods(count),
			"button": "Move to storehouse", "action": _move_goods,
		}
	var why := "Nothing"
	if _building.slots_taken() > 0:
		why = "These will keep better in a storehouse" if _building.kind == Defs.LANDING else "There is no storehouse to take it to"
		for other in _sim.buildings:
			if other.kind == Defs.STOREHOUSE and other.done:
				why = "The storehouses are full"
	return {"heading": "To move", "text": why}


## How many people can eat from here, and whether that is everyone.
func _feeds_text() -> String:
	var cooks := _sim.workers_at(_building.id).size()
	var text := "About %d people, with %s" % [Verdicts.near(Kitchens.feeds(_sim, _building)), "1 cook" if cooks == 1 else "%d cooks" % cooks]
	var there := _sim.settlers.size() - _sim.away_count()
	var total := 0
	var places := 0
	for each in _sim.buildings:
		if each.job() == Defs.Job.COOK and not _sim.workers_at(each.id).is_empty():
			total += Kitchens.feeds(_sim, each)
			places += 1
	if places > 1:
		text += "\nAll your cooks together, about %d" % Verdicts.near(total)
	return text + "\nThere are %d to feed" % there


func _spoiled_rows() -> Array[Dictionary]:
	var bad := Food.bad_to_clear(_sim, _building)
	if bad == 0:
		return []
	return [{
		"heading": "Spoiled", "text": "%s, to be thrown out today" % Widgets.barrels(bad),
	}]


## What the ovens make of a barrel, and whether anyone here knows how to use them.
func _ovens_text() -> String:
	var text := "%d meals from each barrel" % Kitchens.barrel_meals(_sim, _building)
	if Kitchens.has_baker(_sim, _building):
		return text + ", with a baker"
	return text + "\nA baker would make %d. %s" % [
		int(_building.def()["barrel_meals"]) + B.BAKER_MEALS,
		"You have one" if _sim.settlers.any(func(each: Settler) -> bool: return each.skill == B.Skill.BAKER) else "One may come with a ship",
	]


func _meals_of_wood() -> int:
	var barrels := _building.amount(B.Good.TIMBER) * int(_building.def()["load_barrels"]) - _building.burned
	return maxi(0, barrels) * Kitchens.barrel_meals(_sim, _building)


## What the smokehouse has to do, and what it has done.
func _smoking_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not _sim.workers_at(_building.id).is_empty():
		rows.append({"heading": "Smokes", "text": "Up to %s a week" % Widgets.barrels(Smoking.a_week(Smoking.workings(_sim, _building)))})
	rows.append({"heading": "Catch", "text": "%s hanging here\n%s more to spare in the stores\nThe cooks are left enough for a day" % [
		Widgets.barrels(_building.amount(B.Good.CATCH)), Widgets.barrels(Smoking.to_spare(_sim)),
	]})
	rows.append({"heading": "Smoked", "text": "%s so far" % Widgets.barrels(_sim.barrels_smoked)})
	var wood := maxi(0, _building.amount(B.Good.TIMBER) * Smoking.per_load(_sim) - _building.burned)
	rows.append({"heading": "Firewood", "text": "%d loads, enough for %s" % [_building.amount(B.Good.TIMBER), Widgets.barrels(wood)]})
	return rows


## Whose casks are seen to here, and what is ready for London.
func _cooper_rows() -> Array[Dictionary]:
	var near := Coopering.stores_near(_sim, _building.rect())
	var casks := "No stores are close enough"
	if not near.is_empty():
		casks = "%s in %s nearby.\n%s" % [
			Widgets.sentence(Widgets.barrels(Coopering.barrels_near(_sim, _building.rect()))), "1 store" if near.size() == 1 else "%d stores" % near.size(),
			"Half as much rots there, and rats get half as much" if Coopering.is_kept(_sim, _building) else "Nobody well is here to see to them",
		]
	var rows: Array[Dictionary] = [{"heading": "Casks", "text": casks}]
	var staves := "%d bundles ready to go home" % _sim.staves
	if Coopering.wants_staves(_sim):
		staves = "%d of the %d bundles London asked for" % [_sim.staves, B.ORDER_STAVES]
		if Coopering.lacks_wood(_sim, _building):
			staves += "\nThere is no lumber to spare for more%s" % (" until spring" if Winter.until_spring(_sim) > 0 else "")
		else:
			staves += "\nUp to %d a week, each from a load of lumber" % Coopering.a_week(_sim, _building)
	rows.append({"heading": "Staves", "text": staves})
	return rows


func _fishing_advice(count: int) -> String:
	match Fishing.season(_sim):
		Fishing.Season.RUN:
			return "The sturgeon will be gone in some weeks. Until then, nobody can fish it out" if _sim.picks_work else "More than anyone could ever catch"
		Fishing.Season.NONE:
			return "They are back in March" if _sim.picks_work else ""
	if count * Fishing.times(_building) > Fishing.steady(_sim) and _building.has_weir:
		return "They will run out in time, and then come back"
	if count > Fishing.steady(_sim) and not _building.has_weir:
		return "They will run out in time, and then come back.\nWith %s here, they never would" % Widgets.people(Fishing.steady(_sim))
	return "So few people will never fish it out"


func _rats_text() -> String:
	var text := "About %d, eating %s" % [_building.rats, Widgets.weekly(Rats.weekly(_sim, _building))]
	var most := Rats.most(_building)
	if most > _building.rats + B.RATS_COME:
		return text + "\nWith so much food here, there will be %d" % most
	return text + "\nThe less is kept in one place, the fewer they are"


## All that a store loses, as one number, and what to blame for it, the worst first.
func _loses_row() -> Dictionary:
	var row := {"heading": "Loses", "picture": InventoryView.picture(B.Good.BAD), "info": func() -> void: spoilage_asked.emit()}
	if _building.food() == 0:
		row["text"] = "Nothing here to spoil\n"
		return row
	var losses := Food.losses(_sim, _building)
	var total := 0.0
	var causes := losses.keys()
	for each: float in losses.values():
		total += each
	causes.sort_custom(func(a: Food.Loss, b: Food.Loss) -> bool: return losses[a] > losses[b] or (losses[a] == losses[b] and a < b))
	var whole := 0  # The sum of what is said below, so that it adds up.
	for each: float in losses.values():
		whole += roundi(each) if each >= 1.0 else 0
	var lines: Array[String] = [Widgets.sentence(Widgets.weekly(whole * 10 if whole > 0 else roundi(total * 10.0)))]
	if _sim.day() < B.SPOIL_FROM and total == 0.0:
		lines = ["Nothing yet, so soon after the landing"]
	var blamed: Array[String] = []  # All on one line, which is always there.
	for cause: Food.Loss in causes:
		if losses[cause] >= LOSS_TELLS:
			var name_of := _loss_text(cause)
			blamed.append("%s: %s" % [name_of if blamed.is_empty() else name_of.left(1).to_lower() + name_of.substr(1), "less than 1" if losses[cause] < 1.0 else str(roundi(losses[cause]))])
	lines.append(", ".join(blamed) if not blamed.is_empty() else "Nothing does it much harm")
	row["text"] = "\n".join(lines)
	if total * 100.0 >= _building.food() * LOSES_BADLY and total >= 1.0:
		row["tint"] = Widgets.WAX
	return row


func _loss_text(cause: Food.Loss) -> String:
	match cause:
		Food.Loss.CATCH:
			return "Fresh fish and meat"
		Food.Loss.DEAD:
			return "The unburied dead"
		Food.Loss.RATS:
			return "Rats"
		Food.Loss.LEAKS:
			return "The leaking roof"
	if not _building.def()["covered"]:
		return "Lying in the open"
	return "Damp from the marsh" if _building.damp > 0 else "Age"


## How good the meals are, and what makes them so. Anything else shows only when it stops the cooking.
func _quality_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var is_unmanned := Kitchens.is_unmanned(_sim, _building)
	if _building.pot.is_empty():
		rows.append({"heading": "Meals", "text": "Nobody is cooking" if is_unmanned else "Nothing has been cooked yet"})
	else:
		var parts := Meals.parts(_sim, _building)
		var lines: Array[String] = ["Nobody is cooking" if is_unmanned else Widgets.GRADES[Meals.grade_now(_sim, _building)]]
		for part: Meals.Part in parts:
			lines.append("%s  %s" % ["+" if parts[part] > 0 else "–", _part_text(part, parts[part])])
		rows.append({"heading": "Meals", "text": "\n".join(lines)})
	var lacks_wood := Kitchens.lacks_wood(_sim, _building)
	var lacks_food := Kitchens.lacks_food(_sim, _building)
	rows.append({
		"heading": "Supplies", "tint": Widgets.WAX if lacks_wood or lacks_food else Widgets.INK,
		"text": "No firewood, so nothing can be cooked" if lacks_wood else "There is nothing to cook" if lacks_food else "Food and firewood enough",
	})
	if Farming.eat_seed_problem(_sim) == "":
		rows.append({
			"heading": "Seed corn", "text": "There is nothing else to eat",
			"button": "Cook the seed corn", "action": func() -> void: ordered.emit({"type": "eat_seed"}),
		})
	return rows


func _part_text(part: Meals.Part, points: int) -> String:
	match part:
		Meals.Part.VARIETY:
			var names: Array[String] = []
			for food in Meals.kinds(_building):
				names.append(FOOD_NAMES.get(food, "spoiled food"))
			return Widgets.sentence(", ".join(names)) if points > 0 else "Only %s" % names[0]
		Meals.Part.WATER:
			return ["Foul water", "Poor water", "Sweet water"][points + 1]
		Meals.Part.OVENS:
			return "Bread from its ovens" if points > 0 else "No ovens, as a kitchen has"
	if points > 0:
		return "A baker"
	return "No baker" if _building.kind == Defs.KITCHEN else "No baker, who would need ovens"


## How many barrels go bad here, and why. Fresh fish and meat go so much faster that they have a line of their own.
func _spoiling_rows() -> Array[Dictionary]:
	var lost := Food.lost_a_day(_sim, _building, false)
	var row := {
		"heading": "Spoiling", "picture": InventoryView.picture(B.Good.BAD),
		"text": "%s\n%s" % [_rate_text(lost, _building.fresh() > _building.amount(B.Good.CATCH)), _spoiling_why()],
		"info": func() -> void: spoilage_asked.emit(),
	}
	if lost >= SPOILS_BADLY and Food.spoil_rate(_sim, _building) >= B.SPOIL_STORED * 2:
		row["tint"] = Widgets.WAX
	var rows: Array[Dictionary] = [row]
	if _building.amount(B.Good.CATCH) > 0:
		lost = Food.lost_a_day(_sim, _building, true)
		var fresh := {
			"heading": "Fresh catch", "picture": InventoryView.picture(B.Good.BAD_CATCH),
			"text": "%s, going bad:\n%s" % [Widgets.barrels(_building.amount(B.Good.CATCH)), _rate_text(lost, true)],
		}
		if lost >= 1.0:
			fresh["tint"] = Widgets.WAX
		rows.append(fresh)
	return rows


func _rate_text(lost: float, has_any: bool) -> String:
	if not has_any:
		return "Nothing here to spoil"
	if _sim.day() < B.SPOIL_FROM:
		return "Nothing yet, so soon after the landing"
	if lost < 1.0 / HARDLY_ANY:
		return "Hardly any"
	if lost < 0.7:
		return "About 1 barrel every %s" % Widgets.days(roundi(1.0 / lost))
	return "About %s a day" % Widgets.barrels(roundi(lost))


func _spoiling_why() -> String:
	var lines: Array[String] = ["On dry ground"]
	if not _building.def()["covered"]:
		lines = ["In the open, and it's raining" if _sim.weather.raining and not Winter.is_snowing(_sim) else "In the open"]
	elif _building.damp > 0:
		lines = ["Damp, with marsh nearby"]
	if Food.spread(_building) >= SPREAD_TELLS and _building.fresh() > 0:
		lines.append("Bad barrels are turning the rest")
	if Food.is_by_the_dead(_sim, _building):
		lines.append("The unburied dead make it worse")
	if Coopering.keeps_tight(_sim, _building):
		lines.append("A cooper halves it, with tight casks")
	return "\n".join(lines)


## Nothing goes bad at a fire, but cooks fetch what has if the stores have little else.
func _to_cook_row(food: String) -> Dictionary:
	if _building.bad() == 0:
		return {"heading": "To cook", "text": food}
	return {
		"heading": "To cook", "picture": InventoryView.picture(B.Good.BAD), "tint": Widgets.WAX,
		"text": "%s, %d of them spoiled in the stores.\nMeals made of those can make people ill" % [food, _building.bad()],
		"info": func() -> void: spoilage_asked.emit(),
	}


## How many work there, out of how many there is work for just now.
func _staff_rows() -> Array[Dictionary]:
	var count := _sim.workers_at(_building.id).size()
	var wanted := Staff.wanted(_sim, _building)
	var why := "You have closed it" if _building.closed else "It is full, and that isn't enough" if count >= Staff.places(_building) and Staff.is_overrun(_sim, _building) else "Nothing to do here now" if wanted == 0 else RatingLook.why_so_few(_sim, _building) if count < wanted else "As many as it needs now"
	var rows: Array[Dictionary] = [{"heading": "Workers", "text": "%d of %d needed\n%s" % [count, wanted, why if why != "" else "More are on their way"]}]
	if _building.kind != Defs.SICK_HOUSE:
		var walks := Trails.sum_up(Trails.of(_sim, _building)["trips"], _building.kind)
		rows.append({"heading": "Walk", "text": Widgets.walks_text(walks), "tint": Widgets.AMBER if Widgets.is_long_walk(walks) else Widgets.INK})
	if _building.kind == Defs.WATCH_HOUSE:
		var month := Discipline.this_month(_sim)
		rows.append({
			"heading": "This month", "tint": Widgets.WAX if month.x > month.y else Widgets.INK,
			"text": "No thefts" if month.x == 0 else "%s, %d caught" % ["1 theft" if month.x == 1 else "%d thefts" % month.x, month.y],
		})
	return rows


func _workers_row() -> Dictionary:
	var ids := _sim.workers_at(_building.id)
	var takes_anyone := _building.workers_full() >= int(Defs.DEFS[Defs.LANDING]["workers"])
	var lines: Array[String] = [str(ids.size()) if takes_anyone else "%d of %d" % [ids.size(), Choosing.most_places(_building) if _sim.picks_work and _building.places == 0 else _building.places if _sim.picks_work else _building.workers_full()]]
	if ids.is_empty():
		lines = ["Nobody"]
	elif Tools.needed_at(_sim, _building) != B.Good.NONE:
		lines[0] += ", with %s each" % Widgets.tools(Tools.needed_at(_sim, _building), 1)
	var under_way := Crews.work_under_way(_sim, _building)
	for doing: String in under_way:
		if under_way[doing] > 0:
			lines.append("%d %s" % [under_way[doing], doing])
	var row := {"heading": "Workers", "text": "\n".join(lines)}
	if _sim.picks_work:  # Always two lines: how many, and why not more. Who does what is on the People page.
		var why := RatingLook.why_so_few(_sim, _building)
		if why == "":
			why = "You have closed it" if _building.closed else "There is room for more" if ids.size() < (_building.places if _building.places > 0 else Choosing.most_places(_building)) else "It has all it can take"
		row["text"] = "%s\n%s" % [lines[0], why]
	elif not _building.spent and not Burial.is_full(_building) and (not _building.is_field() or Crews.stage(_sim, _building) != Colony.Stage.DONE):
		row["button"] = "Choose workers"
		row["action"] = _open_workers
		row["dot"] = not _is_plan() and Crews.needs_people(_sim, _building)
	return row


## How good a place it is to work at, and whether the work there can't wait, where people choose their own.
func _rating_rows() -> Array[Dictionary]:
	if not _sim.picks_work or _building.dismantling or _building.is_ruin():
		return []
	var rows: Array[Dictionary] = []
	# On one line with the type, as it comes and goes. Everyone knows that cooking can't wait.
	var urgent := RatingLook.why_urgent(_sim, _building) if not _is_plan() and _building.job() != Defs.Job.COOK else ""
	var now := "" if urgent == "" else ". Urgent: %s" % (urgent.left(1).to_lower() + urgent.substr(1))
	if JobRating.is_rated(_building):
		rows.append({"heading": "Type", "text": "Work site" + now})
		rows.append(RatingLook.row(_sim, _building))
	elif Choosing.comes_first(_building):
		rows.append({"heading": "Type", "text": "Service" + now if now != "" else "Service. Staffed before any work site"})
	elif urgent != "":
		rows.append({"heading": "Urgent", "text": urgent})
	return rows


## The player only says whether people can come here, and how many.
func _show_staffing() -> void:
	staffing.visible = _sim.picks_work and _building.done and _building.takes_workers() and not _building.dismantling
	if not staffing.visible:
		_staffed.visible = false
		return
	var most := Choosing.most_places(_building)
	var places := mini(most, _building.places) if _building.places > 0 else most
	_open.text = "Open it" if _building.closed else "Close it"
	_places.text = "Room for %d" % places
	_staffed.visible = _has_places() and _has_tabs() and _tab == Tab.SETTINGS
	_fewer.disabled = places <= 1
	_more.disabled = places >= most


func _tree_rows() -> Array[Dictionary]:
	var trees := Farms.wooded(_sim, _building).size() if _building.is_farm() else 0
	if trees == 0 or _building.dismantling:
		return []
	return [{
		"heading": "Trees", "text": "%d. %s" % [trees, TREES[_building.clearing][0]], "button": TREES[_next_way()][1],
		"action": func() -> void: trees_chosen.emit(_building, _next_way()),
	}]


## What else could be done about the trees in a farm: the next of those that they know how to do.
func _next_way() -> int:
	var how := _building.clearing
	while true:
		how = (how + 1) % TREES.size()
		if how == Farms.Trees.LEAVE and Farms.clearing_problem(_sim, Farms.Trees.RING) == "":
			continue  # Ringing them is hardly any work, and gives something.
		if Farms.clearing_problem(_sim, how) == "":
			break
	return how


## What is to be sown next, with the way into the window for choosing it.
func _crop_rows() -> Array[Dictionary]:
	var crop := _building.crop
	var rows: Array[Dictionary] = []
	if _building.is_farm():
		rows.append({"heading": "Squares", "text": "%d%s" % [_building.land.size(), "" if not _building.done else ", all dug" if not Farms.wants_digging(_building) else ", %d dug" % Farms.dug(_building).size()]})
		rows.append_array(_tree_rows())
	if not _building.done:  # There is nothing to sow until it has been dug.
		rows.append({"heading": "Ground", "text": Widgets.sentence(Widgets.ground(crop))})
		return rows
	var next := {
		"heading": "Next", "text": "Nobody has said what to plant", "button": "Change seeds" if crop.planned else "Plant seeds",
		"dot": Crops.undecided(_sim).has(_building), "action": func() -> void: seeds_asked.emit(_building),
	}
	var pen := Hogs.in_farm(_sim, _building)
	if pen != null:
		next["text"] = "The hogs are in it, %s more" % Widgets.days(Hogs.days_for(_sim, pen, pen.rooted))
	elif crop.fallow:
		next["text"] = "Nothing, it rests" if crop.soil >= crop.natural else "It rests: %d of %d days" % [crop.rested, B.SOIL_RESTS]
	elif crop.planned:
		var left := Crops.days_left(_sim, crop.kind)
		next["text"] = "%s, %s" % [Widgets.CROPS[crop.kind], "to be sown within %s" % Widgets.days(left + 1) if left >= 0 else "from %s" % Calendar.day_text(Crops.next_season(_sim, crop.kind))]
		if _sim.seeds[crop.kind] == 0:
			next["text"] += ".\nThere is no seed"
			next["tint"] = Widgets.WAX
		next["picture"] = InventoryView.picture(InventoryView.CROP_PICTURES[crop.kind])
	elif not Crops.has_choice(_sim, _building):
		next["text"] = "Nothing can be planted now"
	var told := next.duplicate()  # Without the button, which is with the settings.
	for part: String in ["button", "action", "dot"]:
		told.erase(part)
	rows.append(told)
	rows.append(_setting(next))
	if crop.planned:
		rows.append({"heading": "Harvest", "text": "About %s of %s, %s after sowing" % [
			Widgets.barrels(Crops.expected(_building, crop.kind)), FOOD_NAMES.get(Crops.KINDS[crop.kind]["good"], "tobacco"), Widgets.days(Crops.KINDS[crop.kind]["days"]),
		]})
	rows.append({"heading": "Ground", "text": Widgets.sentence(Widgets.ground(crop))})
	return rows


func _add_staffing() -> void:
	staffing = HBoxContainer.new()
	staffing.add_theme_constant_override("separation", 8)
	_bar.add_child(staffing)
	_open = Widgets.button("Close it")
	_open.custom_minimum_size.x = OPEN_WIDTH
	_open.pressed.connect(func() -> void: ordered.emit({"type": "open_place", "id": _building.id, "on": _building.closed}))
	staffing.add_child(_open)
	_staffed = HBoxContainer.new()
	_staffed.add_theme_constant_override("separation", 8)
	_overview.add_child(_staffed)
	_fewer = Widgets.button("−")
	_places = Widgets.label()
	_places.custom_minimum_size.x = PLACES_WIDTH
	_places.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more = Widgets.button("+")
	for part: Control in [_fewer, _places, _more]:
		_staffed.add_child(part)
	_fewer.pressed.connect(_change_places.bind(-1))
	_more.pressed.connect(_change_places.bind(1))


func _change_places(by: int) -> void:
	var most := Choosing.most_places(_building)
	var now := mini(most, _building.places) if _building.places > 0 else most
	ordered.emit({"type": "set_places", "id": _building.id, "count": now + by})


func _trees_row(none: String, some: String) -> Dictionary:
	if _sim.picks_work:
		var near := Woodcutting.next_trees(_sim, _building, MANY_TREES).size()
		return {"heading": "Trees", "text": "None in reach" if near == 0 else "%s in reach. They cut the closest first" % (str(near) if near < MANY_TREES else "More than %d" % (MANY_TREES - 1))}
	var count := Woodcutting.marked_count(_sim, _building.id)
	return {"heading": "Trees", "text": none if count == 0 else some % count}


## The list opens with whoever is there already, or for what isn't started yet, whoever has been
## picked for it. Changes only count once the player confirms them.
func _open_workers() -> void:
	var workers := _workers()
	if _is_plan() and workers.is_empty():
		workers = Crews.suggest_workers(_sim, _building)
	_overview.visible = false
	_roster.open(_sim, _building, workers)
	workers_opened.emit()


# --- Laying it out -----------------------------------------------------------


func _make_overview() -> void:
	_tabs = Widgets.tabs(_overview, TABS, func(wanted: int) -> void:
		_tab = wanted as Tab
	)
	_tab_line = _tabs[Tab.OVERVIEW].get_parent()
	for tab: Tab in [Tab.SETTINGS, Tab.UPKEEP]:
		_tab_dots[tab] = Widgets.dot(_tabs[tab])
	_overview.add_child(upgrades)
	_add_buttons()
	_overview.add_child(asks)  # Under the buttons, which it would move as it comes and goes.
	_about = _paragraph()
	_overview.add_child(_about)
	var top := HBoxContainer.new()
	_overview.add_child(top)
	_status = Widgets.label()
	top.add_child(_status)
	_verdict_gap = Widgets.gap()
	top.add_child(_verdict_gap)
	_verdict = Widgets.label()
	top.add_child(_verdict)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 8)
	_overview.add_child(_page)
	_people = PeoplePage.new()
	_people.person_shown.connect(func(id: int) -> void: person_shown.emit(id))
	_overview.add_child(_people)
	_output = OutputPage.new()
	_overview.add_child(_output)
	_settings = RowGrid.new()
	_settings.wraps = true
	_overview.add_child(_settings)
	_upkeep = UpkeepPage.new()
	_upkeep.ordered.connect(func(command: Dictionary) -> void: ordered.emit(command))
	_overview.add_child(_upkeep)
	for i in Effectiveness.MOST:
		_reasons.append(_paragraph())
		_page.add_child(_reasons[i])
	_progress = ProgressBar.new()
	_page.add_child(_progress)

	_drawback = _paragraph()
	Widgets.tint(_drawback, Widgets.AMBER)
	_page.add_child(_drawback)
	_nearby = _paragraph()
	Widgets.tint(_nearby, Widgets.WAX)
	_page.add_child(_nearby)
	_rows = RowGrid.new()
	_rows.wraps = true
	_page.add_child(_rows)
	upgrades.ordered.connect(func(command: Dictionary) -> void: ordered.emit(command))
	_inventory = InventoryView.new()
	_page.add_child(_inventory)
	_problem = _paragraph()
	Widgets.tint(_problem, Widgets.WAX)
	_overview.add_child(_problem)


## What the player can do comes first, so that no change in what the window says moves a button.
func _add_buttons() -> void:
	_planning = HBoxContainer.new()
	_overview.add_child(_planning)
	_build = Widgets.button("Build here")
	_build.pressed.connect(func() -> void: plan_agreed.emit())
	_planning.add_child(_build)
	var move := Widgets.button("Move it")
	move.pressed.connect(func() -> void: plan_moved.emit())
	_planning.add_child(move)
	var drop := Widgets.button("Cancel")
	drop.pressed.connect(func() -> void: closed.emit())
	_planning.add_child(drop)

	_bar = HBoxContainer.new()
	_overview.add_child(_bar)
	_add_staffing()
	_bar_gap = Widgets.gap()
	_bar.add_child(_bar_gap)
	change = Widgets.button("Change the wall")
	change.pressed.connect(func() -> void: wall_changed.emit(_building if _building.kind == Defs.PALISADE else Palisade.wall_at(_sim, _building.cell)))
	_bar.add_child(change)
	_free = Widgets.button("Send everyone home")
	_free.tooltip_text = "Makes everyone who works here idle"
	_free.pressed.connect(func() -> void:
		ordered.emit({"type": "free_people", "people": _sim.workers_at(_building.id)})
	)
	_bar.add_child(_free)
	_stop = Widgets.button("Cancel construction")
	_stop.pressed.connect(func() -> void:
		ordered.emit({"type": "cancel_building", "id": _building.id})
	)
	_bar.add_child(_stop)
	_dismantle = Widgets.button("Dismantle")
	_dismantle.pressed.connect(func() -> void: dismantle_asked.emit(_building, _dismantling_text()))
	_bar.add_child(_dismantle)

	_asked = HFlowContainer.new()
	_asked.add_theme_constant_override("h_separation", 8)
	_asked.add_theme_constant_override("v_separation", 8)
	_overview.add_child(_asked)


## A label that wraps to the width of the window.
func _paragraph() -> Label:
	var made := Widgets.label()
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = WIDTH
	return made
