extends "res://scripts/view/float_window.gd"
## The window for one building. While it is being planned, it lists what the
## building takes and what the player has chosen for it, and it can be started once
## they have chosen enough. Later it shows how the building is getting on. Drag
## it by its title.

signal build_pressed
## The player wants to choose trees for this camp, to drop all those chosen, or
## has finished choosing.
signal marking_started
signal trees_reset
signal marking_done
signal workers_opened
## The list of people has closed. `chosen` is false if they backed out.
signal workers_finished(workers: Array[int], chosen: bool)
## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)

const Hunting := preload("res://scripts/sim/hunting.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Plan := preload("res://scripts/view/plan.gd")
const Roster := preload("res://scripts/view/roster.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Water := preload("res://scripts/sim/water.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")

const SKILLED := {B.Skill.CARPENTER: "carpenters", B.Skill.WOODSMAN: "woodsmen", B.Skill.CHAPLAIN: "chaplains"}
const WIDTH := 440.0
const FAR_FOR_WATER := 12.0  ## Tiles.
const SPREAD_TELLS := 120  ## Percent, before bad barrels are worth a word.
const RAIN_TELLS := 12  ## Days before there is anything to say about the rain.

var _sim: Colony
var _building: Building
var _plan: Plan  ## Null once the building is in the colony.

var _overview: VBoxContainer
var _about: Label
var _status: Label
var _progress: ProgressBar
var _requirements: VBoxContainer
var _needs: RowGrid
var _drawback: Label
var _rows: RowGrid
var _inventory: InventoryView
var _marking: HBoxContainer
var _reset: Button
var _cost: Label
var _problem: Label
var _actions: HBoxContainer
var _build: Button
var _cancel: Button
var _stop: Button
var _free: Button
var _dismantle: Button
var _question: VBoxContainer  ## Whether to take it down, in place of the buttons.
var _question_text: Label
var _asking := false
var _note: Label
var _roster: Roster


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


func show_plan(sim: Colony, plan: Plan) -> void:
	_show(sim, plan.building, plan)


func show_building(sim: Colony, building: Building) -> void:
	_show(sim, building, null)


func is_choosing_workers() -> bool:
	return _roster.visible


## Goes back from the list of people, as if the player had.
func close_workers() -> void:
	_roster.close()


## Puts the list of people away without a word.
func show_overview() -> void:
	_roster.visible = false
	_overview.visible = true


## Brings everything up to date. `marking` is whether the player is choosing
## trees on the map.
func refresh(marking: bool) -> void:
	if _building == null:
		return
	_title.text = _building.title()
	if _roster.visible:
		stay_on_screen()
		return
	var is_camp := _building.kind == Defs.LUMBER_CAMP
	_marking.visible = marking and is_camp

	_about.visible = _plan != null
	_requirements.visible = _plan != null
	_build.visible = _plan != null
	_cancel.visible = _plan != null
	_note.visible = _plan != null
	_progress.visible = _plan == null and not _building.done
	if _plan != null:
		_question.visible = false
		_actions.visible = true
		_dismantle.visible = false
		_inventory.visible = false
		_show_plan_state()
	else:
		_show_building_state()
	stay_on_screen()


func _show(sim: Colony, building: Building, plan: Plan) -> void:
	_sim = sim
	_building = building
	_plan = plan
	_asking = false
	show_overview()


# --- Before it is built ------------------------------------------------------


func _show_plan_state() -> void:
	_about.text = _about_text()
	_status.visible = false
	_stop.visible = false
	_free.visible = false
	_needs.show_rows(_needs_rows())
	_drawback.text = _drawback_text()
	_drawback.visible = _drawback.text != ""
	_rows.show_rows(_choice_rows())
	_cost.text = _cost_text()
	_cost.visible = _cost.text != ""
	var problem := Construction.start_problem(_sim, _building, _plan.workers, _plan.trees)
	_problem.visible = problem != ""
	_problem.text = problem
	_build.text = "Start digging" if _building.is_field() else "Start building"
	_build.disabled = problem != ""


func _about_text() -> String:
	var def := _building.def()
	match _building.kind:
		Defs.LUMBER_CAMP:
			return "Its people fell the trees you choose and stack the lumber here."
		Defs.COOK_FIRE:
			return "Cooks turn provisions into meals, and people come when they are hungry. They can eat straight from the barrels instead, but cooked food goes a good deal further."
		Defs.FISHING_STAGE:
			return "%d people catch about %s a week, and take it to a storehouse or the landing place. They will empty this spot in time. The fish come back if they are left alone." % [
				def["workers"], Widgets.barrels(_weekly_catch(def["workers"]))
			]
		Defs.WATCH_HOUSE:
			return "Its watch take muskets and walk round the stores within %d paces. Hungry, unhappy people may steal food, from the landing place most of all. They are far less likely to try where the watch goes, and most who do are caught and whipped, which puts the rest off for a while, though the one whipped holds it against you." % int(B.WATCH_REACH)
		Defs.HUNTING_CAMP:
			var near := Hunting.deer_near(_sim, _building) / B.DEER
			return "Its hunters each take a musket into the woods within %d paces, where the deer are thickest, and bring in a barrel of venison for each deer. It keeps no better than anything else in the open. There are %s about here now; the more there are, the sooner they get one. They come back each June, and keep away from buildings." % [
				int(B.HUNT_REACH), "no deer" if near == 0 else ("a deer" if near == 1 else "%d deer" % near)
			]
		Defs.FIELD:
			return "Corn is planted by %s, hoed all summer, and picked after %d days. How much it gives depends on the soil, the hoeing and the rain." % [
				Calendar.day_text(B.PLANT_BY), B.GROW_DAYS
			]
		Defs.STOREHOUSE:
			return "It has %d slots, one for each barrel or tool. Food spoils fast on the beach and slowly in here. People come here for an axe or fish hooks before they start work." % def["slots"]
		Defs.WELL:
			return "Cooks fetch water for every meal. Bad water makes people sick, and the shore is at its worst in high summer."
		Defs.BUNKHOUSE:
			return "Bunks for %d men, and little else. When one falls sick, those who sleep beside him may catch it." % def["homes"]
		Defs.CHAPEL:
			return "Within %d paces of it, grief, mourning and sickness weigh less on people, and less still while the chaplain is free to serve it. Once it stands, the Sabbath can be kept, from the desk." % int(B.CHAPEL_REACH)
		Defs.GRAVEYARD:
			return "Room for %d graves. Its crew fetch the dead and bury them. Until then the dead make those nearby sick, grieve all who see them, and spoil food within %d paces. If the neighbors see them, they will think you weak. It can never be taken down." % [B.GRAVES_IN_YARD, int(B.BODY_FOULS)]
	return ""


## What the building takes, and for most things what the colony has. Only lists
## what it really needs. A cross is for something that stops it being started.
func _needs_rows() -> Array[Dictionary]:
	var def := _building.def()
	var crew := _building.workers_full()
	var rows: Array[Dictionary] = []

	var lumber: int = def["timber"]
	if lumber > 0:
		rows.append({
			"mark": "tick" if Construction.lumber_problem(_sim, _building.kind) == "" else "cross",
			"heading": "Lumber", "text": "%d loads" % lumber,
			"side": "%d to spare" % maxi(0, Construction.lumber_to_spare(_sim)),
		})

	if _building.is_field():
		var spare := maxi(0, Farming.seed_to_spare(_sim))
		rows.append({
			"mark": "tick" if spare >= B.SEED_PER_FIELD else "cross", "heading": "Seed corn",
			"text": Widgets.barrels(B.SEED_PER_FIELD), "side": "%d to spare" % spare,
		})

	var tool := Tools.needed_at(_building)
	if tool != B.Good.NONE:
		var spare := maxi(0, Tools.spare(_sim, tool, _building))
		rows.append({
			"mark": "tick" if spare >= crew else "cross", "heading": "Axes" if tool == B.Good.AXE else "Fish hooks",
			"text": "%d, one for each person" % crew, "side": "%d to spare" % spare,
		})

	var idle := _sim.idle_count()
	rows.append({
		"mark": "tick" if idle >= crew else "cross", "heading": "People",
		"text": str(crew), "side": "%d idle" % idle,
	})

	var days := Construction.days_to_build(_sim, _building, _plan.workers)
	if days < 0:
		days = Construction.days_for(_building, crew)
	rows.append({"mark": "dot", "heading": "Days", "text": Widgets.sentence(Widgets.about(days))})
	if _building.kind == Defs.COOK_FIRE:
		rows.append({
			"mark": "tick" if Woodcutting.has_lumber_camp(_sim) else "dot", "heading": "Firewood",
			"text": "1 load for every %d meals" % (B.BARRELS_PER_LOAD * B.MEALS_PER_BARREL),
		})
	if _building.kind == Defs.WELL:
		rows.append({"mark": "tick" if _building.sweet else "dot", "heading": "Water", "text": _well_text()})
	if _building.kind == Defs.COOK_FIRE:
		rows.append({"mark": "dot", "heading": "Water", "text": _source_text()})
	if _building.is_field():
		rows.append({"mark": "dot", "heading": "Planting", "text": _planting_text()})
		rows.append({
			"mark": "tick" if _building.crop.soil >= B.GOOD_SOIL else "dot", "heading": "Harvest",
			"text": "About %s, in a good year" % Widgets.barrels(B.FIELD_HARVEST * _building.crop.soil / 100),
		})
	var food := _extra_food()
	if food != "":
		rows.append({"mark": "dot", "heading": "Food", "text": food})
	return rows


func _well_text() -> String:
	return "Sweet all the year round" if _building.sweet else "Sweet for most of the year"


## Where a kitchen's water comes from, how good it is and how far off.
func _source_text() -> String:
	var source := Water.water_for(_sim, _building)
	if source.is_empty():
		return "None to be had"
	var well: Building = source["well"]
	var text := "%s, from %s" % [
		Widgets.sentence(Widgets.WATERS[source["water"]]),
		("the river" if source["is_river"] else "the shore") if well == null else "the %s" % well.title().to_lower(),
	]
	if source["far"] > FAR_FOR_WATER:
		text += "\nA long walk, which keeps cooks from cooking"
	return text


## When a field can be planted.
func _planting_text() -> String:
	if not Farming.can_plant(_sim):
		return "From %s" % Calendar.day_text(B.PLANT_FROM)
	return "By %s, %s left" % [Calendar.day_text(B.PLANT_BY), Widgets.days(_days_to_plant())]


func _days_to_plant() -> int:
	return Calendar.days_until(_sim.day(), B.PLANT_BY) + 1


## Something the player should know before building here, though it stops nothing.
func _drawback_text() -> String:
	if _building.is_damp_store():
		return "Marsh nearby: food would spoil %s as on dry ground." % _times_as_fast()
	if _building.is_boggy_home():
		return "This is marsh: whoever lives here will fall sick more often."
	if _building.kind == Defs.WELL and not _building.sweet:
		return "This water will go foul in the heat of July and August, though the shore's will be worse."
	if not _building.is_field():
		return ""
	var spring := Calendar.day_text(B.PLANT_FROM)
	var lines: Array[String] = []
	var trees := Woodcutting.trees_for(_sim, null, _building.rect()).size()
	if trees > 0:
		lines.append("%s will be girdled, and the wood lost." % Widgets.sentence(Widgets.trees(trees)))
	match Widgets.soil(_building.crop.soil):
		"ordinary":
			lines.append("Thin soil. Corn would do far better on dark earth.")
		"marsh":
			lines.append("Marsh: corn does badly with wet feet.")
	var days := Construction.days_to_build(_sim, _building, _plan.workers)
	if days < 0:
		days = Construction.days_for(_building, _building.workers_full())
	if not Farming.can_plant(_sim):
		lines.append("Nothing will grow here until next year. You can still dig it, and the seed will wait in the ground until %s." % spring)
	elif days > _days_to_plant() - 1:
		lines.append("It may not be dug in time to plant this year. The seed would wait until %s." % spring)
	return "\n".join(lines)


## What the hard work will take, on top of what the same people eat at rest.
func _extra_food() -> String:
	if _plan.is_camp():  # The felling never ends, so this is for as long as it goes on.
		var count := _plan.workers.size()
		if count == 0:
			count = _building.workers_full()
		var days := B.BARREL / float(count * B.TICKS_PER_DAY * (B.TOIL - 1))
		return "1 extra barrel every %d days for %s" % [roundi(days), Widgets.people(count)]
	var barrels := Construction.food_to_build(_sim, _building, _plan.workers)
	if barrels < 0.5:
		return ""
	return "About %s extra for the hard work" % Widgets.barrels(barrels)


## The most people who can go on fishing a spot for ever.
func _steady_fishers() -> int:
	return int(B.FISH_A_WEEK / float(B.FISH) / _weekly_catch(1))


func _weekly_catch(count: int) -> float:
	return count * 7.0 * B.TICKS_PER_DAY / Fishing.ticks_for_a_barrel(_sim)


## How food keeps here against a storehouse on dry ground, bad barrels aside.
func _times_as_fast() -> String:
	return _times(Food.place_rate(_sim, _building) / float(B.SPOIL_STORED))


func _times(times: float) -> String:
	return "%s times as fast" % (str(roundi(times)) if times >= 2.0 else "%.1f" % times)


func _choice_rows() -> Array[Dictionary]:
	var count := _plan.workers.size()
	var rows: Array[Dictionary] = [{
		"mark": "tick" if count == _building.workers_full() else "cross",
		"heading": "Workers",
		"text": _chosen_text(),
		"button": "Change people",
		"action": _open_workers,
	}]
	if _plan.is_camp():
		rows.append(_trees_row(_plan.trees.size(), "None chosen", "%d chosen"))
		rows[-1]["mark"] = "cross" if _plan.trees.is_empty() else "tick"
	return rows


## How many people are to go, and how many of them know the work.
func _chosen_text() -> String:
	var count := _plan.workers.size()
	if count == 0:
		return "Nobody is idle" if Crews.suggest_workers(_sim, _building).is_empty() else "None chosen"
	var right: B.Skill = _building.def()["skill"]
	var able := 0
	for id in _plan.workers:
		var settler := _sim.settler_by_id(id)
		able += int(settler != null and right != B.Skill.NONE and settler.skill == right)
	if able == 0:
		return "%d chosen" % count
	return "%d chosen, with %d %s" % [count, able, Widgets.SKILLS[right] if able == 1 else SKILLED[right]]


## What the choices so far will cost the rest of the colony.
func _cost_text() -> String:
	var count := _plan.workers.size()
	if Crews.workers_problem(_sim, _building, _plan.workers) != "":
		return ""
	var text := "%s will be busy here for %s" % [
		Widgets.people(count), Widgets.about(Construction.days_to_build(_sim, _building, _plan.workers))
	]
	if _plan.is_camp():
		text = "%s and %s will stay here until you free them" % [Widgets.people(count), Widgets.tools(B.Good.AXE, count)]
	elif _building.is_field():
		text = "%s will stay here until the harvest is in" % Widgets.people(count)
	elif int(_building.def()["timber"]) > 0:
		text += ", plus carrying the lumber"
	return text + ". That leaves %d idle." % (_sim.idle_count() - count)


# --- Once it is in the colony ------------------------------------------------


func _show_building_state() -> void:
	var doing := Widgets.doing(_sim, _building)
	_status.visible = doing != ""
	if doing != "":
		_status.text = Widgets.sentence(doing)
		var wanting := Widgets.is_wanting(_sim, _building)
		Widgets.tint(_status, Widgets.WAX if wanting else Widgets.INK)
	_progress.value = floorf(_building.progress() * 100.0)
	_problem.visible = false
	_cost.visible = false
	_rows.show_rows(_finished_rows() if _building.done else _site_rows())
	_inventory.visible = _building.is_food_store()
	if _inventory.visible:
		_inventory.show_stock(_building)
	_stop.visible = not _building.done
	_free.visible = not _sim.workers_at(_building.id).is_empty()
	var why_not := Construction.dismantle_problem(_sim, _building)
	_dismantle.visible = _building.done and _building.kind != Defs.LANDING
	_dismantle.disabled = why_not != ""
	_dismantle.tooltip_text = why_not
	_asking = _asking and why_not == ""
	_question.visible = _asking
	_actions.visible = not _asking
	if _asking:
		_question_text.text = _dismantling_text()


func _site_rows() -> Array[Dictionary]:
	var def := _building.def()
	var rows: Array[Dictionary] = [_workers_row()]
	if _building.kind == Defs.LUMBER_CAMP:
		rows.append(_trees_row(Woodcutting.marked_count(_sim, _building.id), "None left to cut", "%d to cut"))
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
		var left := Widgets.sentence(Widgets.about(days))
		if _building.timber_missing() > 0:
			left += ", plus carrying the lumber"
		rows.append({"heading": "Time left", "text": left})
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
		rows.append({"heading": "Lumber", "text": "%d loads" % _building.amount(B.Good.TIMBER)})
	if _building.job() == Defs.Job.FARM:
		rows.append_array(_field_rows())
	if _building.keeps(B.Good.FOOD):
		var food := "%d barrels" % _building.food()
		if int(def["slots"]) >= 0:
			food = "%d of %d barrels" % [_building.food(), def["slots"]]
		if _building.amount(B.Good.CORN) > 0:
			food += ", %d of them corn" % _building.amount(B.Good.CORN)
		if _building.amount(B.Good.BAD) > 0:
			food += "\n%d of them bad" % _building.amount(B.Good.BAD)
		match _building.job():
			Defs.Job.COOK:
				rows.append({"heading": "Meals", "text": "%d ready\nEnough for everyone for %s" % [
					_building.cooked / B.MEAL, Widgets.days(int(Food.days_of_meals(_sim)))
				]})
				rows.append({"heading": "To cook", "text": food})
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
					Widgets.barrels(_weekly_catch(count)), Widgets.barrels(_building.amount(B.Good.FOOD))
				]})
				rows.append({"heading": "Fish", "text": "%s\n%s" % [
					Widgets.sentence(Widgets.fish_state(Fishing.fish_left(_sim, _building))), _fishing_advice(count)
				]})
			_:
				rows.append(_slots_row())
				rows.append({"heading": "Spoiling", "text": _spoiling_text()})
				if _building.amount(B.Good.SEED) > 0:
					rows.append({"heading": "Seed corn", "text": "Plant from %s to %s" % [
						Calendar.day_text(B.PLANT_FROM), Calendar.day_text(B.PLANT_BY),
					]})
	if _building.kind == Defs.WELL:
		rows.append({"heading": "Water", "text": _well_text() + ("" if _building.sweet else ",\nbut foul in July and August")})
	if int(def["homes"]) > 0:
		rows.append({"heading": "Houses", "text": "%d people" % def["homes"]})
		if _building.boggy:
			rows.append({"heading": "Ground", "text": "Marsh, which makes them sick more often"})
	return rows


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
	if waiting > 0 and not _building.emptying:
		row["text"] += "\n%s more at the landing place" % Widgets.barrels(waiting)
	if taken > 0 and not _building.emptying:
		row["button"] = "Move everything out"
		row["action"] = _start_emptying
	return row


