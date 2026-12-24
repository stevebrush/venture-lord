extends "res://scripts/view/float_window.gd"
## The governor's desk: the orders from London, the rules the colony lives by,
## and what the advisers think.

signal rations_cut(on: bool)
signal bad_food_ruled(keep: bool)  ## Whether to keep what has gone bad.
signal sabbath_ruled(keep: bool)
signal idle_ruled(on: bool)
signal lumber_loaded(count: int)  ## On the ship that waits.

enum Tab { ORDERS, STANDING, RULES, ADVICE }

const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Judgment := preload("res://scripts/view/judgment.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Food := preload("res://scripts/sim/food.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")

const TABS := {Tab.ORDERS: "Orders", Tab.STANDING: "Standing", Tab.RULES: "Rules", Tab.ADVICE: "Advice"}
const WIDTH := 460.0
const LUMBER_LOAD := 5  ## Put aboard at a time.
const ADVICE_FADES := 30  ## Days until something said before is news again.
const HEIGHT := 372.0
const BAR := 20.0  ## Room for the scroll bar.
const FACE := Vector2(60, 72)
const FIRST_LETTER := "To the governor, from the Council in London. The ships have set you down with what men and provisions could be got, and will sail for home once you are settled and they have their lading. A long passage will have eaten up much of what was meant to feed you ashore, so we will send a good deal more by the next ship. Until then keep them alive and in good order, and as our instructions direct, see to these things:"
const LATER_LETTER := "To the governor, from the Council in London. We have sent you more men and what provisions could be got. Before our next ship comes, see to these things:"
const RATIONS := {  ## Whether they are cut.
	false: ["Full", "Everyone eats as much as they need."],
	true: ["Short", "Food lasts a quarter longer. People grumble, and slowly grow hungry."],
}
const SABBATH := {
	true: ["Keep it", "Nobody works on Sundays but the cooks, and the fishers and hunters out at their posts. Everyone works faster in the week after, which nearly makes up for it. Fewer steal or run off."],
	false: ["Work", "People work on Sundays too, at their usual pace all week. With a chapel standing, they grumble at it."],
}
const IDLE := {
	true: ["Starve them", "Whoever won't work, or has had no work for a week, gets half of what they need, and hates it. Not the sick, or women keeping house. The idle go by themselves wherever people are missing, unless you sent people home from there."],
	false: ["Feed all", "Everyone eats alike, working or not."],
}
const BAD_FOOD := {
	true: ["Keep it", "Something to eat when little else is left. It makes people ill, less so if it is cooked, and soon turns the barrels beside it."],
	false: ["Throw it out", "It is gone by the end of the day, before it can turn the rest."],
}

var rations: Dictionary[bool, Button] = {}
var _rations_note: Label
var bad_food: Dictionary[bool, Button] = {}
var sabbath: Dictionary[bool, Button] = {}
var _sabbath_note: Label
var idle: Dictionary[bool, Button] = {}
var _idle_note: Label

var _tab := Tab.ORDERS
var _tabs: Dictionary[int, Button] = {}
var _pages: Dictionary[int, VBoxContainer] = {}
var _ship: Label
var load_button: Button
var _letter: Label
var _orders: VBoxContainer
var _shown := ""  ## What the list of orders was last made for.
var _thinks: Label
var _opinion: ProgressBar
var _term: Label
var _would_be: Label
var _matters: Judgment
var _meals: Label
var _advice: Array[Label] = []
var _advisers: Array[Dictionary] = []  ## The "row" for each of those, the "face" and its "dot".
var _advice_fresh: Dictionary[String, bool] = {}  ## What was new when the page was opened.
var _advice_read: Dictionary[String, int] = {}  ## What has been read, and the last day it was still so.
var _advice_now: Array[Array] = []
var _advice_day := -1
var _advice_dot: Control


func _init() -> void:
	super(false, Vector2(SIDE, TOP))
	_title.text = "Governor's desk"
	_tabs = Widgets.tabs(body, TABS, func(tab: int) -> void: _tab = tab as Tab)
	_advice_dot = Widgets.dot(_tabs[Tab.ADVICE])
	for tab: int in TABS:
		var page := VBoxContainer.new()
		page.custom_minimum_size = Vector2(WIDTH, HEIGHT)
		page.add_theme_constant_override("separation", 10)
		body.add_child(page)
		_pages[tab] = page
	_write_letter(_pages[Tab.ORDERS])
	_write_standing(_pages[Tab.STANDING])
	var rules := _scrolling(_pages[Tab.RULES])
	_write_food_rules(rules)
	_write_rules(rules)
	var advice := _scrolling(_pages[Tab.ADVICE])
	for i in Advice.MOST:
		_add_adviser(advice)


## A list that can be longer than the page.
func _scrolling(page: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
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


func refresh(sim: Colony) -> void:
	if not visible:
		return
	stay_on_screen()
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
		_pages[tab].visible = tab == _tab
	match _tab:
		Tab.ORDERS:
			_show_orders(sim)
		Tab.STANDING:
			_show_standing(sim)
		Tab.RULES:
			var can_cut := Food.can_cut_rations(sim)
			for cut in rations:
				rations[cut].set_pressed_no_signal(cut == (sim.ration == B.Ration.SHORT))
			rations[true].disabled = not can_cut
			_rations_note.visible = not can_cut
			_meals.text = _meals_text(sim)
			for keep in bad_food:
				bad_food[keep].set_pressed_no_signal(keep == sim.keeps_bad_food)
			var has_chapel := not Worship.chapels(sim).is_empty()
			for keep in sabbath:
				sabbath[keep].set_pressed_no_signal(keep == sim.keeps_sabbath)
				sabbath[keep].disabled = not has_chapel
			_sabbath_note.visible = not has_chapel
			var has_watch := Discipline.has_watch(sim)
			for on in idle:
				idle[on].set_pressed_no_signal(on == sim.no_work_no_food)
				idle[on].disabled = not has_watch
			_idle_note.visible = not has_watch
		Tab.ADVICE:
			var said := Advice.for_colony(sim)
			for i in _advice.size():
				_advisers[i]["row"].visible = i < said.size()
				if i < said.size():
					_advice[i].text = Widgets.says(said[i][0], said[i][1])
					_advisers[i]["face"].texture = Portrait.of(said[i][0])
					_advisers[i]["dot"].visible = _advice_fresh.has(said[i][1])


## Whether the advisers have something to say that the player hasn't read. They are asked
## once a day, or all the while their page is open.
func has_new_advice(sim: Colony) -> bool:
	var is_reading := visible and _tab == Tab.ADVICE
	if is_reading or _advice_day != sim.day():
		_advice_day = sim.day()
		_advice_now = Advice.for_colony(sim)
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
	load_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	load_button.pressed.connect(func() -> void: lumber_loaded.emit(LUMBER_LOAD))
	page.add_child(load_button)
	page.add_child(HSeparator.new())
	_letter = _line("")
	page.add_child(_letter)
	_orders = VBoxContainer.new()
	_orders.add_theme_constant_override("separation", 10)
	page.add_child(_orders)
	page.add_child(_line("The more of this is done when our next ship comes, the more it is worth our while to send another well laden."))


## The list is only made again when something about it changes.
func _show_orders(sim: Colony) -> void:
	_ship.text = _ship_text(sim)
	var spare := maxi(0, Construction.lumber_to_spare(sim))
	load_button.visible = Lading.is_loading(sim)
	load_button.disabled = spare < mini(LUMBER_LOAD, Lading.room(sim))
	load_button.tooltip_text = "You have %d to spare" % spare
	_letter.text = FIRST_LETTER if sim.ship.landings.is_empty() else LATER_LETTER
	var list := []
	for order in Orders.current(sim):
		var count := Orders.progress(sim, order)
		var note := "" if count.y == 1 else "%d of %d" % [mini(count.x, count.y), count.y]
		list.append([order, count.x >= count.y, note])
	if str(list) == _shown:
		return
	_shown = str(list)
	Widgets.clear(_orders)
	for entry: Array in list:
		_orders.add_child(Widgets.order_row(entry[0], entry[1], entry[2], WIDTH))


func _ship_text(sim: Colony) -> String:
	match sim.ship.at:
		Ship.At.SIGHTED:
			return "A ship is coming in now."
		Ship.At.HERE:
			if Lading.is_loading(sim):
				return "The ship waits to be filled with gold ore or lumber, until %s. She has %d of %d loads. Her sailors have eaten %s of your food, and eat %s more every day." % [
					Calendar.text(sim.ship.sails_by), Lading.aboard(sim), sim.ship.hold, Widgets.barrels(sim.ship.eaten), Widgets.barrels(B.SAILORS_EAT)
				]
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
	if sim.ending == Standing.Ending.PLAYING:
		_term.text = "Your term ends on %s, in %s. They judge you when a ship comes, and then." % [
			Calendar.text(B.TERM_DAYS), Widgets.days(B.TERM_DAYS - sim.day())
		]
	else:
		_term.text = "Your term is over. They still write with each ship."


func _write_food_rules(page: VBoxContainer) -> void:
	page.add_child(Widgets.section("Rations"))
	_rations_note = _line("They can be cut once there is a storehouse to give them out from.", WIDTH - BAR)
	Widgets.tint(_rations_note, Widgets.INK_FADED)
	page.add_child(_rations_note)
	for cut: bool in RATIONS:
		rations[cut] = _add_rule(page, RATIONS[cut], func() -> void: rations_cut.emit(cut))
	_meals = _line("", WIDTH - BAR)
	Widgets.tint(_meals, Widgets.INK_FADED)
	page.add_child(_meals)
	page.add_child(Widgets.section("Food that has gone bad"))
	for keep: bool in BAD_FOOD:
		bad_food[keep] = _add_rule(page, BAD_FOOD[keep], func() -> void: bad_food_ruled.emit(keep))


func _write_rules(page: VBoxContainer) -> void:
	page.add_child(Widgets.section("The Sabbath"))
	_sabbath_note = _line("Once there is a chapel.")
	Widgets.tint(_sabbath_note, Widgets.INK_FADED)
	page.add_child(_sabbath_note)
	for keep: bool in SABBATH:
		sabbath[keep] = _add_rule(page, SABBATH[keep], func() -> void: sabbath_ruled.emit(keep))
	page.add_child(Widgets.section("He who does not work shall not eat"))
	_idle_note = _line("Once there is a watch house to see it kept.")
	Widgets.tint(_idle_note, Widgets.INK_FADED)
	page.add_child(_idle_note)
	for on: bool in IDLE:
		idle[on] = _add_rule(page, IDLE[on], func() -> void: idle_ruled.emit(on))


## A button with what it means beside it.
func _add_rule(page: VBoxContainer, words: Array, action: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	var button := Widgets.button(words[0], true)
	button.custom_minimum_size.x = 100
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	row.add_child(button)
	row.add_child(_line(words[1], WIDTH - 112.0 - BAR))
	return button


## How long food lasts on these rations, and the meals that are ready.
func _meals_text(sim: Colony) -> String:
	var text := "There is food for %s at this rate" % Widgets.days(int(Food.days_of_food(sim)))
	if not sim.buildings.any(func(each: Building) -> bool: return each.job() == Defs.Job.COOK):
		return text + ", and no cook fire."
	var days := int(Food.days_of_meals(sim))
	return text + (", with meals ready for %s." % Widgets.days(days) if days > 0 else ", and no meals to spare.")


func _line(text: String, width := WIDTH) -> Label:
	var made := Widgets.paragraph(width)
	made.text = text
	return made
