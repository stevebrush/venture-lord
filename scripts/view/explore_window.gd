extends "res://scripts/view/float_window.gd"
## Everything past the colony. The quests are whatever the player can see from the
## landing place and could send people to look into, and say nothing of what is
## there unless asked for advice. Then there are the neighbors, once they have been
## met, and what explorers have reported.

## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)

enum Tab { EXPEDITIONS, NEIGHBORS, REPORTS }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Portrait := preload("res://scripts/view/portrait.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const Roster := preload("res://scripts/view/roster.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Trading := preload("res://scripts/sim/trading.gd")

const WIDTH := 440.0
const REPORTS_HEIGHT := 300.0
const PORTRAIT_SIZE := Vector2(100, 120)
const TABS := {Tab.EXPEDITIONS: "Expeditions", Tab.NEIGHBORS: "Neighbors", Tab.REPORTS: "Reports"}

var _sim: Colony
var _parties: Dictionary[int, Array] = {}  ## Goal to the ids of who is to go.
var _choosing := Expedition.Goal.TOWN  ## Whose party is being chosen.
var _page: VBoxContainer
var _quests: Dictionary[int, Dictionary] = {}  ## Goal to its controls.
var _nowhere: Label
var _problem: Label
var _embark: Button
var _roster: Roster
var _waiting: Label

var _tab := Tab.EXPEDITIONS
var _tabs: Dictionary[int, Button] = {}
var _strangers: Label  ## Instead of the neighbors, until they have been met.
var _met: HBoxContainer
var _facts: RowGrid
var _reports: ScrollContainer
var _report_list: VBoxContainer
var _reports_shown := -1


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_tabs = Widgets.tabs(body, TABS, func(tab: int) -> void: _tab = tab as Tab)
	_page = VBoxContainer.new()
	_page.custom_minimum_size.x = WIDTH
	_page.add_theme_constant_override("separation", 8)
	body.add_child(_page)
	_roster = Roster.new()
	_roster.finished.connect(_on_people_chosen)
	body.add_child(_roster)
	_make_neighbors()
	_make_reports()

	for goal: Expedition.Goal in Expedition.Goal.values():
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
	_waiting = Widgets.small("The clock waits while you choose who goes.")
	body.add_child(_waiting)


## A title, what is happening with it, its buttons, and room for advice.
func _add_quest(goal: Expedition.Goal) -> Dictionary:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	_page.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	var title := Widgets.label("")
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
		"row": column, "title": title, "advice": advice, "ask": ask, "choose": choose, "state": state,
	}


func _make_neighbors() -> void:
	_strangers = Widgets.paragraph(WIDTH)
	_strangers.text = "You haven't met anyone yet."
	body.add_child(_strangers)
	_met = HBoxContainer.new()
	_met.custom_minimum_size.x = WIDTH
	_met.add_theme_constant_override("separation", 14)
	body.add_child(_met)
	var portrait := TextureRect.new()
	portrait.texture = Portrait.trader()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_met.add_child(portrait)
	_facts = RowGrid.new()
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_met.add_child(_facts)


func _make_reports() -> void:
	_reports = ScrollContainer.new()
	_reports.custom_minimum_size = Vector2(WIDTH + 14.0, REPORTS_HEIGHT)
	_reports.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_reports)
	_report_list = VBoxContainer.new()
	_report_list.add_theme_constant_override("separation", 8)
	_reports.add_child(_report_list)


## Whether someone is being chosen to go, and the clock should wait.
func is_deciding() -> bool:
	return visible and (_roster.visible or not _parties.is_empty())


func open(sim: Colony) -> void:
	_sim = sim
	_parties.clear()
	for goal in _quests:
		_quests[goal]["ask"].button_pressed = false
	_roster.visible = false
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
	_title.text = Widgets.goal_title(_sim.map, _choosing) if _roster.visible else "Explore"
	_waiting.visible = is_deciding()
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
		_tabs[tab].visible = not _roster.visible
	var is_met := Exploring.has_been(_sim, Expedition.Goal.TOWN)
	_page.visible = not _roster.visible and _tab == Tab.EXPEDITIONS
	_strangers.visible = not _roster.visible and _tab == Tab.NEIGHBORS and not is_met
	_met.visible = not _roster.visible and _tab == Tab.NEIGHBORS and is_met
	_reports.visible = not _roster.visible and _tab == Tab.REPORTS
	if _met.visible:
		_facts.show_rows(_about_neighbors())
	elif _reports.visible:
		_show_reports()
	elif _page.visible:
		_show_quests()


## How the neighbors feel, when they come, and what they asked for last time.
func _about_neighbors() -> Array[Dictionary]:
	var them := _sim.neighbors
	var visits := "None without a trading post"
	if Trading.trading_post(_sim) != null:
		visits = "They come every couple of weeks"
		match them.visit:
			Neighbors.Visit.COMING:
				visits = "They are on their way"
			Neighbors.Visit.HERE:
				visits = "They are here now"
			Neighbors.Visit.GOING:
				visits = "They are on their way home"
	var rows: Array[Dictionary] = [
		{"heading": "Trader", "text": them.trader},
		{"heading": "Feeling", "text": Widgets.sentence(Widgets.feeling(them.regard))},
		{"heading": "Visits", "text": visits},
	]
	if them.last_visit >= 0:
		rows.append({"heading": "Last here", "text": Calendar.text(them.last_visit)})
		rows.append({"heading": "Asked", "text": "%d copper for a barrel of seed corn\n%d copper for a barrel of food" % [
			them.last_seed, them.last_food
		]})
		rows.append({"heading": "Offered", "text": "%s of food for an axe" % Widgets.barrels(them.last_axe)})
	return rows


## The newest first. Only made again when there is another.
func _show_reports() -> void:
	if _reports_shown == _sim.reports.size():
		return
	_reports_shown = _sim.reports.size()
	Widgets.clear(_report_list)
	for i in range(_sim.reports.size() - 1, -1, -1):
		var report := _sim.reports[i]
		_report_list.add_child(Widgets.small("%s  ·  %s" % [Widgets.goal_title(_sim.map, int(report["goal"])), Calendar.text(report["day"])]))
		var text := Widgets.paragraph(WIDTH)
		text.text = ReportWindow.what_happened(_sim, report)
		_report_list.add_child(text)
	if _sim.reports.is_empty():
		_report_list.add_child(Widgets.label("Nobody has reported anything yet."))


func _show_quests() -> void:
	var left := 0
	for goal: Expedition.Goal in _quests:
		var quest := _quests[goal]
		var party := Exploring.party_to(_sim, goal)
		quest["title"].text = Widgets.goal_title(_sim.map, goal)
		quest["row"].visible = not Exploring.has_explored(_sim, goal)
		left += int(quest["row"].visible)
		quest["ask"].visible = party == null
		quest["choose"].visible = party == null
		quest["advice"].visible = party == null and quest["ask"].button_pressed
		quest["advice"].text = Widgets.advice(_sim, goal)
		quest["state"].text = _state(goal, party)
	_nowhere.visible = left == 0
	var problem := Exploring.embark_problem(_sim, _groups())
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
		for id in Crews.candidates(_sim, stand_in):
			if people.size() < stand_in.workers_fewest() and not taken.has(id):
				if Crews.is_free_for(_sim.settler_by_id(id), stand_in):
					people.append(id)
	_roster.open(_sim, stand_in, people, taken)


func _on_people_chosen(people: Array[int], chosen: bool) -> void:
	if not chosen:
		return
	if people.is_empty():
		_parties.erase(_choosing)
	else:
		_parties[_choosing] = people.duplicate()