## How the corn is doing, and what it is likely to come to.
func _field_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var crop := _building.crop
	match crop.state:
		Crop.State.NONE:
			if crop.last >= 0:
				rows.append({"heading": "Last harvest", "text": Widgets.barrels(crop.last)})
			if _building.choosing_seed:
				rows.append_array(_seed_rows())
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


## What to do with the harvest: plant this field again, or that and another.
func _seed_rows() -> Array[Dictionary]:
	var id := _building.id
	var choose := func(extra: bool) -> void:
		ordered.emit({"type": "choose_seed", "id": id, "extra": extra})
	var rows: Array[Dictionary] = [{
		"heading": "Next year", "text": "Plant this field again",
		"button": "Replant", "action": choose.bind(false),
	}]
	if Farming.can_save_seed(_sim, _building):
		rows.append({
			"heading": "", "text": "The same, and keep %s of seed\nto start another field" % Widgets.barrels(B.SEED_PER_FIELD),
			"button": "Replant and keep seed", "action": choose.bind(true),
		})
	else:
		rows.append({"heading": "", "text": "There's no corn left to keep for another"})
	return rows


## What taking it down would give and cost.
func _dismantling_text() -> String:
	var lines: Array[String] = []
	var lumber := Construction.lumber_back(_building)
	if lumber > 0:
		lines.append("Taking it down gives back %d of its %d lumber." % [lumber, _building.def()["timber"]])
	else:
		lines.append("Taking it down gives nothing back.")
	if _building.is_field():
		if _building.crop.state != Crop.State.NONE:
			lines = ["The corn here would be lost, and its seed with it."]
		elif _building.amount(B.Good.SEED) > 0:
			lines = ["%s of seed corn can be planted somewhere else." % Widgets.barrels(_building.amount(B.Good.SEED))]
		if _building.choosing_seed and Farming.can_save_seed(_sim, _building):
			lines.append("You haven't chosen whether to keep more seed from its harvest.")
	var living := _sim.settlers.filter(func(each: Object) -> bool: return each.home == _building.id).size()
	if living > 0:
		lines.append("%s would have to sleep outside, unless there are beds elsewhere." % Widgets.people(living))
	if _building.kind == Defs.STOREHOUSE and _sim.buildings.filter(func(each: Building) -> bool:
		return each.done and each.kind == Defs.STOREHOUSE
	).size() == 1:
		lines.append("It is your only storehouse.")
	if _building.cooked >= B.MEAL:
		lines.append("The %d meals that are ready would be wasted." % (_building.cooked / B.MEAL))
	return " ".join(lines)


