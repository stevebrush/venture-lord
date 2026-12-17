extends "res://scripts/view/float_window.gd"
## The quests: whatever the player can see from the landing place and could send
## people to look into. Says nothing of what is there unless asked for advice.

## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Roster := preload("res://scripts/view/roster.gd")

const WIDTH := 440.0

var _sim: Colony
var _parties: Dictionary[int, Array] = {}  ## Goal to the ids of who is to go.
var _choosing := Expedition.Goal.TOWN  ## Whose party is being chosen.
var _page: VBoxContainer
var _quests: Dictionary[int, Dictionary] = {}  ## Goal to its controls.
var _nowhere: Label
var _problem: Label
var _embark: Button
var _roster: Roster


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_page = VBoxContainer.new()
	_page.custom_minimum_size.x = WIDTH
	_page.add_theme_constant_override("separation", 8)
	body.add_child(_page)
	_roster = Roster.new()
	_roster.finished.connect(_on_people_chosen)
	body.add_child(_roster)

	for goal: Expedition.Goal in Widgets.GOALS:
		_quests[goal] = _add_quest(goal)
	_nowhere = Widgets.label("There is nowhere left to explore.")
	_page.add_child(_nowhere)
	_problem = Widgets.label()
	Widgets.tint(_problem, Widgets.WAX)
	_page.add_child(_problem)
	var buttons := HBoxContainer.new()
	_page.add_child(buttons)
	_embark = Widgets.button("Embark")
	_embark.custom_minimum_size.x = 120
	_embark.pressed.connect(func() -> void:
		ordered.emit({"type": "explore", "parties": _groups()})
	)
	buttons.add_child(_embark)
	var close_button := Widgets.button("Close")
	close_button.custom_minimum_size.x = 100
	close_button.pressed.connect(func() -> void: closed.emit())
	buttons.add_child(close_button)
	_page.add_child(Widgets.small("The clock is stopped while this is open."))


## A title, what is happening with it, its buttons, and room for advice.
func _add_quest(goal: Expedition.Goal) -> Dictionary:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	_page.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	var title := Widgets.label(Widgets.GOALS[goal])
	title.add_theme_font_size_override("font_size", 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var advice := Widgets.label()
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advice.custom_minimum_size.x = WIDTH
	advice.visible = false
	var ask := Widgets.button("Advice", true)
	ask.toggled.connect(func(on: bool) -> void: advice.visible = on)
	line.add_child(ask)
	var choose := Widgets.button("Select party")
	choose.pressed.connect(_open_people.bind(goal))
	line.add_child(choose)
	var state := Widgets.label()
	Widgets.tint(state, Widgets.INK_FADED)
	column.add_child(state)
	column.add_child(advice)
	column.add_child(HSeparator.new())
	return {
		"row": column, "advice": advice, "ask": ask, "choose": choose, "state": state,
	}


func open(sim: Colony) -> void:
	_sim = sim
	_parties.clear()
	for goal in _quests:
		_quests[goal]["ask"].button_pressed = false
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
	_title.text = Widgets.GOALS[_choosing] if _roster.visible else "Explore"
	if _roster.visible:
		return
	var left := 0
	for goal: Expedition.Goal in _quests:
		var quest := _quests[goal]
		var party := _sim.party_to(goal)
		quest["row"].visible = not _sim.has_explored(goal)
		left += int(quest["row"].visible)
		quest["ask"].visible = party == null
		quest["choose"].visible = party == null
		quest["advice"].visible = party == null and quest["ask"].button_pressed
		quest["advice"].text = Widgets.advice(_sim, goal)
		quest["state"].text = _state(goal, party)
	_nowhere.visible = left == 0
	var problem := _sim.embark_problem(_groups())
	_problem.text = problem
	_problem.visible = problem != "" and not _parties.is_empty()
	_embark.visible = left > 0
	_embark.disabled = problem != ""


func _state(goal: Expedition.Goal, party: Expedition) -> String:
	var trip := "about %s there and back" % Widgets.days(Expedition.days(goal))
	if party == null:
		if not _parties.has(goal):
			return Widgets.sentence(trip)
		var count := _parties[goal].size()
		return "%s with %s of food, %s" % [
			Widgets.people(count), Widgets.barrels(Expedition.food_for(goal, count)), trip
		]
	if party.is_gone():
		return "%s gone, back in %s" % [
			Widgets.people(party.went), Widgets.days(ceili(party.ticks_left / float(B.TICKS_PER_DAY)))
		]
	return "%s setting out" % Widgets.people(_sim.workers_at(party.site()).size())


func _groups() -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	for goal in _parties:
		var people: Array[int] = []
		people.assign(_parties[goal])
		groups.append({"goal": goal, "people": people})
	return groups


## Opens with whoever was chosen before, or the fewest who can go.
func _open_people(goal: Expedition.Goal) -> void:
	_choosing = goal
	var stand_in := Building.new()
	stand_in.kind = Defs.PARTY
	var taken: Array[int] = []
	for other in _parties:
		if other != goal:
			taken.append_array(_parties[other])
	var people: Array[int] = []
	if _parties.has(goal):
		people.assign(_parties[goal])
	else:
		for id in _sim.candidates(stand_in):
			if people.size() < stand_in.workers_min() and not taken.has(id):
				if _sim.is_free_for(_sim.settler_by_id(id), stand_in):
					people.append(id)
	_page.visible = false
	_roster.open(_sim, stand_in, people, taken)


func _on_people_chosen(people: Array[int], chosen: bool) -> void:
	_page.visible = true
	if not chosen:
		return
	if people.is_empty():
		_parties.erase(_choosing)
	else:
		_parties[_choosing] = people.duplicate()
