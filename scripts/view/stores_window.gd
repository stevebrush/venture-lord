extends "res://scripts/view/float_window.gd"
## What the colony has: its goods, and everything it has built. Click a building
## to go to it.

signal building_chosen(id: int)

enum Tab { GOODS, BUILDINGS }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Households := preload("res://scripts/sim/households.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Verdicts := preload("res://scripts/view/verdicts.gd")
const Winter := preload("res://scripts/sim/winter.gd")

const TABS := {Tab.GOODS: "Goods", Tab.BUILDINGS: "Buildings"}
const WIDTH := 560.0
const JUDGE_EVERY := 500  ## Milliseconds.
const LONGEST := 372.0  ## How tall the list is before it scrolls.

var buildings: Dictionary[int, Dictionary] = {}  ## Building id to its row.

var _tab := Tab.GOODS
var _judged_at := -JUDGE_EVERY
var _tabs: Dictionary[int, Button] = {}
var _goods: RowGrid
var _scroll: ScrollContainer
var _list: VBoxContainer


func _init() -> void:
	super(false, Vector2(SIDE, TOP))
	_title.text = "Stores"
	_tabs = Widgets.tabs(body, TABS, func(tab: int) -> void: _tab = tab as Tab)
	_goods = RowGrid.new()
	_goods.custom_minimum_size.x = WIDTH
	body.add_child(_goods)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size.x = WIDTH
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	_scroll.add_child(_list)
	fit(_scroll, _list, LONGEST)


func _turn_to_first_tab() -> void:
	_tab = Tab.GOODS


func refresh(sim: Colony) -> void:
	if not visible:
		return
	stay_on_screen()
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
	_goods.visible = _tab != Tab.BUILDINGS
	_scroll.visible = _tab == Tab.BUILDINGS
	if _tab == Tab.GOODS:
		_goods.show_rows(_goods_rows(sim))
	else:
		_show_buildings(sim)


func _goods_rows(sim: Colony) -> Array[Dictionary]:
	var spare := maxi(0, Construction.lumber_to_spare(sim))
	var set_aside := 0
	for site in sim.buildings:
		set_aside += 0 if site.done else site.timber_missing()
	var lumber := "%d loads to spare" % spare
	if set_aside > 0:
		lumber += "\n%d more set aside for building" % set_aside
	var to_burn := Winter.until_spring(sim)
	if to_burn > 0:
		lumber += "\nHomes will burn about %d more this winter" % to_burn
	if sim.clapboard > 0:
		lumber += "\n%d loads of clapboard, split and stacked" % sim.clapboard
	var food := "%s, enough for %s" % [
		Widgets.barrels(sim.total_food()), Widgets.days(int(Food.days_of_food(sim)))
	]
	if sim.total_food() > 0:
		food += "\n%s" % Widgets.whereabouts(sim, B.FRESH, sim.total_food())
	var beach := sim.buildings[0].fresh()
	if beach > 0:
		food += "\nWhat is at the landing place is spoiling"
	var rows: Array[Dictionary] = [
		{"heading": "Lumber", "text": lumber},
		{"heading": "Food", "text": food},
	]
	if Staff.all(sim) > 0:
		rows.append({"heading": "Pay", "text": "%s a week, for those you have hired" % Widgets.barrels(Staff.all(sim))})
	if sim.picks_work:  # One number for all that is lost. Each store says why.
		rows.append({"heading": "Loses", "text": Widgets.sentence(Widgets.weekly(roundi(Food.lost_a_week(sim) * 10.0)))})
	var bad := 0 if sim.picks_work else sim.total_bad()
	if bad > 0:
		rows.append({"heading": "Gone bad", "text": "%s\n%s\nIt makes people ill, and turns the barrels beside it" % [Widgets.barrels(bad), Widgets.whereabouts(sim, B.ROTTEN.values(), bad)]})
	var catch := sim.total_stored(B.Good.CATCH)
	if catch > 0 and not sim.picks_work:
		rows.append({"heading": "Fresh catch", "text": "%s of the food is fresh fish and meat,\nwhich goes bad in days unless it is smoked" % Widgets.barrels(catch)})
	var eaten := 0
	for building in sim.buildings:
		eaten += Rats.weekly(sim, building)
	if eaten > 0 and not sim.picks_work:
		rows.append({"heading": "Rats", "text": "They eat %s" % Widgets.weekly(eaten)})
	var corn := sim.total_stored(B.Good.CORN)
	if corn > 0 and not sim.picks_work:
		rows.append({"heading": "Corn", "text": "%s of the food is corn" % Widgets.barrels(corn)})
	var lofts := Households.in_lofts(sim)
	if lofts > 0:
		rows.append({"heading": "Lofts", "text": "%s more in people's own houses" % Widgets.barrels(lofts)})
	if not sim.picks_work:
		rows.append({"heading": "Meals", "text": "%d cooked and ready" % Food.meals_ready(sim)})
	if sim.picks_work:
		var kept: Array[String] = []
		for kind: int in Widgets.CROPS:
			if sim.seeds[kind] > 0:
				kept.append("%s, %d" % [Widgets.CROPS[kind], sim.seeds[kind]])
		rows.append({"heading": "Seed", "text": "None" if kept.is_empty() else "Enough fields of each:\n%s" % "\n".join(kept)})
		if sim.casks > 0:
			rows.append({"heading": "Ale", "text": "%s from England, for a public house" % Widgets.casks(sim.casks)})
	var seed := sim.total_stored(B.Good.SEED)
	if not sim.picks_work and (seed > 0 or sim.seed_bought > 0):
		rows.append({"heading": "Seed corn", "text": "%s\nPlant from %s to %s" % [
			Widgets.barrels(seed), Calendar.day_text(B.PLANT_FROM), Calendar.day_text(B.PLANT_BY)
		]})
	if sim.picks_work:
		rows.append({"heading": "Copper", "text": "%d pieces" % sim.copper})
		if sim.tar > 0:
			rows.append({"heading": "Tar", "text": Widgets.tar_text(sim)})
		if sim.leaf > 0:
			rows.append({"heading": "Tobacco", "text": Widgets.leaf_text(sim)})
		if sim.cargoes > 0:
			rows.append({"heading": "Sent home", "text": Widgets.cargoes(sim.cargoes)})
		return rows
	rows.append({"heading": "Axes", "text": "%d, of which %d to spare\nOne for each person at a lumber camp" % [
		Tools.total(sim, B.Good.AXE), Tools.spare(sim, B.Good.AXE)
	]})
	rows.append({"heading": "Fish hooks", "text": "%d sets, of which %d to spare\nOne for each person at a seine landing" % [
		Tools.total(sim, B.Good.HOOKS), Tools.spare(sim, B.Good.HOOKS)
	]})
	rows.append({"heading": "Fowling pieces", "text": "%d, of which %d to spare\nOne for each hunter" % [
		Tools.total(sim, B.Good.MUSKET), Tools.spare(sim, B.Good.MUSKET)
	]})
	rows.append({"heading": "Copper", "text": "%d pieces" % sim.copper})
	return rows


func _show_buildings(sim: Colony) -> void:
	for id: int in buildings.keys():
		if sim.building_by_id(id) == null:
			buildings[id]["button"].queue_free()
			buildings.erase(id)
	var is_time := Time.get_ticks_msec() - _judged_at >= JUDGE_EVERY
	if is_time:
		_judged_at = Time.get_ticks_msec()
	for building in sim.buildings:
		is_time = is_time or not buildings.has(building.id)
		if not buildings.has(building.id):
			buildings[building.id] = Widgets.place_row(_list, func() -> void: building_chosen.emit(building.id))
		Widgets.fill_place_row(buildings[building.id], sim, building, _state(sim, building))
		if is_time:  # It takes some working out.
			var verdict: Effectiveness.Verdict = Effectiveness.of(sim, building)["verdict"]
			buildings[building.id]["verdict"].text = Verdicts.NAMES[verdict]
			Widgets.tint(buildings[building.id]["verdict"], Verdicts.COLORS[verdict])


## How a place is getting on, with something to say even if nobody works there.
func _state(sim: Colony, building: Building) -> String:
	if building.done and building.kind in [Defs.STOREHOUSE, Defs.OUTPOST] and not building.emptying:
		return "%d of %d slots%s" % [building.slots_taken(), building.def()["slots"], _bad_text(building)]
	if building.done and building.spent:
		if building.kind == Defs.FISHING_STAGE and Fishing.season(sim) == Fishing.Season.NONE:
			return "No fish at this time of year"
		return "Fished out, for now" if building.kind == Defs.FISHING_STAGE else "Nothing to hunt, for now"
	if Staff.is_place(sim, building):
		return "%d of %d hired" % [sim.workers_at(building.id).size(), Staff.places(building)]
	if building.done and building.kind == Defs.WATCH_HOUSE:
		return "%d on watch, %d thieves caught" % [sim.workers_at(building.id).size(), sim.thieves_caught]
	if building.done and building.kind == Defs.WATER_HOUSE:
		return "%s, %d of %d barrels" % [Widgets.doing(sim, building), building.amount(B.Good.WATER), B.WATER_HOUSE_HOLDS]
	if building.done and building.kind == Defs.COOPERAGE and Coopering.wants_staves(sim):
		return "%s, %d of %d bundles" % [Widgets.doing(sim, building), sim.staves, B.ORDER_STAVES]
	if building.done and building.kind == Defs.CLAPBOARD_YARD:
		return "%s, %d loads ready" % [Widgets.doing(sim, building), sim.clapboard]
	if building.done and building.kind == Defs.GRAVEYARD:
		return "%d buried, %s" % [building.graves, Widgets.graves_left(building)]
	if building.done and building.kind in [Defs.CHAPEL, Defs.SAIL_CHURCH]:
		return Widgets.prayers_text(sim, building)
	if building.done and building.kind in [Defs.BUNKHOUSE, Defs.HUT, Defs.HOUSE] and not building.boarding:
		var living := sim.settlers.filter(func(each: Object) -> bool: return each.home == building.id).size()
		return "%d of %d living here" % [living, building.def()["homes"]]
	var doing := Widgets.doing(sim, building)
	if doing == "" and building.kind == Defs.LANDING:
		return "%d barrels of food%s" % [building.food(), _bad_text(building)]
	return doing if building.done or building.dismantling or building.ruined else "%s, %d%% done" % [doing, int(building.progress() * 100.0)]


func _bad_text(building: Building) -> String:
	var bad := building.bad()
	return ", %d bad" % bad if bad > 0 else ""
