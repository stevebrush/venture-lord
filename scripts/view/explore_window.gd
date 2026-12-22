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
const Boats := preload("res://scripts/sim/boats.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Portrait := preload("res://scripts/view/portrait.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const TradeWindow := preload("res://scripts/view/trade_window.gd")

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
var _copper := 0  ## To trade with, for a party going to the neighbors.
var _axes := 0
var _way := 0.0  ## Days to the end of the way. Only the advisers let on.
var _kinds: Array[Button] = []
var _by_boat := false  ## They take the shallop whenever they can.
var _means: Label  ## How they go, or why it isn't in the shallop.
var _about_kind: Label
var _food_count: Label
var _reach: Label
var _goods: VBoxContainer
var _copper_count: Label
var _axe_count: Label
var _ask: Button
var _advice: Label
var _problem: Label
var _embark: Button

var _tab := Tab.EXPEDITIONS
var _tabs: Dictionary[int, Button] = {}
var _strangers: Label  ## Instead of the neighbors, until they have been met.
var _met: VBoxContainer
var _history: Label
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
			_find_way()
			_food = maxi(1, Exploring.food_for(_sim, Exploring.pick(_sim, _kind), days))  # As far as before.
			refresh()
		)
		row.add_child(button)
		_kinds.append(button)
	_about_kind = Widgets.paragraph(WIDTH)
	_plan.add_child(_about_kind)
	_means = Widgets.paragraph(WIDTH)
	_plan.add_child(_means)

	_plan.add_child(Widgets.section("Food to take"))
	row = HBoxContainer.new()
	_plan.add_child(row)
	_food_count = _add_steps(row, 90, [5, 1], func(by: int) -> void:
		_food = clampi(_food + by, 1, maxi(1, Exploring.food_to_pack(_sim)))
	)
	_reach = Widgets.paragraph(WIDTH)
	_plan.add_child(_reach)
	_goods = VBoxContainer.new()
	_goods.add_theme_constant_override("separation", 10)
	_plan.add_child(_goods)
	_goods.add_child(Widgets.section("Goods to trade, or give"))
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_goods.add_child(row)
	var copper := HBoxContainer.new()
	row.add_child(copper)
	_copper_count = _add_steps(copper, 84, [5], func(by: int) -> void: _copper = clampi(_copper + by, 0, _sim.copper))
	var axes := HBoxContainer.new()
	row.add_child(axes)
	_axe_count = _add_steps(axes, 64, [1], func(by: int) -> void: _axes = clampi(_axes + by, 0, Tools.to_give(_sim, B.Good.AXE)))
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
		ordered.emit({
			"type": "explore", "goal": _goal, "party": _kind, "food": _food, "copper": _copper, "axes": _axes, "boat": _by_boat,
		})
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


## Buttons for less and more, by each of these amounts, with the count between them.
func _add_steps(row: HBoxContainer, width: float, amounts: Array, change: Callable) -> Label:
	var add := func(by: int) -> void:
		var button := Widgets.button("%s%d" % ["−" if by < 0 else "+", absi(by)])
		button.pressed.connect(func() -> void:
			change.call(by)
			refresh()
		)
		row.add_child(button)
	for amount: int in amounts:
		add.call(-amount)
	var count := Widgets.label()
	count.custom_minimum_size.x = width
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(count)
	amounts.reverse()
	for amount: int in amounts:
		add.call(amount)
	return count


func _make_neighbors() -> void:
	_strangers = Widgets.paragraph(WIDTH)
	_strangers.text = "You haven't met anyone yet."
	body.add_child(_strangers)
	_met = VBoxContainer.new()
	_met.add_theme_constant_override("separation", 10)
	body.add_child(_met)
	var across := HBoxContainer.new()
	across.custom_minimum_size.x = WIDTH
	across.add_theme_constant_override("separation", 14)
	_met.add_child(across)
	var portrait := TextureRect.new()
	portrait.texture = Portrait.trader()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	across.add_child(portrait)
	_facts = RowGrid.new()
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	across.add_child(_facts)
	_met.add_child(Widgets.section("What became of them"))
	_history = Widgets.paragraph(WIDTH)
	Widgets.tint(_history, Widgets.INK_FADED)
	_met.add_child(_history)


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
	_copper = 0
	_axes = 0
	_find_way()
	var days := float(B.USUAL_DAYS_OUT)
	if goal == Expedition.Goal.TOWN and _sim.neighbors.is_met:  # They know the way by now.
		days = _way * 1.1 + 0.3
	_food = maxi(1, Exploring.food_for(_sim, Exploring.pick(_sim, _kind), days))
	refresh()


func _find_way() -> void:
	_by_boat = Boats.problem(_sim, _goal, Expedition.PARTIES[_kind]["people"]) == ""
	_way = Boats.days_along(_sim, Boats.way_to(_sim, _goal)) if _by_boat else Exploring.days_along(_sim, Exploring.way_to(_sim, _goal))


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
	_title.text = Widgets.goal_title(_sim, _goal) if _planning else "Explore"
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
		_history.text = _sim.neighbors.people()["history"]
	elif _reports.visible:
		_show_reports()
	elif _page.visible:
		_show_quests()