## What is in a storehouse, and the people to carry it out.
func _emptying_row() -> Dictionary:
	if not _sim.workers_at(_building.id).is_empty():
		return _workers_row()
	var id := _building.id
	return {
		"heading": "Emptying", "text": "Nothing new is put in here",
		"button": "Use it again",
		"action": func() -> void: ordered.emit({"type": "empty_store", "id": id, "on": false}),
	}


## Stops using a storehouse, and chooses who is to empty it.
func _start_emptying() -> void:
	ordered.emit({"type": "empty_store", "id": _building.id, "on": true})
	_open_workers()


## The landing place: what could be moved, and the people to do it.
func _moving_row() -> Dictionary:
	if not _sim.workers_at(_building.id).is_empty():
		return _workers_row()
	var count := Hauling.to_move(_sim)
	if count != Vector2i.ZERO:
		return {
			"heading": "To move", "text": "%s to a storehouse" % Widgets.goods(count),
			"button": "Move to storehouse", "action": _open_workers,
		}
	var why := "Nothing"
	if _building.slots_taken() > 0:
		why = "These will keep better in a storehouse"
		for other in _sim.buildings:
			if other.kind == Defs.STOREHOUSE and other.done:
				why = "The storehouses are full"
	return {"heading": "To move", "text": why}


