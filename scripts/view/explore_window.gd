extends "res://scripts/view/float_window.gd"
## Everything past the colony. Each trip there is to be had is on a card that says what it
## costs, what it brings and the risk, if there is any, with one button to send people. Then
## there are the neighbors, once they have been met, and what explorers have reported.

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
const Defs := preload("res://scripts/sim/building_defs.gd")
const Town := preload("res://scripts/sim/town.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const War := preload("res://scripts/sim/war.gd")
const WarCards := preload("res://scripts/view/war_cards.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const TradeWindow := preload("res://scripts/view/trade_window.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")

const WIDTH := 440.0
const HEADING := 42.0
const PICTURE := Vector2(110, 79)
const BESIDE := WIDTH - PICTURE.x - 12.0  ## Room for the words next to it.
const LONGEST := 372.0  ## How tall the reports are before they scroll.
const PORTRAIT_SIZE := Vector2(100, 120)
const LOW := 10  ## Percent.
const FAIR := 20
const OUT_OF_REACH := Color(1, 1, 1, 0.45)  ## For a card whose trip needs the shallop, while it is out.
const CARDS: Array[Expedition.Goal] = [  ## In this order: those to trade with, and then what there is to find.
	Expedition.Goal.TOWN, Expedition.Goal.UP_RIVER,
	Expedition.Goal.LEFT, Expedition.Goal.RIGHT, Expedition.Goal.RIVER, Expedition.Goal.SPRING,
]
const TABS := {Tab.EXPEDITIONS: "Expeditions", Tab.NEIGHBORS: "Neighbors", Tab.REPORTS: "Reports"}

var _sim: Colony
var _page: VBoxContainer
var _quests: Dictionary[int, Dictionary] = {}  ## Goal to its controls.
var _nowhere: Label
var _by_land: Label
var _trips: Dictionary[int, Dictionary] = {}  ## What Exploring.offer() gave for each goal,
var _trips_from := []  ## and when, as it takes a moment to work out.

var war: WarCards
var _tab := Tab.EXPEDITIONS
var _tabs: Dictionary[int, Button] = {}
var _strangers: Label  ## Instead of the neighbors, until they have been met.
var _met: VBoxContainer
var _peoples: HBoxContainer  ## A button for each people, once more than one has been met.
var _peoples_shown: Array[int] = []
var _whose := -1  ## Which of them is shown: a goal of Colony.others, or -1 for the closest.
var _history: Label
var _became: Control  ## Its heading. Only real peoples have any.
var _portrait: TextureRect  ## Of the Paspahegh's speaker, and nobody else.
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
	_make_neighbors()
	_make_reports()
	for goal in CARDS:
		_quests[goal] = _add_quest(goal)
	war = WarCards.new(WIDTH)
	war.ordered.connect(func(order: Dictionary) -> void: ordered.emit(order))
	_page.add_child(war)
	_nowhere = Widgets.label("There are no expeditions left to send.")
	_page.add_child(_nowhere)
	_by_land = Widgets.paragraph(WIDTH)
	_by_land.text = "To see the country inland, build an outpost."
	Widgets.tint(_by_land, Widgets.INK_FADED)
	_page.add_child(_by_land)


## A title, a button, and what the trip costs, brings and risks. While people are out, or
## there is something to say first, there is a line for that instead.
func _add_quest(goal: Expedition.Goal) -> Dictionary:
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 8)
	_page.add_child(card)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 12)
	card.add_child(across)
	var picture := Widgets.scene_picture(PICTURE)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	across.add_child(picture)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.custom_minimum_size.x = BESIDE
	across.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	var title := Widgets.label("")
	title.add_theme_font_size_override("font_size", 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var send := Widgets.button("Send them")
	send.pressed.connect(func() -> void: ordered.emit({"type": "explore", "goal": goal}))
	line.add_child(send)
	var show := Widgets.button("Show me")
	show.pressed.connect(func() -> void:
		var party := Exploring.party_to(_sim, goal)
		if party != null:
			party_shown.emit(_sim.workers_at(party.site())[0])
	)
	line.add_child(show)
	var terms := GridContainer.new()
	terms.columns = 2
	terms.add_theme_constant_override("h_separation", 10)
	terms.add_theme_constant_override("v_separation", 1)
	column.add_child(terms)
	var quest := {"row": card, "picture": picture, "title": title, "send": send, "show": show, "terms": terms}
	for part: String in ["Cost", "Risk"]:
		var heading := Widgets.label(part)
		heading.custom_minimum_size.x = HEADING
		heading.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		Widgets.tint(heading, Widgets.INK_FADED)
		terms.add_child(heading)
		quest[part] = Widgets.paragraph(BESIDE - HEADING - 10.0)
		quest[part + " heading"] = heading
		terms.add_child(quest[part])
	quest["state"] = Widgets.paragraph(BESIDE)
	column.add_child(quest["state"])
	card.add_child(HSeparator.new())
	return quest


func _make_neighbors() -> void:
	_strangers = Widgets.paragraph(WIDTH)
	_strangers.text = "You haven't met anyone yet."
	body.add_child(_strangers)
	_met = VBoxContainer.new()
	_met.add_theme_constant_override("separation", 10)
	body.add_child(_met)
	_peoples = HBoxContainer.new()
	_met.add_child(_peoples)
	var across := HBoxContainer.new()
	across.custom_minimum_size.x = WIDTH
	across.add_theme_constant_override("separation", 14)
	_met.add_child(across)
	_portrait = TextureRect.new()
	var portrait := _portrait
	portrait.texture = Portrait.trader()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	across.add_child(portrait)
	_facts = RowGrid.new()
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	across.add_child(_facts)
	_became = Widgets.section("What became of them")
	_met.add_child(_became)
	_history = Widgets.paragraph(WIDTH)
	Widgets.tint(_history, Widgets.INK_FADED)
	_met.add_child(_history)


func _make_reports() -> void:
	_reports = ScrollContainer.new()
	_reports.custom_minimum_size.x = WIDTH + 14.0
	_reports.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_reports)
	_report_list = VBoxContainer.new()
	_report_list.add_theme_constant_override("separation", 8)
	_reports.add_child(_report_list)
	fit(_reports, _report_list, LONGEST)


