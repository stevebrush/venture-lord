extends "res://scripts/view/float_window.gd"
## For sending people to explore: where to, and who goes.

## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Roster := preload("res://scripts/view/roster.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")

const WIDTH := 440.0
const ABOUT := {
	Expedition.Goal.TOWN: "Smoke rises over the woods inland, so somebody lives there. Finding their town is the first step to trading with them.",
	Expedition.Goal.NORTH: "Look for good fishing along the shore, toward the top right of the map.",
	Expedition.Goal.SOUTH: "Look for good fishing along the shore, toward the bottom left of the map.",
}

var _sim: Colony
var _goal := Expedition.Goal.NORTH
var _people: Array[int] = []
var _page: VBoxContainer
var _goals: RowGrid
var _about: Label
var _rows: RowGrid
var _problem: Label
var _send: Button
var _roster: Roster


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_title.text = "Explore"
	_page = VBoxContainer.new()
	_page.custom_minimum_size.x = WIDTH
	_page.add_theme_constant_override("separation", 8)
	body.add_child(_page)
	_roster = Roster.new()
	_roster.finished.connect(func(people: Array[int], chosen: bool) -> void:
		_page.visible = true
		if chosen:
			_people = people
	)
	body.add_child(_roster)

	_page.add_child(Widgets.section("Where to"))
	_goals = RowGrid.new()
	_page.add_child(_goals)
	_about = Widgets.label()
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size.x = WIDTH
	Widgets.tint(_about, Widgets.INK_FADED)
	_page.add_child(_about)
	_page.add_child(Widgets.section("Who goes"))
	_rows = RowGrid.new()
	_page.add_child(_rows)
	_problem = Widgets.label()
	Widgets.tint(_problem, Widgets.WAX)
	_page.add_child(_problem)
	var buttons := HBoxContainer.new()
	_page.add_child(buttons)
	_send = Widgets.button("Send them")
	_send.custom_minimum_size.x = 120
	_send.pressed.connect(func() -> void:
		ordered.emit({"type": "explore", "goal": _goal, "people": _people})
	)
	buttons.add_child(_send)
	var cancel := Widgets.button("Cancel")
	cancel.custom_minimum_size.x = 100
	cancel.pressed.connect(func() -> void: closed.emit())
	buttons.add_child(cancel)
	_page.add_child(Widgets.small("The clock is stopped while this is open."))


func open(sim: Colony) -> void:
	_sim = sim
	_people = []
	for goal: Expedition.Goal in [Expedition.Goal.TOWN, Expedition.Goal.SOUTH, Expedition.Goal.NORTH]:
		if _is_open(goal):
			_goal = goal
	_roster.visible = false
	_page.visible = true
	visible = true
	refresh()


## Goes back from the list of people. Returns false if it wasn't open.
func close_people() -> bool:
	if not _roster.visible:
		return false
	_roster.close()
	return true


func refresh() -> void:
	if not visible:
		return
	stay_on_screen()
	if _roster.visible:
		return
	var rows: Array[Dictionary] = []
	for goal: Expedition.Goal in Widgets.GOALS:
		var row := {
			"mark": "tick" if _sim.has_explored(goal) else "dot",
			"heading": Widgets.GOALS[goal], "text": _state(goal),
		}
		if _is_open(goal):
			row["button"] = "Chosen" if goal == _goal else "Choose"
			row["action"] = func() -> void: _goal = goal
		rows.append(row)
	_goals.show_rows(rows)
	_about.text = ABOUT[_goal] if _is_open(_goal) else "There is nowhere else to send anyone now."
	_rows.show_rows(_party_rows())
	_problem.text = _sim.explore_problem(_goal, _people)
	_problem.visible = _problem.text != "" and _is_open(_goal)
	_send.disabled = _problem.text != ""


func _is_open(goal: Expedition.Goal) -> bool:
	return not _sim.has_explored(goal) and _sim.party_to(goal) == null


func _state(goal: Expedition.Goal) -> String:
	if _sim.has_explored(goal):
		return "Explored"
	var party := _sim.party_to(goal)
	if party == null:
		return "About %s there and back" % Widgets.days(Expedition.days(goal))
	if not party.is_gone():
		return "A party is setting out"
	return "A party is there, back in %s" % Widgets.days(ceili(party.ticks_left / float(B.TICKS_PER_DAY)))


func _party_rows() -> Array[Dictionary]:
	var count := _people.size()
	var fewest: int = Defs.DEFS[Defs.PARTY]["workers_min"]
	var most: int = Defs.DEFS[Defs.PARTY]["workers_max"]
	var rows: Array[Dictionary] = [{
		"mark": "tick" if count >= fewest else "cross", "heading": "People",
		"text": "%d chosen" % count if count > 0 else "%d–%d, with %d idle" % [fewest, most, _sim.idle_count()],
		"button": "Choose people", "action": _open_people,
	}]
	if count == 0:
		return rows
	rows.append({
		"mark": "dot", "heading": "Food",
		"text": "%s to take with them" % Widgets.barrels(Expedition.food_for(_goal, count)),
	})
	rows.append({"mark": "dot", "heading": "Danger", "text": _danger(count)})
	if not Expedition.is_shore(_goal):
		rows.append({"mark": "dot", "heading": "Welcome", "text": _welcome(count)})
	return rows


func _danger(count: int) -> String:
	var risk := Expedition.danger(_goal, count)
	if risk == 0:
		return "Safe, with this many"
	return "About 1 chance in %d of losing someone" % roundi(100.0 / risk)


func _welcome(count: int) -> String:
	var change := Expedition.regard_change(count)
	if change < 0:
		return "So many armed men would alarm the town"
	return "Few enough not to alarm the town"


func _open_people() -> void:
	var stand_in := Building.new()
	stand_in.kind = Defs.PARTY
	var people := _people
	if people.is_empty():
		people = _sim.suggest_workers(stand_in).slice(0, B.WELCOME_PARTY)
	_page.visible = false
	_roster.open(_sim, stand_in, people)