func _meals_of_wood() -> int:
	var barrels := _building.amount(B.Good.TIMBER) * B.BARRELS_PER_LOAD - _building.burned
	return maxi(0, barrels) * B.MEALS_PER_BARREL


func _fishing_advice(count: int) -> String:
	if count > _steady_fishers():
		return "They will run out in time. Left alone, they come back"
	return "Not enough people here to empty it"


func _spoiling_text() -> String:
	var text := "Slow, on dry ground"
	if not _building.def()["covered"]:
		var why := "in the open, in the rain" if _sim.weather.raining else "in the open"
		text = "%s as in a dry storehouse,\n%s" % [Widgets.sentence(_times_as_fast()), why]
	elif _building.damp > 0:
		text = "%s as on dry ground,\nwith marsh nearby" % Widgets.sentence(_times_as_fast())
	var spread := Food.spread(_building)
	if spread >= SPREAD_TELLS and _building.fresh() > 0:
		text += "\nThe bad barrels make it %s again" % _times(spread / 100.0)
	return text


func _workers_row() -> Dictionary:
	var ids := _sim.workers_at(_building.id)
	var lines: Array[String] = ["%d of %d" % [ids.size(), _building.workers_full()]]
	if ids.is_empty():
		lines = ["Nobody"]
	elif Tools.needed_at(_building) != B.Good.NONE:
		lines[0] += ", with %s each" % Widgets.tools(Tools.needed_at(_building), 1)
	var under_way := Crews.work_under_way(_sim, _building)
	for doing: String in under_way:
		if under_way[doing] > 0:
			lines.append("%d %s" % [under_way[doing], doing])
	var row := {"heading": "Workers", "text": "\n".join(lines)}
	if not _building.is_field() or Crews.stage(_sim, _building) != Colony.Stage.DONE:
		row["button"] = "Choose workers"
		row["action"] = _open_workers
	return row