func _turn_to_first_tab() -> void:
	_tab = Tab.EXPEDITIONS
	_whose = -1


func open(sim: Colony) -> void:
	_sim = sim
	_trips_from = []
	visible = true
	refresh()


func refresh() -> void:
	if not visible:
		return
	stay_on_screen()
	_title.text = "Neighbors" if _sim.picks_work else "Explore"
	_tabs[Tab.EXPEDITIONS].text = "Send people" if _sim.picks_work else TABS[Tab.EXPEDITIONS]
	_tabs[Tab.NEIGHBORS].text = "About them" if _sim.picks_work else TABS[Tab.NEIGHBORS]
	_nowhere.text = "There is nobody to go to now." if _sim.picks_work else "There are no expeditions left to send."
	_by_land.text = "To see more of the country, and find more fish, build an outpost." if _sim.picks_work else "To see the country inland, build an outpost."
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
	var known := _known()
	var is_met := not known.is_empty()
	_page.visible = _tab == Tab.EXPEDITIONS
	_strangers.visible = _tab == Tab.NEIGHBORS and (not is_met or _knows_of_others())
	_strangers.text = "Somebody else lives up the smaller river. Nobody has been to them yet." if is_met else "You haven't met anyone yet."
	_met.visible = _tab == Tab.NEIGHBORS and is_met
	_reports.visible = _tab == Tab.REPORTS
	if _met.visible:
		if not known.has(_whose):
			_whose = known[0]
		_show_peoples(known)
		_portrait.visible = _whose < 0
		_facts.show_rows(_about_neighbors() if _whose < 0 else _about_others(_sim.others[_whose]))
		_history.text = (_sim.neighbors if _whose < 0 else _sim.others[_whose]).people().get("history", "")
		_history.visible = _history.text != ""
		_became.visible = _history.visible
	elif _reports.visible:
		_show_reports()
	elif _page.visible:
		_show_quests()


## Whether there is smoke from people whom nobody has gone to.
func _knows_of_others() -> bool:
	return Exploring.knows_far_towns(_sim) and not _sim.others.values().all(func(each: Neighbors) -> bool: return each.is_met)


