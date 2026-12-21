extends "res://scripts/view/float_window.gd"
## Everything past the colony. The quests are whatever the player can see from the
## landing place and could send people to look into, and say nothing of what is
## there unless asked for advice. Each has a page for choosing which party goes, and what
## it takes to eat. Then there are the neighbors, once they have been
## met, and what explorers have reported.

## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)
## The player wants to see where a party is. `id` is whoever leads it.
signal party_shown(id: int)

enum Tab { EXPEDITIONS, NEIGHBORS, REPORTS }

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Portrait := preload("res://scripts/view/portrait.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Trading := preload("res://scripts/sim/trading.gd")

const WIDTH := 440.0
const REPORTS_HEIGHT := 300.0
const PORTRAIT_SIZE := Vector2(100, 120)
## The name of each of Expedition.PARTIES, and what there is to say for it.
const KINDS: Array[Array] = [
	["Scouts", "A handful of people. They are cheap to feed and hardly missed, but easy prey."],
	["Party", "Enough to look after themselves most of the time. They spread out and see a little more."],
	["Company", "Nobody would lightly attack so many, and they see the most. It is a lot of hands to spare, and mouths to feed."],
]
const TABS := {Tab.EXPEDITIONS: "Expeditions", Tab.NEIGHBORS: "Neighbors", Tab.REPORTS: "Reports"}

var _sim: Colony
var _page: VBoxContainer
var _quests: Dictionary[int, Dictionary] = {}  ## Goal to its controls.
var _nowhere: Label

var _plan: VBoxContainer
var _planning := false
var _goal := Expedition.Goal.TOWN  ## What is being planned.
var _kind := 1  ## Which of Expedition.PARTIES.
var _food := 0
var _way := 0.0  ## Days to the end of the way. Only the advisers let on.
var _kinds: Array[Button] = []
var _about_kind: Label
var _food_count: Label
var _reach: Label
var _ask: Button
var _advice: Label
var _problem: Label
var _embark: Button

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
	_plan = VBoxContainer.new()
	_plan.custom_minimum_size.x = WIDTH
	_plan.add_theme_constant_override("separation", 10)
	body.add_child(_plan)
	_make_neighbors()
	_make_reports()
	for goal: Expedition.Goal in Expedition.Goal.values():
		_quests[goal] = _add_quest(goal)
	_nowhere = Widgets.label("There is nowhere left to explore.")
	_page.add_child(_nowhere)
	_make_plan()


## A title, a button, and what is happening with it.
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
	var choose := Widgets.button("Send a party")
	choose.pressed.connect(plan.bind(goal))
	line.add_child(choose)
	var show := Widgets.button("Show me")
	show.pressed.connect(func() -> void:
		var party := Exploring.party_to(_sim, goal)
		if party != null:
			party_shown.emit(_sim.workers_at(party.site())[0])
	)
	line.add_child(show)
	var state := Widgets.label()
	Widgets.tint(state, Widgets.INK_FADED)
	column.add_child(state)
	column.add_child(HSeparator.new())
	return {"row": column, "title": title, "choose": choose, "show": show, "state": state}


func _make_plan() -> void:
	_plan.add_child(Widgets.section("Who goes"))
	var row := HBoxContainer.new()
	_plan.add_child(row)
	for i in Expedition.PARTIES.size():
		var button := Widgets.button("%s: %d" % [KINDS[i][0], Expedition.PARTIES[i]["people"]], true)
		button.pressed.connect(func() -> void:
			var days := Exploring.days_out(_sim, Exploring.pick(_sim, _kind), _food)
			_kind = i
			_food = maxi(1, Exploring.food_for(_sim, Exploring.pick(_sim, _kind), days))  # As far as before.
			refresh()
		)
		row.add_child(button)
		_kinds.append(button)
	_about_kind = Widgets.paragraph(WIDTH)
	_plan.add_child(_about_kind)

	_plan.add_child(Widgets.section("Food to take"))
	row = HBoxContainer.new()
	_plan.add_child(row)
	for step: Array in [["−5", -5], ["−1", -1], ["", 0], ["+1", 1], ["+5", 5]]:
		if step[1] == 0:
			_food_count = Widgets.label()
			_food_count.custom_minimum_size.x = 90
			_food_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(_food_count)
			continue
		var button := Widgets.button(step[0])
		button.pressed.connect(func() -> void:
			_food = clampi(_food + int(step[1]), 1, maxi(1, Exploring.food_to_pack(_sim)))
			refresh()
		)
		row.add_child(button)
	_reach = Widgets.paragraph(WIDTH)
	_plan.add_child(_reach)
	_advice = Widgets.paragraph(WIDTH)
	_plan.add_child(_advice)
	_problem = Widgets.paragraph(WIDTH)
	Widgets.tint(_problem, Widgets.WAX)
	_plan.add_child(_problem)

	row = HBoxContainer.new()
	_plan.add_child(row)
	_embark = Widgets.button("Embark")
	_embark.custom_minimum_size.x = 120
	_embark.pressed.connect(func() -> void:
		ordered.emit({"type": "explore", "goal": _goal, "party": _kind, "food": _food})
	)
	row.add_child(_embark)
	var back := Widgets.button("Back")
	back.custom_minimum_size.x = 80
	back.pressed.connect(func() -> void: stop_planning())
	row.add_child(back)
	row.add_child(Widgets.gap())
	_ask = Widgets.button("Advice", true)
	row.add_child(_ask)
	_plan.add_child(Widgets.small("The clock waits while you choose who goes."))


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


## Whether a party is being planned, and the clock should wait.
func is_deciding() -> bool:
	return visible and _planning


func open(sim: Colony) -> void:
	_sim = sim
	_planning = false
	visible = true
	refresh()


## Opens the page for sending a party somewhere. It starts with what someone would pack
## who doesn't know how far it is.
func plan(goal: Expedition.Goal) -> void:
	_planning = true
	_goal = goal
	_ask.button_pressed = false
	_way = Exploring.days_along(_sim, Exploring.way_to(_sim, goal))
	_food = maxi(1, Exploring.food_for(_sim, Exploring.pick(_sim, _kind), B.USUAL_DAYS_OUT))
	refresh()


## Returns false if nothing was being planned.
func stop_planning() -> bool:
	var was := _planning
	_planning = false
	refresh()
	return was


func refresh() -> void:
	if not visible:
		return
	stay_on_screen()
	_title.text = Widgets.goal_title(_sim.map, _goal) if _planning else "Explore"
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
		_tabs[tab].visible = not _planning
	var is_met := Exploring.has_explored(_sim, Expedition.Goal.TOWN)
	_plan.visible = _planning
	_page.visible = not _planning and _tab == Tab.EXPEDITIONS
	_strangers.visible = not _planning and _tab == Tab.NEIGHBORS and not is_met
	_met.visible = not _planning and _tab == Tab.NEIGHBORS and is_met
	_reports.visible = not _planning and _tab == Tab.REPORTS
	if _planning:
		_show_plan()
		return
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
		quest["row"].visible = party != null or not Exploring.has_explored(_sim, goal)
		left += int(quest["row"].visible)
		quest["choose"].visible = party == null
		quest["show"].visible = party != null
		quest["state"].text = _state(goal, party)
	_nowhere.visible = left == 0


func _state(goal: Expedition.Goal, party: Expedition) -> String:
	if party == null:
		return "Some have been, and there is more to see" if Exploring.has_been(_sim, goal) else "Nobody has been yet"
	return Widgets.sentence(Widgets.journey(_sim, party))


func _show_plan() -> void:
	var people := Exploring.pick(_sim, _kind)
	for i in _kinds.size():
		_kinds[i].set_pressed_no_signal(i == _kind)
	_about_kind.text = "%s Idle people go, the fittest first. Anyone with a skill stays if they can." % KINDS[_kind][1]
	_food_count.text = Widgets.barrels(_food)
	var days := Exploring.days_out(_sim, people, _food)
	_reach.text = "Enough to walk for about %s before they have to turn back. There are %s in store." % [
		Widgets.days(int(days)), Widgets.barrels(Exploring.food_to_pack(_sim))
	]
	_advice.visible = _ask.button_pressed
	_advice.text = Widgets.advice(_sim, _goal, _way, people)
	_problem.text = Exploring.explore_problem(_sim, _goal, _kind, _food)
	_problem.visible = _problem.text != ""
	_embark.disabled = _problem.text != ""