## Who the neighbors are, how they feel, when they come, what they asked for last time and
## what they have taught the colony.
func _about_neighbors() -> Array[Dictionary]:
	var them := _sim.neighbors
	var people := them.people()
	var visits := "They have not come yet" if them.last_visit < 0 else "They come every couple of months"
	match them.visit:
		Neighbors.Visit.COMING:
			visits = "They are on their way"
		Neighbors.Visit.HERE:
			visits = "They are here now"
		Neighbors.Visit.GOING:
			visits = "They are on their way home"
		_:
			if them.ticks_left > (B.DAYS_BETWEEN_VISITS.y + 15) * B.TICKS_PER_DAY:
				visits = "They are staying away for now"
	var rows: Array[Dictionary] = [
		{"heading": "People", "text": "The %s" % people["name"]},
		{"heading": "Leader", "text": "%s, their weroance" % people["leader"]},
		{"heading": "Speaker", "text": people["speaker"]},
		{"heading": "Feeling", "text": Widgets.sentence(Widgets.feeling(them.regard))},
		{"heading": "Visits", "text": visits},
	]
	if them.last_visit >= 0:
		rows.append({"heading": "Last here", "text": Calendar.text(them.last_visit)})
		rows.append({"heading": "Asked", "text": "%d copper for a barrel of seed corn\n%d copper for a barrel of food" % [
			them.last_seed, them.last_food
		]})
		rows.append({"heading": "Offered", "text": "%s of food for an axe" % Widgets.barrels(them.last_axe)})
	if not _sim.learned.is_empty():
		rows.append({"heading": "Taught you", "text": "\n".join(_sim.learned.map(func(lesson: int) -> String:
			return TradeWindow.LOOKS[lesson][0]
		))})
	return rows


## The newest first. Only made again when there is another.
func _show_reports() -> void:
	if _reports_shown == _sim.reports.size():
		return
	_reports_shown = _sim.reports.size()
	Widgets.clear(_report_list)
	for i in range(_sim.reports.size() - 1, -1, -1):
		var report := _sim.reports[i]
		_report_list.add_child(Widgets.small("%s  ·  %s" % [Widgets.goal_title(_sim, int(report["goal"])), Calendar.text(report["day"])]))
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
		quest["title"].text = Widgets.goal_title(_sim, goal)
		var is_trade := goal == Expedition.Goal.TOWN and _sim.neighbors.is_met
		quest["row"].visible = party != null or is_trade or not Exploring.has_explored(_sim, goal)
		var is_hidden := goal == Expedition.Goal.RIVER and not Exploring.knows_river(_sim)
		if is_hidden and Exploring.river_goal(_sim) != goal:  # London means another.
			quest["row"].visible = false
		left += int(quest["row"].visible)
		quest["choose"].visible = party == null and not is_hidden
		quest["show"].visible = party != null
		quest["state"].text = _state(goal, party)
	_nowhere.visible = left == 0


func _state(goal: Expedition.Goal, party: Expedition) -> String:
	if party == null and goal == Expedition.Goal.TOWN and _sim.neighbors.is_met:
		return "With copper and axes to trade, or a gift"
	if party == null and goal == Expedition.Goal.RIVER and not Exploring.knows_river(_sim):
		return "London wants it explored. Its mouth is somewhere along the coast: find that first"
	if party == null:
		var is_ordered := goal == Exploring.river_goal(_sim) and Orders.current(_sim).has(Orders.Order.RIVER)
		if is_ordered and not Exploring.has_been(_sim, goal):
			return "The river London has ordered you to discover"
		return "Some have been, and there is more to see" if Exploring.has_been(_sim, goal) else "Nobody has been yet"
	return Widgets.sentence(Widgets.journey(_sim, party))


func _show_plan() -> void:
	var people := Exploring.pick(_sim, _kind)
	for i in _kinds.size():
		_kinds[i].set_pressed_no_signal(i == _kind)
	_about_kind.text = "%s Idle people go, the fittest first. Anyone with a skill stays if they can." % KINDS[_kind][1]
	_food_count.text = Widgets.barrels(_food)
	var days := Exploring.days_out(_sim, people, _food)
	_means.visible = _goal in Boats.GOALS
	_means.text = "They will take the shallop, which is faster than walking, and safer. Nobody else can have it until they are back."
	if not _by_boat:
		_means.text = "%s They will go on foot." % Boats.problem(_sim, _goal, Expedition.PARTIES[_kind]["people"])
	_reach.text = "Enough to %s for about %s before they have to turn back. There are %s in store." % [
		"be on the water" if _by_boat else "walk", Widgets.days(int(days)), Widgets.barrels(Exploring.food_to_pack(_sim))
	]
	_goods.visible = _goal == Expedition.Goal.TOWN and _sim.neighbors.is_met
	_copper_count.text = "%d copper" % _copper
	_axe_count.text = "1 axe" if _axes == 1 else "%d axes" % _axes
	_advice.visible = _ask.button_pressed
	_advice.text = Widgets.advice(_sim, _goal, _way, people, _by_boat)
	_problem.text = Exploring.explore_problem(_sim, _goal, _kind, _food, _copper, _axes, _by_boat)
	_problem.visible = _problem.text != ""
	_embark.disabled = _problem.text != ""