## Everyone who has been met, as _whose has them, the closest first.
func _known() -> Array[int]:
	var known: Array[int] = []
	if _sim.neighbors.is_met:
		known.append(-1)
	for goal in _sim.others:
		if _sim.others[goal].is_met:
			known.append(goal)
	return known


func _show_peoples(known: Array[int]) -> void:
	_peoples.visible = known.size() > 1
	if _peoples_shown != known:
		_peoples_shown = known
		Widgets.clear(_peoples)
		for whose in known:
			var named: String = (_sim.neighbors if whose < 0 else _sim.others[whose]).people()["name"]
			var button := Widgets.button(named, true)
			button.pressed.connect(func() -> void:
				_whose = whose
				refresh()
			)
			_peoples.add_child(button)
	for i in known.size():
		_peoples.get_child(i).set_pressed_no_signal(known[i] == _whose)


## The same for people who have to be gone to.
func _about_others(them: Neighbors) -> Array[Dictionary]:
	var people := them.people()
	var rows: Array[Dictionary] = [
		{"heading": "People", "text": "The %s" % people["name"]},
		{"heading": "Home", "text": people["home"]},
		{"heading": "Led by", "text": people["led_by"]},
		{"heading": "Feeling", "text": Widgets.sentence(Widgets.feeling(them.regard))},
	]
	if them.last_visit >= 0:
		rows.append({"heading": "Last there", "text": Calendar.text(them.last_visit)})
		rows.append({"heading": "Asked", "text": "%d copper for a barrel of corn" % them.last_food})
	return rows


## Who the neighbors are, how they feel, when they come, what they asked for last time and
## what they have taught the colony.
func _about_neighbors() -> Array[Dictionary]:
	var them := _sim.neighbors
	var people := them.people()
	var visits := "They have not come yet" if them.last_visit < 0 else "They come now and then"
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
	var rows: Array[Dictionary] = [{"heading": "People", "text": "The %s" % people["name"]}]
	if WarWords.is_real(_sim):
		rows.append({"heading": "Leader", "text": "%s, their weroance" % people["leader"]})
		rows.append({"heading": "Speaker", "text": people["speaker"]})
	if Town.is_gone(_sim):
		rows.append({"heading": "Now", "text": "Gone from their land since %s.\nYou burned their town" % Calendar.text(_sim.war.gone_on)})
		return rows + _lessons()
	if not Town.stands(_sim):
		visits = "You burned their town, and they\nare building it again"
	rows.append({"heading": "Feeling", "text": Widgets.sentence(Widgets.feeling(them.regard))})
	rows.append({"heading": "Visits", "text": visits})
	if WarWords.promise(_sim) != "":
		rows.append({"heading": "Your word", "text": WarWords.promise(_sim)})
	var against := War.causes(_sim).keys() if _sim.war.is_on and not War.is_at_war(_sim) else []
	if _sim.picks_work and _sim.war.is_on and Town.stands(_sim) and not War.is_at_war(_sim):
		if War.is_paid_off(_sim):
			rows.append({"heading": "Peace", "text": "Paid for until %s.\nThey won't raid before then" % Calendar.text(_sim.war.peace_until)})
		else:
			rows.append({"heading": "Patience", "text": WarWords.patience(_sim)})
	if War.is_hostile(_sim):
		rows.append({"heading": "Trade", "text": "They won't come to trade while they are this angry.\nSend people to make peace"})
	if not against.is_empty():
		rows.append({"heading": "Against you", "text": WarWords.against(_sim)})
	if _sim.interpreter != "" and Town.stands(_sim):
		if not against.is_empty() and WarWords.for_you(_sim) != "":
			rows.append({"heading": "For you", "text": WarWords.for_you(_sim)})
		rows.append({"heading": "Interpreter", "text": "%s lives with them.\nGifts please them twice as much" % _sim.interpreter})
	if them.last_visit >= 0 and (them.visits > 1 or not them.bargains_hard):
		rows.append({"heading": "Last here", "text": Calendar.text(them.last_visit)})
		rows.append({"heading": "Asked", "text": ("%d copper for a barrel of seed corn\n" % them.last_seed if Trading.sells_seed(_sim) else "") + "%d copper for a barrel of corn" % them.last_food})
		if not _sim.picks_work:
			rows.append({"heading": "Offered", "text": "%s of corn for an axe" % Widgets.barrels(them.last_axe)})
	return rows + _lessons()