func _trees_row(count: int, none: String, some: String) -> Dictionary:
	var row := {"heading": "Trees", "text": none if count == 0 else some % count}
	_reset.disabled = count == 0
	if not _marking.visible:  # No need to offer it again meanwhile.
		row["button"] = "Choose trees"
		row["action"] = func() -> void: marking_started.emit()
	return row


## The list opens with whoever has been chosen so far, or the best people if that
## is nobody. Changes only count once the player confirms them.
func _open_workers() -> void:
	var workers := _plan.workers if _plan != null else _sim.workers_at(_building.id)
	if workers.is_empty() or workers.size() < _building.workers_full() and not _building.crew_varies():
		workers = Crews.suggest_workers(_sim, _building)  # Those there now, and the best to join them.
	_overview.visible = false
	_roster.open(_sim, _building, workers)
	workers_opened.emit()


# --- Laying it out -----------------------------------------------------------


func _make_overview() -> void:
	_about = _paragraph()
	Widgets.tint(_about, Widgets.INK_FADED)
	_overview.add_child(_about)
	_status = Widgets.label()
	_overview.add_child(_status)
	_progress = ProgressBar.new()
	_overview.add_child(_progress)

	_requirements = VBoxContainer.new()
	_requirements.add_theme_constant_override("separation", 6)
	_overview.add_child(_requirements)
	_requirements.add_child(Widgets.section("Requirements"))
	_needs = RowGrid.new()
	_requirements.add_child(_needs)
	_drawback = _paragraph()
	Widgets.tint(_drawback, Widgets.AMBER)
	_requirements.add_child(_drawback)
	_requirements.add_child(Widgets.section("Your choices"))

	_rows = RowGrid.new()
	_overview.add_child(_rows)
	_inventory = InventoryView.new()
	_overview.add_child(_inventory)
	_marking = HBoxContainer.new()
	_overview.add_child(_marking)
	_marking.add_child(Widgets.label("Drag across trees on the map."))
	_marking.add_child(Widgets.gap())
	_reset = Widgets.button("Reset")
	_reset.pressed.connect(func() -> void: trees_reset.emit())
	_marking.add_child(_reset)
	var done := Widgets.button("Done")
	done.pressed.connect(func() -> void: marking_done.emit())
	_marking.add_child(done)

	_cost = _paragraph()
	_overview.add_child(_cost)
	_problem = Widgets.label()
	Widgets.tint(_problem, Widgets.WAX)
	_overview.add_child(_problem)
	_actions = HBoxContainer.new()
	_overview.add_child(_actions)
	_build = Widgets.button("Start building")
	_build.custom_minimum_size.x = 120
	_build.pressed.connect(func() -> void: build_pressed.emit())
	_actions.add_child(_build)
	_cancel = Widgets.button("Cancel")
	_cancel.custom_minimum_size.x = 100
	_cancel.pressed.connect(func() -> void: closed.emit())
	_actions.add_child(_cancel)
	_free = Widgets.button("Send everyone home")
	_free.tooltip_text = "Makes everyone who works here idle"
	_free.pressed.connect(func() -> void:
		ordered.emit({"type": "free_people", "people": _sim.workers_at(_building.id)})
	)
	_actions.add_child(_free)
	_stop = Widgets.button("Abandon this site")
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
	_note = Widgets.small("The clock is stopped until you start or cancel.")
	_overview.add_child(_note)


## A label that wraps to the width of the window.
func _paragraph() -> Label:
	var made := Widgets.label()
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = WIDTH
	return made
