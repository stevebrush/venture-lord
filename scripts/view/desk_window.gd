extends "res://scripts/view/float_window.gd"
## The governor's desk: the orders from London, the rules the colony lives by,
## and what the advisers think.

signal rations_cut(on: bool)
signal sabbath_ruled(keep: bool)
signal idle_ruled(on: bool)
signal drill_ruled(on: bool)
signal sailors_ruled(on: bool)
signal lumber_loaded(count: int)  ## On the ship that waits.
signal boards_loaded(count: int)  ## The same, of clapboard.
signal building_chosen(id: int)
signal news_followed(entry: Dictionary)
signal ordered(order: Dictionary)  ## Anything else, as a command.

enum Tab { ORDERS, STANDING, RULES, ADVICE, MESSAGES, JOURNAL }

const NewsWords := preload("res://scripts/view/news_words.gd")
const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const JournalWords := preload("res://scripts/view/journal_words.gd")
const Story := preload("res://scripts/sim/story.gd")
const Judgment := preload("res://scripts/view/judgment.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Food := preload("res://scripts/sim/food.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")

const TABS := {Tab.ORDERS: "Orders", Tab.STANDING: "Standing", Tab.RULES: "Rules", Tab.ADVICE: "Advice", Tab.MESSAGES: "Messages", Tab.JOURNAL: "Journal"}
const WIDTH := 460.0
const LUMBER_LOAD := 5  ## Put aboard at a time.
const ADVICE_FADES := 30  ## Days until something said before is news again.
const LONGEST := 372.0  ## How tall a list is before it scrolls.
const SHOW := 100.0  ## Room for the button beside a message.
const BAR := 20.0  ## Room for the scroll bar.
const FACE := Vector2(60, 72)
const BONUS := -1  ## In place of an order, for what London would be glad of.
## Orders that ask for the same as a goal of the next rank.
const SAME := {Orders.Order.STOREHOUSE: Ranks.Goal.STOREHOUSE, Orders.Order.HOUSES: Ranks.Goal.BEDS, Orders.Order.SABBATH: Ranks.Goal.CHAPEL}
const LETTER := "From the Council in London. Before our next ship comes, see to these things:"

## For each rule there can be, once there is a way to keep it.
var switches: Dictionary[String, CheckButton] = {}
var _no_rules: Label

var _tab := Tab.ORDERS
var _tabs: Dictionary[int, Button] = {}
var _pages: Dictionary[int, VBoxContainer] = {}
var _ship: Label
var load_button: Button
var load_boards_button: Button
var send_button: Button  ## Home, before her time.
var _orders: VBoxContainer
var _heading: Label
var _open: Label  ## What the palisade doesn't protect yet, for a chartered town.
var open_button: Button  ## Goes to each of those by turns.
var _open_ids: Array[int] = []
var _next_open := -1
var _shown := ""  ## What the list of orders was last made for.
var _thinks: Label
var _opinion: ProgressBar
var _term: Label
var _would_be: Label
var _matters: Judgment
var told: Array[Dictionary] = []  ## The news of late, as news_words.gd gives it.
var _messages: VBoxContainer
var _messages_for := []  ## What the list of it was last made for.
var _journal: VBoxContainer
var _journal_for := -1  ## How many of its pages are shown.
var _advice: Array[Label] = []
var _advisers: Array[Dictionary] = []  ## The "row" for each of those, the "face" and its "dot".
var _advice_fresh: Dictionary[String, bool] = {}  ## What was new when the page was opened.
var _advice_read: Dictionary[String, int] = {}  ## What has been read, and the last day it was still so.
var _advice_now: Array[Array] = []
var _advice_since: Dictionary[String, int] = {}  ## When each was first said, as a count of the times they were asked.
var _advice_batch := 0
var _advice_day := -1
var _advice_dot: Control


func _init() -> void:
	super(false, Vector2(SIDE, TOP))
	_title.text = "Governor's desk"
	_tabs = Widgets.tabs(body, TABS, func(tab: int) -> void: _tab = tab as Tab)
	_advice_dot = Widgets.dot(_tabs[Tab.ADVICE])
	sailors_ruled.connect(func(on: bool) -> void: ordered.emit({"type": "forbid_sailors", "on": on}))
	for tab: int in TABS:
		var page := VBoxContainer.new()
		page.custom_minimum_size = Vector2(WIDTH, 0)
		page.add_theme_constant_override("separation", 10)
		body.add_child(page)
		_pages[tab] = page
	_write_letter(_pages[Tab.ORDERS])
	_write_standing(_pages[Tab.STANDING])
	_write_rules(_pages[Tab.RULES])
	var advice := _scrolling(_pages[Tab.ADVICE])
	for i in Advice.MOST:
		_add_adviser(advice)
	_messages = _scrolling(_pages[Tab.MESSAGES])
	_journal = _scrolling(_pages[Tab.JOURNAL])


## A list that can be longer than the page.
func _scrolling(page: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	fit(scroll, list, LONGEST)
	return list


## Room for one of them, to the left of what they say.
func _add_adviser(list: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	list.add_child(row)
	var edge := MarginContainer.new()  # So that the dot isn't cut off.
	edge.add_theme_constant_override("margin_top", 4)
	row.add_child(edge)
	var face := TextureRect.new()
	face.custom_minimum_size = FACE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	edge.add_child(face)
	_advice.append(Widgets.paragraph(WIDTH - FACE.x - 12.0 - BAR))
	_advice.back().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_advice.back())
	_advisers.append({"row": row, "face": face, "dot": Widgets.dot(face)})


func _turn_to_first_tab() -> void:
	_tab = Tab.ORDERS


func refresh(sim: Colony) -> void:
	if not visible:
		return
	stay_on_screen()
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
		_tabs[tab].text = "Town" if tab == Tab.ORDERS and not Orders.are_given(sim) else "Objectives" if tab == Tab.ORDERS and Story.is_told(sim) else TABS[tab]
		_pages[tab].visible = tab == _tab
	_tabs[Tab.JOURNAL].visible = Story.is_told(sim)
	_tabs[Tab.STANDING].visible = Standing.is_judged(sim)
	match _tab:
		Tab.ORDERS:
			_show_orders(sim)
		Tab.STANDING:
			_show_standing(sim)
		Tab.RULES:
			_show_rules(sim)
		Tab.ADVICE:
			has_new_advice(sim)
			var said := _advice_now
			for i in _advice.size():
				_advisers[i]["row"].visible = i < said.size()
				if i < said.size():
					_advice[i].text = Widgets.says(said[i][0], said[i][1])
					_advisers[i]["face"].texture = Portrait.of(said[i][0])
					_advisers[i]["dot"].visible = _advice_fresh.has(said[i][1])
		Tab.MESSAGES:
			_show_messages(sim)
		Tab.JOURNAL:
			_show_journal(sim)


## All its pages, the newest first.
func _show_journal(sim: Colony) -> void:
	if sim.journal.size() == _journal_for:
		return
	_journal_for = sim.journal.size()
	Widgets.clear(_journal)
	for i in range(sim.journal.size() - 1, -1, -1):
		var page := JournalWords.page(sim, sim.journal[i])
		_journal.add_child(Widgets.section("%s: %s" % [page["date"], page["title"]]))
		var lines: Array[String] = [page["say"]]
		for each: Array in page["speaks"]:
			lines.append("%s: “%s”" % each)
		lines.append(page["after"])
		_journal.add_child(_line("\n".join(lines.filter(func(line: String) -> bool: return line != "")), WIDTH - BAR))


## Everything that the bar at the foot of the screen has said of late, the newest first.
func _show_messages(sim: Colony) -> void:
	var now := [sim.news_count, sim.buildings.size(), sim.settlers.size(), sim.war.battle != null, told.size()]
	if now == _messages_for:
		return
	_messages_for = now
	Widgets.clear(_messages)
	if told.is_empty():
		var nothing := _line("Nothing has happened yet.")
		Widgets.tint(nothing, Widgets.INK_FADED)
		_messages.add_child(nothing)
	for i in range(told.size() - 1, -1, -1):
		var entry := told[i]
		var can_show := NewsWords.can_show(sim, entry)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_messages.add_child(row)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 0)
		row.add_child(words)
		words.add_child(Widgets.small(Calendar.text(entry["day"])))
		var said := _line(entry["text"], WIDTH - BAR - (SHOW if can_show else 0.0))
		Widgets.tint(said, Widgets.WAX if entry["bad"] else Widgets.INK)
		words.add_child(said)
		if can_show:
			var button := Widgets.button("Show me")
			button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			button.pressed.connect(func() -> void: news_followed.emit(entry))
			row.add_child(button)


## What they say, with what they have only just begun to say at the top. What they began to say
## together stays in the order they give it, the most pressing first.
func _newest_first(said: Array[Array]) -> Array[Array]:
	_advice_batch += 1
	var since: Dictionary[String, int] = {}
	for each in said:
		since[each[1]] = _advice_since.get(each[1], _advice_batch)
	_advice_since = since
	var order := range(said.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var gap := since[said[a][1]] - since[said[b][1]]
		return gap > 0 or (gap == 0 and a < b)
	)
	var sorted: Array[Array] = []
	for i: int in order:
		sorted.append(said[i])
	return sorted


## Whether the advisers have something to say that the player hasn't read. They are asked
## once a day, or all the while their page is open.
func has_new_advice(sim: Colony) -> bool:
	var is_reading := visible and _tab == Tab.ADVICE
	if is_reading or _advice_day != sim.day():
		_advice_day = sim.day()
		_advice_now = _newest_first(Advice.for_colony(sim))
	if not is_reading:
		_advice_fresh.clear()
	var is_new := false
	for each in _advice_now:
		var words: String = each[1]
		var is_known: bool = _advice_read.has(words) and sim.day() - _advice_read[words] <= ADVICE_FADES
		if is_reading and not is_known and words != Advice.NOTHING:
			_advice_fresh[words] = true
		if is_reading or is_known:
			_advice_read[words] = sim.day()
		elif words != Advice.NOTHING:
			is_new = true
	_advice_dot.visible = is_new
	return is_new


func _write_letter(page: VBoxContainer) -> void:
	_ship = _line("")
	page.add_child(_ship)
	load_button = Widgets.button("Load %d lumber" % LUMBER_LOAD)
	load_button.pressed.connect(func() -> void: lumber_loaded.emit(LUMBER_LOAD))
	load_boards_button = Widgets.button("Load %d clapboard" % LUMBER_LOAD)
	load_boards_button.pressed.connect(func() -> void: boards_loaded.emit(LUMBER_LOAD))
	var cargo := HBoxContainer.new()
	cargo.add_theme_constant_override("separation", 10)
	cargo.add_child(load_button)
	cargo.add_child(load_boards_button)
	send_button = Widgets.button("Send her home")
	send_button.tooltip_text = "London will think the less of you"
	send_button.pressed.connect(func() -> void: ordered.emit({"type": "send_ship_home"}))
	cargo.add_child(send_button)
	page.add_child(cargo)
	page.add_child(HSeparator.new())
	_heading = _line(LETTER)
	page.add_child(_heading)
	_orders = VBoxContainer.new()
	_orders.add_theme_constant_override("separation", 10)
	page.add_child(_orders)
	_open = _line("")
	Widgets.tint(_open, Widgets.WAX)
	page.add_child(_open)
	open_button = Widgets.button("Show me")
	open_button.tooltip_text = "One of those that raiders could get to"
	open_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	open_button.pressed.connect(func() -> void:
		_next_open += 1
		building_chosen.emit(_open_ids[_next_open % _open_ids.size()])
	)
	page.add_child(open_button)
	for each: Control in [_open, open_button]:
		each.hide()


func show_orders() -> void:
	_tab = Tab.ORDERS
	visible = true


## The list is only made again when something about it changes.
func _show_orders(sim: Colony) -> void:
	_ship.text = _ship_text(sim)
	var spare := Construction.lumber_in_hand(sim) if visible and Lading.is_loading(sim) else 0
	load_button.visible = Lading.is_loading(sim)
	load_button.disabled = spare < mini(LUMBER_LOAD, Lading.room(sim))
	load_button.tooltip_text = "You have %d to spare" % spare
	load_boards_button.visible = Lading.is_loading(sim) and Lading.wants_gold(sim) and sim.clapboard > 0
	send_button.visible = Sailors.keep_her(sim)
	load_button.get_parent().visible = load_button.visible or load_boards_button.visible or send_button.visible
	load_boards_button.text = "Load %d clapboard" % mini(LUMBER_LOAD, sim.clapboard)
	load_boards_button.tooltip_text = "You have %d. It sells for twice as much as lumber" % sim.clapboard
	if not Orders.are_given(sim):
		_show_goals(sim)
		return
	_heading.text = LETTER if not Story.is_told(sim) else Widgets.orders_heading(sim)
	var list := []
	for order in Orders.current(sim):
		var count := Orders.progress(sim, order)
		list.append([order, count.x >= count.y and not Orders.waits_for_ship(order), Widgets.order_note(sim, order)])
	var bonus := Orders.bonus(sim)
	if bonus.y > 0:
		list.append([BONUS, bonus.x >= bonus.y, "%d of %d" % [mini(bonus.x, bonus.y), bonus.y]])
	var now := str(list, sim.tick_count * 4 / B.TICKS_PER_DAY if sim.picks_work else 0, sim.revision if sim.picks_work else 0)
	if now == _shown:
		return
	_shown = now
	Widgets.clear(_orders)
	for entry: Array in list:
		if entry[0] == BONUS:
			_orders.add_child(_line("If you really wish to please the Company, and have time:"))
			_orders.add_child(Widgets.ticked_row(Widgets.BONUS, entry[1], entry[2], WIDTH))
			continue
		_orders.add_child(Widgets.order_row(sim, entry[0], entry[1], entry[2], WIDTH))
	if not Ranks.goals(sim).is_empty():
		_orders.add_child(HSeparator.new())
		var said: Array[Ranks.Goal] = []  # Nothing is on the page twice.
		for order in Orders.current(sim):
			if SAME.has(order):
				said.append(SAME[order])
		_orders.add_child(_line(Widgets.next_rank(sim) + (", you need these too:" if Ranks.goals(sim).any(func(goal: Ranks.Goal) -> bool: return said.has(goal)) else ", you need all of these at once:")))
		var goals := VBoxContainer.new()
		goals.add_theme_constant_override("separation", 10)
		_orders.add_child(goals)
		Widgets.fill_goals(goals, sim, WIDTH, said)


## What the next rank takes, where that is in place of orders.
func _show_goals(sim: Colony) -> void:
	var now := str(sim.tick_count * 4 / B.TICKS_PER_DAY, sim.revision, sim.ranked_on)
	if now == _shown:
		return
	_shown = now
	var goals := Ranks.goals(sim)
	_heading.text = Widgets.next_rank(sim) + ", you need all of these at once:" if not goals.is_empty() else "You have your charter. London asks nothing more of you."
	Widgets.fill_goals(_orders, sim, WIDTH)
	var open: Array[Building] = []
	if goals.has(Ranks.Goal.WALLED):
		open = Ranks.unprotected(sim)
	_open_ids.assign(open.map(func(each: Building) -> int: return each.id))
	_open.visible = not open.is_empty()
	open_button.visible = not open.is_empty()
	if not open.is_empty():
		var names: Array[String] = []
		names.assign(open.slice(0, 4).map(func(each: Building) -> String: return each.title().to_lower()))
		if open.size() > 4:
			names.append("%d more" % (open.size() - 4))
		_open.text = "Raiders could still get to the %s." % Widgets.listed(names)


func _ship_text(sim: Colony) -> String:
	match sim.ship.at:
		Ship.At.SIGHTED:
			return "A ship is coming in now."
		Ship.At.HERE:
			if Lading.is_loading(sim) and not Lading.wants_gold(sim):
				return "The Phoenix lies here until %s, and would be glad of cedar to take home. She has %d of %d loads." % [Calendar.text(sim.ship.sails_by), Lading.aboard(sim), sim.ship.hold]
			if Lading.is_loading(sim):
				if Story.is_told(sim):
					return "Captain Newport sails on %s. He has %d of %d loads of lumber aboard. Until he has them all, his sailors eat %s of your food every day. They have had %s." % [
						Calendar.text(sim.ship.sails_by), Lading.aboard(sim), sim.ship.hold, Widgets.barrels(B.SAILORS_EAT), Widgets.barrels(sim.ship.eaten)
					]
				return "The ship waits to be filled with %s, until %s. She has %d of %d loads. Her sailors have eaten %s of your food, and eat %s more every day." % [
					"lumber" if sim.picks_work else "gold ore, lumber or clapboard", Calendar.text(sim.ship.sails_by), Lading.aboard(sim), sim.ship.hold, Widgets.barrels(sim.ship.eaten), Widgets.barrels(B.SAILORS_EAT)
				]
			if Lading.stays_on(sim):
				return "Captain Newport sails on %s, with a full hold. His sailors live on their own stores now." % Calendar.text(sim.ship.sails_by)
			if Sailors.are_here(sim) and sim.ship.tools_had > 0:
				return "The ship lies here until %s. Her sailors have had %d of your tools, for %s of food." % [
					Calendar.text(maxi(sim.ship.sails_by, (sim.tick_count + sim.ship.ticks_left) / B.TICKS_PER_DAY)), sim.ship.tools_had, Widgets.barrels(sim.ship.tools_had * B.TOOL_BUYS)
				]
			if Sailors.keep_her(sim):
				return "The ship lies here until %s." % Calendar.text(sim.ship.sails_by)
			return "A ship is at the landing place. It sails in %s." % (
				Widgets.days(ceili(sim.ship.ticks_left / float(B.TICKS_PER_DAY)))
			)
		Ship.At.LEAVING:
			return "The ship has sailed for England."
	var when := sim.ship.expected(sim.day())
	return "The next ship is expected %s." % Widgets.between(when.x, when.y)


## What London thought when it last wrote, and what it would weigh if it looked now.
func _write_standing(page: VBoxContainer) -> void:
	page.add_child(Widgets.section("What London thinks of you"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	_thinks = Widgets.label()
	_thinks.custom_minimum_size.x = 100
	row.add_child(_thinks)
	_opinion = Widgets.bar()
	_opinion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opinion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_opinion)
	_term = _line("")
	Widgets.tint(_term, Widgets.INK_FADED)
	page.add_child(_term)
	page.add_child(Widgets.section("If they judged you today"))
	_matters = Judgment.new(WIDTH)
	page.add_child(_matters)
	_would_be = _line("")
	page.add_child(_would_be)


func _show_standing(sim: Colony) -> void:
	_thinks.text = Judgment.word_for(sim.reputation)
	Widgets.fill_bar(_opinion, sim.reputation / 100.0, Judgment.state_of(sim.reputation))
	_matters.show_matters(Standing.weigh(sim))
	var after := Standing.would_be(sim)
	_would_be.text = "They would be %s." % Judgment.word_for(after).to_lower()
	if Standing.standing_at(after) == Standing.Standing.RECALLED:
		_would_be.text = "They would send for you, and put another in your place."
	Widgets.tint(_would_be, Widgets.WAX if after < B.WARNED_BELOW else Widgets.INK)
	if not Orders.are_given(sim):
		_term.text = "They judge you when a ship comes."
	elif sim.ending == Standing.Ending.PLAYING:
		_term.text = "Your term ends on %s, in %s. They judge you when a ship comes, and then." % [
			Calendar.text(B.TERM_DAYS), Widgets.days(B.TERM_DAYS - sim.day())
		]
	else:
		_term.text = "Your term is over. They still write with each ship."


func _write_rules(page: VBoxContainer) -> void:
	_no_rules = _line("There are no rules to make yet.")
	Widgets.tint(_no_rules, Widgets.INK_FADED)
	page.add_child(_no_rules)
	_add_rule(page, "rations", "Short rations", "Food lasts longer, and people grumble", rations_cut)
	_add_rule(page, "sabbath", "Keep the Sabbath", "A day of rest on Sundays", sabbath_ruled)
	_add_rule(page, "idle", "No work, no food", "Those who won't work get half of what they need", idle_ruled)
	_add_rule(page, "drill", "Drill on Saturdays", "The men at the bulwarks learn to shoot and to stand, and leave their posts for the day", drill_ruled)
	_add_rule(page, "sailors", "No trading with the sailors", "Fewer tools go to the ship, and people mind", sailors_ruled)


func _add_rule(page: VBoxContainer, rule: String, name: String, meaning: String, ruled: Signal) -> void:
	switches[rule] = Widgets.switch(name, meaning)
	switches[rule].toggled.connect(func(on: bool) -> void: ruled.emit(on))
	page.add_child(switches[rule])


## Only those that can be kept are shown.
func _show_rules(sim: Colony) -> void:
	_show_rule("rations", sim.ration == B.Ration.SHORT, Food.can_cut_rations(sim))
	_show_rule("sabbath", sim.keeps_sabbath, not sim.picks_work and not Worship.churches(sim).is_empty())
	_show_rule("drill", sim.war.drills, not Militia.on_walls(sim).is_empty())
	_show_rule("sailors", sim.ship.forbids_trade, Sailors.are_here(sim) and (Sailors.has_watch(sim) or sim.ship.forbids_trade))
	_show_rule("idle", sim.no_work_no_food, Discipline.has_watch(sim) and not sim.picks_work)
	_no_rules.visible = not switches.values().any(func(each: CheckButton) -> bool: return each.visible)


func _show_rule(rule: String, is_on: bool, can_keep: bool) -> void:
	switches[rule].visible = can_keep
	switches[rule].set_pressed_no_signal(is_on)


func _line(text: String, width := WIDTH) -> Label:
	var made := Widgets.paragraph(width)
	made.text = text
	return made