func _lessons() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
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
		_report_list.add_child(Widgets.small("%s  ·  %s" % [ReportWindow.title(_sim, report), Calendar.text(report["day"])]))
		var text := Widgets.paragraph(WIDTH)
		text.text = ReportWindow.what_happened(_sim, report)
		_report_list.add_child(text)
	if _sim.reports.is_empty():
		_report_list.add_child(Widgets.label("Nobody has reported anything yet."))


func _show_quests() -> void:
	var now := [_sim.day(), _sim.ship.landings.size(), _sim.reports.size(), _sim.parties.size(), _sim.learned.size(), _sim.neighbors.regard, _sim.neighbors.is_met, _sim.neighbors.visit, _sim.warnings.size()]
	if now != _trips_from:
		_trips_from = now
		for goal: Expedition.Goal in _quests:
			_trips[goal] = Exploring.offer(_sim, goal)
	var left := 0
	for goal: Expedition.Goal in _quests:
		var quest := _quests[goal]
		var trip := _trips[goal]
		var party := Exploring.party_to(_sim, goal)
		# London wants a river that nobody has found yet.
		var is_hidden := goal == Expedition.Goal.RIVER and goal == Exploring.river_goal(_sim) and not Exploring.has_explored(_sim, goal) and not Exploring.knows_river(_sim) and not _sim.map.course.is_empty()
		quest["row"].visible = party != null or is_hidden or not trip.is_empty()
		if not quest["row"].visible:
			continue
		left += 1
		if Unlocked.trip_picture.is_valid():
			quest["picture"].texture = Unlocked.trip_picture.call(goal)
		quest["title"].text = Widgets.goal_title(_sim, goal, party.stage if party != null else trip.get("stage", 0))
		quest["send"].visible = party == null and not is_hidden
		quest["show"].visible = party != null
		quest["terms"].visible = party == null and not is_hidden
		quest["state"].text = ""
		quest["title"].modulate = Color.WHITE
		if party != null:
			quest["state"].text = Widgets.sentence(Widgets.journey(_sim, party))
			Widgets.tint(quest["state"], Widgets.INK_FADED)
		elif is_hidden:
			quest["state"].text = "London wants it. Find its mouth first, along the coast."
			Widgets.tint(quest["state"], Widgets.INK_FADED)
		else:
			var problem := Exploring.explore_problem(_sim, goal, trip)
			quest["send"].disabled = problem != ""
			quest["state"].text = problem
			var is_taken: bool = trip["boat"] and Boats.party_in_it(_sim) != null
			Widgets.tint(quest["state"], Widgets.INK if is_taken else Widgets.WAX)
			for part: String in ["title", "terms", "picture"]:
				quest[part].modulate = OUT_OF_REACH if is_taken else Color.WHITE
			quest["Cost"].text = "%s for about %s" % [Widgets.people(trip["people"]), Widgets.days(trip["days"])]
			if trip["food"] > 0:
				quest["Cost"].text += ", and %s of food" % Widgets.barrels(trip["food"])
			quest["Risk"].text = _risk(trip)
			for part: String in ["Risk", "Risk heading"]:
				quest[part].visible = trip["risk"] > 0
		quest["state"].visible = quest["state"].text != ""
	war.refresh(_sim)
	_page.move_child(war, 0 if War.is_at_war(_sim) and War.wants_peace(_sim) else _nowhere.get_index() - 1)
	_nowhere.visible = left == 0
	_by_land.visible = _sim.unlock_all or not _sim.ship.keeps_waiting(Defs.OUTPOST)


func _risk(trip: Dictionary) -> String:
	var risk: int = trip["risk"]
	if risk == 0:
		return "None"
	var said := "%s: a %d%% chance of losing up to %d people" % ["Low" if risk <= LOW else ("Fair" if risk <= FAIR else "High"), risk, B.MOST_LOST]
	if trip["muskets"] == 0 and not _sim.picks_work:
		said += ". Less with %d fowling pieces to spare" % B.MUSKETS_TAKEN
	return said
