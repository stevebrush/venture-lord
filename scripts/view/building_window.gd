extends "res://scripts/view/float_window.gd"
## The window for one building, from when it is placed: how it is getting on, who works
## there and what is in it. Drag it by its title.

signal marking_started  ## The player wants to choose trees for this camp. See trees_window.gd.
signal workers_opened
## For a building that is only marked out: go ahead, or put it somewhere else.
signal plan_agreed
signal plan_moved
## The list of people has closed. `chosen` is false if they backed out.
signal workers_finished(workers: Array[int], chosen: bool)
## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)
## The player wants to change a palisade. See wall_tool.gd.
signal wall_changed(wall: Building)
signal spoilage_asked  ## The player wants to know why food goes bad.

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
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Mining := preload("res://scripts/sim/mining.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Health := preload("res://scripts/sim/health.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Roster := preload("res://scripts/view/roster.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Verdicts := preload("res://scripts/view/verdicts.gd")
const Water := preload("res://scripts/sim/water.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const SKILLED := {B.Skill.CARPENTER: "carpenters", B.Skill.WOODSMAN: "woodsmen", B.Skill.CHAPLAIN: "chaplains", B.Skill.BAKER: "bakers", B.Skill.COOPER: "coopers"}
const WIDTH := 440.0
const SPOILS_BADLY := 1.0 / 7  ## Barrels a day, from which it is worth a warning.
const HARDLY_ANY := 90  ## Days for one barrel, beyond which it isn't worth a number.
const SPREAD_TELLS := 120  ## Percent, before bad barrels are worth a word.
const RAIN_TELLS := 12  ## Days before there is anything to say about the rain.

var _sim: Colony
var _building: Building
var crew: Array[int] = []  ## Who would build it, while it is only marked out.
var problem := ""  ## Why it can't be started yet.

var _overview: VBoxContainer
var _status: Label
var _verdict: Label  ## How well it works, at the end of the same line.
var _verdict_gap: Control
var _reasons: Array[Label] = []  ## What would make it work better.
var _progress: ProgressBar
var _drawback: Label
var _rows: RowGrid
var _inventory: InventoryView
var _actions: HBoxContainer
var _stop: Button
var change: Button  ## For a palisade,
var fell: Button  ## and while it is going up.
var _free: Button
var _dismantle: Button
var _question: VBoxContainer  ## Whether to take it down, in place of the buttons.
var _question_text: Label
var _asking := false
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
	_asking = false
	show_overview()


## Opens on a building that isn't started yet, with the people picked for it.
func show_plan(sim: Colony, plan: Building, workers: Array[int]) -> void:
	show_building(sim, plan)
	crew = workers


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
	if _roster.visible:
		stay_on_screen()
		return
	_progress.visible = not _building.done and not _is_plan()
	_show_building_state()
	stay_on_screen()


func _well_text() -> String:
	return "Sweet, from a spring" if _building.sweet else "Good enough, but it may turn in hot weather"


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
		return Camp.sleeps_at(_sim, _sim.settler_by_id(id)) == _building.id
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
	if _building.is_damp_store():
		return "Marsh nearby: food would spoil %s as on dry ground." % _times_as_fast()
	if _building.kind == Defs.STOREHOUSE:
		return "Dry ground: food will keep as well here as anywhere."
	if _building.kind == Defs.OUTPOST:
		return "In the open: food would spoil %s as in a dry storehouse." % _times_as_fast()
	if _building.is_boggy_home():
		return "This is marsh: whoever lives here will fall sick more often."
	if _building.kind in [Defs.COOK_FIRE, Defs.KITCHEN, Defs.LUMBER_CAMP, Defs.HUNTING_CAMP, Defs.WATER_HOUSE, Defs.WATCHTOWER]:
		return Verdicts.of_spot(_building, Effectiveness.of_spot(_sim, _building))
	if _building.kind == Defs.WELL and not _building.sweet:
		return "Ordinary ground. The water may turn in hot weather, though not as badly as the shore's."
	if not _building.is_field():
		return ""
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
	_status.visible = doing != ""
	if doing != "":
		_status.text = Widgets.sentence(doing)
		var wanting := not _is_plan() and Widgets.is_wanting(_sim, _building)
		Widgets.tint(_status, Widgets.WAX if wanting else Widgets.INK)
	_show_verdict()
	_progress.value = floorf((1.0 - _building.progress() if _building.dismantling else _building.progress()) * 100.0)
	_drawback.text = _ground_text() if not _building.done and not _building.dismantling else ""
	_drawback.visible = _drawback.text != ""
	change.visible = Palisade.is_part(_building) and not _building.dismantling
	fell.visible = _building.kind == Defs.PALISADE and not _building.done and not _building.dismantling and Palisade.has_trees_to_mark(_sim, _building)
	_rows.show_rows(_plan_rows() if _is_plan() else _clearing_rows() if _building.dismantling else (_finished_rows() if _building.done else _site_rows()))
	_planning.visible = _is_plan()
	_problem.visible = _is_plan() and problem != ""
	_problem.text = problem
	_build.disabled = problem != ""
	_inventory.visible = (_building.is_food_store() or _building.done and _building.job() == Defs.Job.COOK) and not _is_plan()
	if _inventory.visible:
		_inventory.show_stock(_building)
	_stop.visible = not _building.done and not _is_plan() and not _building.dismantling
	_free.visible = not _sim.workers_at(_building.id).is_empty()
	var why_not := Dismantling.problem(_building)
	_dismantle.visible = _building.done and _building.kind not in [Defs.LANDING, Defs.BULWARK]
	_dismantle.disabled = why_not != ""
	_dismantle.tooltip_text = why_not
	_asking = _asking and why_not == ""
	_question.visible = _asking
	_actions.visible = not _asking
	if _asking:
		_question_text.text = _dismantling_text()


## How well it works, and what would make it work better.
func _show_verdict() -> void:
	var found := Effectiveness.of(_sim, _building)
	_verdict.text = Verdicts.NAMES[found["verdict"]]
	_verdict.visible = _verdict.text != ""
	_verdict_gap.visible = _status.visible
	Widgets.tint(_verdict, Verdicts.COLORS[found["verdict"]])
	var reasons: Array[Dictionary] = found["reasons"]
	for i in _reasons.size():
		_reasons[i].visible = i < reasons.size()
		if _reasons[i].visible:
			_reasons[i].text = Verdicts.text(_building, reasons[i])


## What it would take, and what the place is like. Nothing is spent until the player agrees.
func _plan_rows() -> Array[Dictionary]:
	var def := _building.def()
	var count := crew.size()
	var row := {"heading": "Workers", "text": "%s chosen" % Widgets.people(count) if count > 0 else "Nobody chosen", "button": "Choose workers", "action": _open_workers}
	var rows: Array[Dictionary] = [row]
	if int(def["timber"]) > 0:
		rows.append({"heading": "Lumber", "text": "%d, of the %d you have to spare" % [def["timber"], maxi(0, Construction.lumber_to_spare(_sim))]})
	var days := Construction.days_to_build(_sim, _building, crew)
	if days >= 0:
		rows.append({"heading": "Time", "text": Widgets.sentence(Widgets.about(days)) + (", plus carrying the lumber" if int(def["timber"]) > 0 else "")})
	rows.append_array(_place_rows())
	if Patience.breaks_word(_sim, _building.kind, _building.cell):
		rows.append({"heading": "Your word", "text": "You told the %s that you\nwouldn't build this. They will see it" % _sim.neighbors.people()["name"]})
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


## What a hunter's camp has to hunt.
func _game_rows() -> Array[Dictionary]:
	return [
		{"heading": "Deer", "text": "About %d within reach. Felling trees near them,\nor building there, drives them off" % (Hunting.deer_near(_sim, _building) / B.DEER)},
		{"heading": "Wildfowl", "text": Widgets.sentence(Widgets.fowl_state(_building.wet))},
	]


## What a field or a cooking place would have to do with where it stands.
func _place_rows() -> Array[Dictionary]:
	if _building.is_field():
		return [
			{"heading": "Planting", "text": _planting_text()},
			{"heading": "Harvest", "text": "About %s, in a good year" % Widgets.barrels(B.FIELD_HARVEST * _building.crop.soil / 100)},
		]
	if _building.kind == Defs.PALISADE:
		return WarWords.wall_rows(_sim, _building)
	if _building.kind in [Defs.COOK_FIRE, Defs.KITCHEN]:
		return [{"heading": "Water", "text": _source_text()}]
	if _building.kind == Defs.WATER_HOUSE:
		return _carrying_rows()
	if _building.kind == Defs.WATCHTOWER:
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
	var rows: Array[Dictionary] = [_workers_row()]
	if _building.kind == Defs.LUMBER_CAMP:
		rows.append(_trees_row(Woodcutting.marked_count(_sim, _building.id), "None chosen yet", "%d to cut"))
	if int(def["timber"]) > 0:
		var timber := "%d of %d loads here" % [_building.delivered, def["timber"]]
		var coming := _sim.on_the_way(_building, B.Good.TIMBER)
		if coming > 0:
			timber += "\n%d on the way" % coming
		if _building.timber_unused() > 0:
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
	rows.append_array(_place_rows())
	return rows


func _finished_rows() -> Array[Dictionary]:
	var def := _building.def()
	var rows: Array[Dictionary] = []
	if _building.emptying:
		rows.append(_emptying_row())
	elif _building.job() == Defs.Job.MOVE:
		rows.append(_moving_row())
	elif _building.takes_workers():
		rows.append(_workers_row())
	if _building.kind == Defs.LUMBER_CAMP:
		rows.append(_trees_row(Woodcutting.marked_count(_sim, _building.id), "None left to cut", "%d to cut"))
	if _building.kind == Defs.LUMBER_CAMP or _building.amount(B.Good.TIMBER) > 0 and _building.keeps(B.Good.TIMBER):
		var lumber := "%d loads" % _building.amount(B.Good.TIMBER)
		if _building.kind == Defs.LUMBER_CAMP and Woodcutting.trees_off(_sim, _building) > 0.0 and not _sim.workers_at(_building.id).is_empty():
			lumber += "\nAbout %d more a week" % Woodcutting.loads_a_week(_sim, _building, Woodcutting.trees_off(_sim, _building))
		rows.append({"heading": "Lumber", "text": lumber})
	if _building.job() == Defs.Job.FARM:
		rows.append_array(_field_rows())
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
				rows.append({"heading": "Catch", "text": "Up to %s a week\n%s waiting to be carried" % [
					Widgets.barrels(Fishing.a_week(_sim, count)), Widgets.barrels(_building.amount(B.Good.CATCH))
				]})
				rows.append({"heading": "Fish", "text": "%s\n%s" % [
					Widgets.sentence(Widgets.spot_state(_sim, Fishing.fish_left(_sim, _building))), _fishing_advice(count)
				]})
			Defs.Job.HUNT:
				var hunters := _sim.workers_at(_building.id).size()
				rows.append({"heading": "Catch", "text": "Up to %s a week\n%s waiting to be carried" % [
					Widgets.barrels(Hunting.a_week(_sim, _building, hunters)), Widgets.barrels(_building.amount(B.Good.CATCH))
				]})
				rows.append_array(_game_rows())
			Defs.Job.SMOKE:
				rows.append_array(_smoking_rows())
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
	if _building.kind == Defs.WELL:
		rows.append({"heading": "Water", "text": _well_text()})
	if _building.kind in [Defs.CHAPEL, Defs.SAIL_CHURCH]:
		var how := "Grief and sickness are a little easier to bear near it.\nIf someone read the prayers it would help more, a chaplain most"
		if _building.kind == Defs.SAIL_CHURCH and Worship.is_read(_sim, _building):
			how = "Grief and sickness are a little easier to bear near it.\nThe proper church that comes later, a chapel, would do about twice as much"
		elif Worship.read_by_chaplain(_sim, _building):
			how = "Grief and sickness are far easier to bear near it"
		elif Worship.is_read(_sim, _building):
			how = "Grief and sickness are easier to bear near it, and\nwould be more so with a chaplain here"
		rows.append({"heading": "Prayers", "text": "%s\n%s" % [Widgets.prayers_text(_sim, _building), how]})
	if int(def["homes"]) > 0:
		var living := _sim.settlers.filter(func(each: Settler) -> bool: return each.home == _building.id).size()
		rows.append({"heading": "Houses", "text": "%d of the %d people it has room for" % [living, def["homes"]]})
	if def.has("hearth"):
		rows.append({"heading": "Fire", "text": _hearth_text()})
	if _building.boarding or _building.boarded or Clapboard.may_board(_sim, _building):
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


## Clapboard on the walls of a bunkhouse, once people have thought of it.
func _walls_row() -> Dictionary:
	var id := _building.id
	if _building.boarded:
		return {"heading": "Walls", "text": "Clapboard, which keeps the warmth in"}
	if _building.boarding:
		return {
			"heading": "Walls", "text": "%d%% boarded" % (_building.making * 100 / B.WALL_TICKS), "button": "Stop",
			"action": func() -> void: ordered.emit({"type": "board_walls", "id": id, "on": false}),
		}
	var row := {"heading": "Walls", "text": "Mud, and drafty. %d loads of clapboard would\ncover them, and you have %d" % [B.WALL_BOARDS, _sim.clapboard]}
	if Clapboard.walls_problem(_sim, _building) == "":
		row["button"] = "Board the walls"
		row["action"] = func() -> void: ordered.emit({"type": "board_walls", "id": id, "on": true})
	return row


## The wood people have at home, how long it will last, and what they burn.
func _hearth_text() -> String:
	var a_winter := 0
	for month: int in [11, 12, 1, 2, 3]:
		a_winter += B.HEARTH[month - 1] * Calendar.MONTH_DAYS[month - 1]
	a_winter = a_winter * int(_building.def()["hearth"]) / 10000
	if _building.boarded:
		a_winter = a_winter * B.BOARDED_BURNS / 100
	if not Winter.is_season(_sim):
		return "Burns about %d loads of lumber a winter" % a_winter
	var here := "%d loads of wood here" % _building.amount(B.Good.TIMBER)
	if _building.is_cold:
		return "Out, with no wood to burn" if _building.amount(B.Good.TIMBER) == 0 else "%s, to be lit tonight" % here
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
	if waiting > 0 and not _building.emptying and _building.kind != Defs.OUTPOST:
		row["text"] += "\n%s more at the landing place" % Widgets.barrels(waiting)
	if taken > 0 and not _building.emptying and _building.kind != Defs.OUTPOST:
		row["button"] = "Move everything out"
		row["action"] = _move_goods
	return row


## How the corn is doing, and what it is likely to come to.
func _field_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var crop := _building.crop
	match crop.state:
		Crop.State.NONE:
			if crop.last >= 0:
				rows.append({"heading": "Last harvest", "text": Widgets.barrels(crop.last)})
			if Farming.can_plant(_sim):
				rows.append({"heading": "Planting", "text": _planting_text()})
		Crop.State.SOWING:
			rows.append({"heading": "Planting", "text": "%d%% done" % (_building.making * 100 / B.SOW_TICKS)})
		Crop.State.GROWING:
			var rain := "Too soon to tell"
			if crop.days >= RAIN_TELLS:
				rain = Widgets.sentence(Widgets.rainfall(crop.rain()))
			rows.append({"heading": "Weeds", "text": Widgets.sentence(Widgets.weeds(crop.care()))})
			rows.append({"heading": "Rain", "text": rain})
			rows.append({"heading": "Ground", "text": Widgets.sentence(Widgets.soil(crop.soil))})
			rows.append({"heading": "Harvest", "text": "About %s,\nwith the people here now" % (
				Widgets.barrels(Farming.harvest_forecast(_sim, _building))
			)})
		Crop.State.RIPE:
			rows.append({"heading": "Harvest", "text": "%d of %s still to pick" % [
				crop.left, Widgets.barrels(crop.size)
			]})
			rows.append({"heading": "Frost", "text": "In %s. It kills what is left" % (
				Widgets.days(Calendar.days_until(_sim.day(), B.FROST))
			)})
	if _building.amount(B.Good.CORN) > 0:
		rows.append({"heading": "Here", "text": "%s of corn" % Widgets.barrels(_building.amount(B.Good.CORN))})
	if _building.amount(B.Good.SEED) > 0:
		rows.append({"heading": "Seed corn", "text": "%s, ready to plant" % Widgets.barrels(_building.amount(B.Good.SEED))})
	return rows


## What taking it down would give and cost.
func _dismantling_text() -> String:
	var lines: Array[String] = []
	var lumber := Dismantling.lumber_back(_building)
	if lumber > 0:
		var of := "" if _building.kind == Defs.PALISADE else " of the %d" % _building.def()["timber"]
		lines.append("The people here, and some who are idle, would take it down and carry off %d%s lumber it is built of." % [lumber, of] if of != "" else "The people here, and some who are idle, would take all of it down, and carry off %d loads of lumber." % lumber)
	else:
		lines.append("The people here, and some who are idle, would take it down.")
	var claims := Claims.of(_sim)
	if _building.kind == Defs.LUMBER_CAMP and _building.amount(B.Good.TIMBER) > 0:
		lines.append("All %d loads kept here would go to the %s. None are lost." % [
			_building.amount(B.Good.TIMBER), Dismantling.place_for(_sim, _building, B.Good.TIMBER, claims).title().to_lower()
		])
	if _building.kind == Defs.CLAPBOARD_YARD and _sim.clapboard > 0:
		lines.append("The clapboard already split is kept.")
	if _building.kind in [Defs.STOREHOUSE, Defs.OUTPOST] and _building.slots_taken() > 0:
		lines.append("Everything in it would be carried to the %s first." % Dismantling.place_for(_sim, _building, B.Good.FOOD, claims).title().to_lower())
	if _building.is_field():
		if _building.crop.state != Crop.State.NONE:
			lines = ["The corn here would be lost, and its seed with it."]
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
	if able > 0 and Hauling.left_to_fetch(_sim, _building) > 0:
		row["button"] = "Send %d more" % able
		row["action"] = _move_goods
	return row


## The landing place, or an outpost: what could be moved, and the people to do it.
func _moving_row() -> Dictionary:
	if not _sim.workers_at(_building.id).is_empty():
		return _carriers_row()
	var count := Hauling.to_move(_sim, _building)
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
		"heading": "Spoiled", "text": "%s%s" % [Widgets.barrels(bad), ", kept as there is so little food" if Food.days_of_food(_sim) < B.KEEPS_BAD_BELOW else ""], "button": "Remove spoiled food",
		"action": func() -> void: ordered.emit({"type": "clear_bad", "id": _building.id}),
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
			return "More than anyone could ever catch"
		Fishing.Season.NONE:
			return ""
	if count > Fishing.steady(_sim):
		return "They will run out in time, and then come back.\nWith %s here, they never would" % Widgets.people(Fishing.steady(_sim))
	return "So few people will never fish it out"


func _rats_text() -> String:
	var text := "About %d, eating %s" % [_building.rats, Widgets.weekly(Rats.weekly(_sim, _building))]
	var most := Rats.most(_building)
	if most > _building.rats + B.RATS_COME:
		return text + "\nWith so much food here, there will be %d" % most
	return text + "\nThe less is kept in one place, the fewer they are"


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


func _workers_row() -> Dictionary:
	var ids := _sim.workers_at(_building.id)
	var takes_anyone := _building.workers_full() >= int(Defs.DEFS[Defs.LANDING]["workers"])
	var lines: Array[String] = [str(ids.size()) if takes_anyone else "%d of %d" % [ids.size(), _building.workers_full()]]
	if ids.is_empty():
		lines = ["Nobody"]
	elif Tools.needed_at(_building) != B.Good.NONE:
		lines[0] += ", with %s each" % Widgets.tools(Tools.needed_at(_building), 1)
	var under_way := Crews.work_under_way(_sim, _building)
	for doing: String in under_way:
		if under_way[doing] > 0:
			lines.append("%d %s" % [under_way[doing], doing])
	var row := {"heading": "Workers", "text": "\n".join(lines)}
	if not _building.spent and not Burial.is_full(_building) and (not _building.is_field() or Crews.stage(_sim, _building) != Colony.Stage.DONE):
		row["button"] = "Choose workers"
		row["action"] = _open_workers
		row["dot"] = not _is_plan() and Crews.needs_people(_sim, _building)
	return row


func _trees_row(count: int, none: String, some: String) -> Dictionary:
	var row := {"heading": "Trees", "text": none if count == 0 else some % count}
	row["button"] = "Choose trees"
	row["action"] = func() -> void: marking_started.emit()
	return row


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
	var top := HBoxContainer.new()
	_overview.add_child(top)
	_status = Widgets.label()
	top.add_child(_status)
	_verdict_gap = Widgets.gap()
	top.add_child(_verdict_gap)
	_verdict = Widgets.label()
	top.add_child(_verdict)
	for i in Effectiveness.MOST:
		_reasons.append(_paragraph())
		_overview.add_child(_reasons[i])
	_progress = ProgressBar.new()
	_overview.add_child(_progress)

	_drawback = _paragraph()
	Widgets.tint(_drawback, Widgets.AMBER)
	_overview.add_child(_drawback)
	_rows = RowGrid.new()
	_overview.add_child(_rows)
	_inventory = InventoryView.new()
	_overview.add_child(_inventory)
	_problem = _paragraph()
	Widgets.tint(_problem, Widgets.WAX)
	_overview.add_child(_problem)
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

	_actions = HBoxContainer.new()
	_overview.add_child(_actions)
	change = Widgets.button("Change the wall")
	change.pressed.connect(func() -> void: wall_changed.emit(_building if _building.kind == Defs.PALISADE else Palisade.wall_at(_sim, _building.cell)))
	_actions.add_child(change)
	fell = Widgets.button("Fell the trees")
	fell.tooltip_text = "Has the closest lumber camp fell those in its way"
	fell.pressed.connect(func() -> void: ordered.emit({"type": "clear_for_palisade", "id": _building.id}))
	_actions.add_child(fell)
	_free = Widgets.button("Send everyone home")
	_free.tooltip_text = "Makes everyone who works here idle"
	_free.pressed.connect(func() -> void:
		ordered.emit({"type": "free_people", "people": _sim.workers_at(_building.id)})
	)
	_actions.add_child(_free)
	_stop = Widgets.button("Cancel construction")
	_stop.pressed.connect(func() -> void:
		ordered.emit({"type": "cancel_building", "id": _building.id})
	)
	_actions.add_child(_stop)
	_dismantle = Widgets.button("Dismantle")
	_dismantle.pressed.connect(func() -> void: _asking = true)
	_actions.add_child(_dismantle)

	_question = VBoxContainer.new()
	_question.add_theme_constant_override("separation", 8)
	_overview.add_child(_question)
	_question_text = _paragraph()
	_question.add_child(_question_text)
	var answers := HBoxContainer.new()
	_question.add_child(answers)
	var yes := Widgets.button("Take it down")
	yes.pressed.connect(func() -> void: ordered.emit({"type": "dismantle", "id": _building.id}))
	answers.add_child(yes)
	var no := Widgets.button("Keep it")
	no.pressed.connect(func() -> void: _asking = false)
	answers.add_child(no)


## A label that wraps to the width of the window.
func _paragraph() -> Label:
	var made := Widgets.label()
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = WIDTH
	return made
