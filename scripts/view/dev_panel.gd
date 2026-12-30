extends PanelContainer
## Controls for testing the game: the weather, stores, time and buildings. Only
## made in debug builds, so players never see it.

## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)
signal raid_wanted(size: int, side: Vector2i)  ## From that side of the camp, or any if it is zero.
signal days_skipped(count: int)
## Finish the building in the window, or every site.
signal finish_chosen(all: bool)

const Boats := preload("res://scripts/sim/boats.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const Arrival := preload("res://scripts/sim/arrival.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Pace := preload("res://scripts/view/pace.gd")
const Place := preload("res://scripts/sim/place.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const HEADING_WIDTH := 120.0
const SHORTEST_DAY := 5.0  ## Seconds.
const LONGEST_DAY := 60.0
const SLOWEST_WORK := 50.0  ## Percent of the usual.
const FASTEST_WORK := 400.0
const SLIDER_WIDTH := 220.0
const AMOUNT_WIDTH := 46.0
const HOLDS := {
	Weather.Hold.NONE: "Natural", Weather.Hold.DRY: "Always dry", Weather.Hold.RAIN: "Always rain", Weather.Hold.FROST: "Hard frost",
}

const BELOW := 60.0  ## Kept free under the panel, for the bottom bar.
const YEARS := 3  ## Of the governor's term.
const SHIPS: Array[String] = ["The first supply", "The Phoenix", "The second supply", "The third supply", "Gates"]  ## As in Voyages.JAMESTOWN.
const SIDES: Array[Vector2i] = [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var _made_for := []  ## What sort of game it shows. See refresh().
var _scroll: ScrollContainer
var _list: VBoxContainer
var _events: Dictionary[Button, Callable] = {}  ## Whether each could happen now.
var _people: Label
var _day_slider: HSlider
var _day_length: Label
var _work_slider: HSlider
var _work_text: Label
var _side := 0  ## Which of those raiders come from.
var _from: Button
var _map: Label
var _forecast: Label
var _hold_buttons: Dictionary[int, Button] = {}
var _lumber: Label
var _food: Label
var _catch: Label
var _axes: Label
var _hooks: Label
var _muskets: Label
var _corn: Label
var _seed: Label
var _copper: Label
var _casks: Label
var _tar: Label
var _leaf: Label
var _staves: Label
var _boards: Label
var _meals: Label
var _needs: Button
const PLENTY := ["few", "as usual", "many"]
var _boat: Button
var _plenty: Label  ## When the sturgeon and the geese come next, or are here until.
var _picks_work: Button
var _water: Control
var _cards: Control
var _children: Button
var _women: Button
var _finish_one: Button
var _unlock: Button
var _fighting: Button


func _init() -> void:
	visible = false


## What can happen depends on the game: Jamestown has its real ships, and only aggressive neighbors tell the
## colony to go. What happens once in a game is under its year, and the rest is under any year.
func _make(sim: Colony) -> void:
	for child in get_children():
		child.free()
	_hold_buttons.clear()
	_events.clear()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_add_bar(column, "Testing Jamestown" if sim.ship.is_real else "Testing Survival")
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var edge := MarginContainer.new()  # So that the scroll bar doesn't touch the buttons.
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edge.add_theme_constant_override("margin_right", 10)
	_scroll.add_child(edge)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	edge.add_child(_list)
	_add_pace()
	if sim.ship.is_real:
		_add_jamestown()
	else:
		_add_survival(sim)
	_list.add_child(Widgets.section("Any year"))
	_add_time(sim.ship.is_real)
	_add_goods()
	_add_people()
	_add_neighbors()
	_add_england()


func _add_bar(column: VBoxContainer, text: String) -> void:
	var bar := HBoxContainer.new()
	column.add_child(bar)
	bar.add_child(Widgets.title(text))
	bar.add_child(Widgets.gap())
	_map = Widgets.small()
	bar.add_child(_map)
	var close := Widgets.button("×")
	close.pressed.connect(hide)
	bar.add_child(close)


# --- What happens once -------------------------------------------------------


func _add_jamestown() -> void:
	_list.add_child(Widgets.section(_year_name(0)))
	var may := _row("May 1607")
	_add_event(may, "The first visit", {"type": "dev_visit"}, "A hundred armed men come to see who has landed", Trading.comes_first)
	_add_event(may, "The great attack", {"type": "dev_attack"}, "Two hundred, who burn nothing", _can_attack)
	var june := _row("June 1607")
	_add_event(june, "The sturgeon", {"type": "dev_bring_up", "kind": Warnings.Kind.GLUT}, "An adviser brings up the smokehouse, as he does on 15 June", func(sim: Colony) -> bool: return sim.ship.landings.is_empty() and not Warnings.was_said(sim, Warnings.Kind.GLUT))
	_add_event(june, "Newport sails", {"type": "dev_ship"}, "The ship that brought the colony goes home, and leaves three sows", _can_sail)
	_add_event(june, "Three sows", {"type": "dev_hogs", "count": 3}, "As he leaves them. Again for three more", func(_sim: Colony) -> bool: return true)
	_add_event(_row("Summer 1607"), "A sail to pray under", {"type": "dev_bring_up", "kind": Warnings.Kind.SAIL}, "An adviser brings it up when spirits begin to drop", func(sim: Colony) -> bool: return not Warnings.was_said(sim, Warnings.Kind.SAIL))
	_add_event(_row("September 1607"), "The private store", {"type": "dev_store"}, "Men say that the governor keeps food back, as they said of Wingfield", func(sim: Colony) -> bool: return not PrivateStore.is_asked(sim))
	_add_event(_row("October 1607"), "Clapboard", {"type": "dev_bring_up", "kind": Warnings.Kind.BOARDS}, "A sailor says what London would be glad of", func(sim: Colony) -> bool: return not Warnings.was_said(sim, Warnings.Kind.BOARDS))
	var year := 0
	for i in Voyages.JAMESTOWN.size():
		var when := Calendar.date((int(Voyages.JAMESTOWN[i]["from"]) + int(Voyages.JAMESTOWN[i]["until"])) / 2)
		var its_year := _year_of(when)
		if its_year >= YEARS and year < YEARS:  # The term is up before the last of them.
			_add_term()
		if its_year != year:
			_list.add_child(Widgets.section(_year_name(its_year)))
			year = its_year
		var line := _row("%s %d" % [Calendar.MONTHS[int(when["month"]) - 1], when["year"]])
		_add_event(line, SHIPS[i], {"type": "dev_ship"}, "Comes into sight now. The one before it has to have come and gone", func(sim: Colony) -> bool:
			return sim.ship.at == Ship.At.SEA and sim.ship.landings.size() == i
		)
		if i == 1:
			_add_event(line, "The new men's summer", {"type": "dev_newcomers"}, "An adviser speaks of it. They sicken twice as often until October", func(sim: Colony) -> bool: return Health.count_new(sim) > 0)
		elif i == 2:
			_add_event(line, "Tools go to the ship", {"type": "dev_sailors"}, "Two of them, and an adviser speaks of it", Sailors.keep_her)
		if i == 0:
			_add_event(line, "Fire", {"type": "dev_fire"}, "In the building where most people sleep", _can_burn)
			_add_event(line, "What comes next", {"type": "dev_arrival"}, "One at a time: things to rebuild, gold, smoke up the river, and clearing land", Arrival.is_on)
			_add_event(line, "Meet the Chickahominy", {"type": "dev_meet"}, "Their smoke is seen a month after the ship lands", func(sim: Colony) -> bool:
				return sim.others.values().any(func(each: Neighbors) -> bool: return not each.is_met)
			)


func _add_survival(sim: Colony) -> void:
	_list.add_child(Widgets.section("Year 1"))
	if sim.war.temper == Place.Temper.AGGRESSIVE:
		var may := _row("May")
		_add_event(may, "Told to go", {"type": "dev_warning"}, "They attack about ten days later", func(now: Colony) -> bool:
			return now.war.is_on and now.war.quarrel < 0
		)
		_add_event(may, "The first attack", {"type": "dev_attack"}, "A hundred and ten of them", _can_attack)
	_add_event(_row("June"), "The ship sails", {"type": "dev_ship"}, "The one that brought the colony goes home", _can_sail)
	_add_event(_row("August"), "The first ship", {"type": "dev_ship"}, "Comes into sight now. The rest come about every seven weeks", func(now: Colony) -> bool:
		return now.ship.at == Ship.At.SEA and now.ship.landings.is_empty()
	)
	_list.add_child(Widgets.section("Year 3"))
	_add_term()


func _add_term() -> void:
	_add_event(_row("14 May 1610"), "The term ends", {"type": "dev_term"}, "London judges the governor", func(sim: Colony) -> bool:
		return sim.ending == Standing.Ending.PLAYING and not sim.picks_work
	)


static func _can_attack(sim: Colony) -> bool:
	return sim.war.is_on and sim.war.attacks == 0 and sim.war.battle == null


static func _can_sail(sim: Colony) -> bool:
	return sim.ship.at == Ship.At.HERE and sim.ship.landings.is_empty()


static func _can_burn(sim: Colony) -> bool:
	return not Fire.is_burning(sim) and sim.buildings.any(Fire.can_burn)


## Which year of the governor's term a date is in, from 0. They begin on 14 May.
static func _year_of(when: Dictionary) -> int:
	return int(when["year"]) - B.START_YEAR - int(int(when["month"]) < B.START_MONTH)


static func _year_name(year: int) -> String:
	if year >= YEARS:
		return "After the term"
	return "Year %d, from May %d" % [year + 1, B.START_YEAR + year]


## A button that is shut unless `can`, given the colony, says that it could happen now.
func _add_event(line: HBoxContainer, text: String, order: Dictionary, about: String, can: Callable) -> void:
	var button := _add_button(line, text, func() -> void: ordered.emit(order))
	button.tooltip_text = about
	_events[button] = can


# --- What can happen at any time ---------------------------------------------


## How long a day lasts, kept until the game is closed.
func _add_pace() -> void:
	var line := _row("Seconds a day")
	_day_slider = _add_slider(line, Vector2(SHORTEST_DAY, LONGEST_DAY), 0.5, Pace.seconds_per_day)
	_day_slider.tooltip_text = "At 1×. The other speeds follow it"
	_day_slider.value_changed.connect(func(value: float) -> void:
		Pace.seconds_per_day = value
		_tell_pace()
	)
	_add_button(line, "Reset", func() -> void: _day_slider.value = B.SECONDS_PER_DAY)
	_day_length = Widgets.small()
	_list.add_child(_day_length)
	_tell_pace()

	line = _row("Work speed")
	_work_slider = _add_slider(line, Vector2(SLOWEST_WORK, FASTEST_WORK), 10.0, Pace.work_speed)
	_work_slider.tooltip_text = "Building, felling, cooking, fishing, hunting and all other work, but not walking or carrying"
	_work_slider.value_changed.connect(func(value: float) -> void:
		Pace.work_speed = roundi(value)
		ordered.emit({"type": "dev_work", "percent": roundi(value)})
	)
	_add_button(line, "Usual", func() -> void: _work_slider.value = 100)
	_work_text = Widgets.label()
	line.add_child(_work_text)

	_picks_work = Widgets.button("People choose their own", true)
	_picks_work.tooltip_text = "On trial, for this game. You open and close places, and say how many may work in each. No tools are needed. Meals are plain, good or hearty, and spoiled food is gone at once"
	_picks_work.pressed.connect(func() -> void:
		ordered.emit({"type": "dev_picks_work", "on": _picks_work.button_pressed})
	)
	_row("Work on trial").add_child(_picks_work)


func _add_slider(line: HBoxContainer, ends: Vector2, step: float, value: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = ends.x
	slider.max_value = ends.y
	slider.step = step
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE  # The arrow keys are for the map.
	slider.custom_minimum_size.x = SLIDER_WIDTH
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(slider)
	return slider


func _tell_pace() -> void:
	var minutes := Pace.seconds_per_day / 60.0
	_day_length.text = "%.1f seconds at 1×. Two weeks take %.1f minutes, and a year %d" % [Pace.seconds_per_day, minutes * 14, roundi(minutes * 365)]


func _add_time(is_jamestown: bool) -> void:
	var time := _row("Skip")
	for count: int in [1, 10, 30]:
		_add_button(time, Widgets.days(count), func() -> void: days_skipped.emit(count))
	_plenty = Widgets.label("")
	_row("Coming").add_child(_plenty)
	var sites := _row("Finish")
	_finish_one = _add_button(sites, "This building", func() -> void: finish_chosen.emit(false))
	_add_button(sites, "Every site", func() -> void: finish_chosen.emit(true))
	_add_button(sites, "The plans", func() -> void: ordered.emit({"type": "dev_plans"})).tooltip_text = "The engineer is ready tomorrow with what he is working on"
	_unlock = Widgets.button("Unlock all", true)
	_unlock.tooltip_text = "Everything can be built, though it still has to be paid for"
	_unlock.pressed.connect(func() -> void:
		ordered.emit({"type": "dev_unlock", "on": _unlock.button_pressed})
	)
	sites.add_child(_unlock)
	if not is_jamestown:  # There it is under its month.
		_add_event(_row("Fire"), "Start one", {"type": "dev_fire"}, "In the building where most people sleep", _can_burn)
	var weather := _row("Weather")
	for hold: int in HOLDS:
		var button := Widgets.button(HOLDS[hold], true)
		button.pressed.connect(func() -> void:
			ordered.emit({"type": "dev_weather", "hold": hold})
		)
		weather.add_child(button)
		_hold_buttons[hold] = button
	var sky := _row("")
	_add_button(sky, "Rain in a day", func() -> void: ordered.emit({"type": "dev_bring_rain"}))
	_forecast = Widgets.small()
	sky.add_child(_forecast)


func _add_goods() -> void:
	_lumber = _stock_row("Lumber", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.TIMBER, "count": count})
	)
	_food = _stock_row("Provisions", 50, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.FOOD, "count": count})
	)
	_catch = _stock_row("Fresh catch", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.CATCH, "count": count})
	)
	_axes = _stock_row("Axes", 5, func(count: int) -> void:
		ordered.emit({"type": "dev_axes", "count": count})
	)
	_hooks = _stock_row("Fish hooks", 6, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.HOOKS, "count": count})
	)
	_muskets = _stock_row("Fowling pieces", 4, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.MUSKET, "count": count})
	)
	_corn = _stock_row("Corn", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.CORN, "count": count})
	)
	_seed = _stock_row("Seed corn", 2, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.SEED, "count": count})
	)
	var fields := _row("Corn fields")
	_add_button(fields, "Ripen now", func() -> void: ordered.emit({"type": "dev_ripen"}))
	_copper = _stock_row("Copper", 20, func(count: int) -> void:
		ordered.emit({"type": "dev_copper", "count": count})
	)
	_casks = _stock_row("Casks of ale", 2, func(count: int) -> void:
		ordered.emit({"type": "dev_casks", "count": count})
	)
	_tar = _stock_row("Tar", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_tar", "count": count})
	)
	_leaf = _stock_row("Tobacco", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_leaf", "count": count})
	)
	_staves = _stock_row("Staves", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_staves", "count": count})
	)
	_boards = _stock_row("Clapboard", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_boards", "count": count})
	)
	_meals = _stock_row("Meals", 50, func(count: int) -> void:
		ordered.emit({"type": "dev_meals", "count": count})
	)
	var fish := _row("Fish")
	for percent: int in [100, 40, 0]:
		_add_button(fish, "%d%%" % percent, func() -> void:
			ordered.emit({"type": "dev_fish", "percent": percent})
		)
	var worn := _row("Reliability")
	for percent: int in [100, 50, 0]:
		_add_button(worn, "%d%%" % percent, func() -> void: ordered.emit({"type": "dev_wear", "percent": 100 - percent}))
	_add_button(worn, "Age", func() -> void: ordered.emit({"type": "dev_age", "days": 365})).tooltip_text = "Every building is a year older"
	_add_button(worn, "Break", func() -> void: ordered.emit({"type": "dev_break", "id": 0, "ruin": false})).tooltip_text = "One building breaks down"
	_add_button(worn, "Ruin", func() -> void: ordered.emit({"type": "dev_break", "id": 0, "ruin": true})).tooltip_text = "One building falls in"
	var rats := _row("Rats")
	for count: int in [0, 60, 200]:
		_add_button(rats, str(count), func() -> void:
			ordered.emit({"type": "dev_rats", "count": count})
		).tooltip_text = "In every store with food"


func _add_people() -> void:
	_people = _stock_row("People", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_people", "count": count})
	)
	_add_button(_people.get_parent(), "Bring a family", func() -> void: ordered.emit({"type": "dev_families", "count": 1})).tooltip_text = "A couple, sent from England"
	_women = _add_button(_people.get_parent(), "3 single women", func() -> void: ordered.emit({"type": "dev_women", "count": 3}))
	_children = _add_button(_people.get_parent(), "A birth", func() -> void: ordered.emit({"type": "dev_birth"}))
	_children.tooltip_text = "At a homestead with a couple on it"
	_add_button(_people.get_parent(), "Grow up", func() -> void: ordered.emit({"type": "dev_grow"})).tooltip_text = "Every child is grown, and comes to town"
	_women.tooltip_text = "They marry on Sundays, a month from now, if there is a chapel"
	var hunger := _row("Hunger")
	for days: Array in [["Fed", 0], ["Hungry", 16], ["Starving", 30]]:
		_add_button(hunger, days[0], func() -> void:
			ordered.emit({"type": "dev_hunger", "days": days[1]})
		)
	_needs = Widgets.button("Off", true)
	_needs.tooltip_text = "Nobody gets hungry and no food spoils"
	_needs.pressed.connect(func() -> void:
		ordered.emit({"type": "dev_needs", "on": not _needs.button_pressed})
	)
	hunger.add_child(_needs)
	var morale := _row("Morale")
	for percent: int in [100, 40, 5]:
		_add_button(morale, "%d%%" % percent, func() -> void:
			ordered.emit({"type": "dev_morale", "percent": percent})
		)

	_add_button(_row("Crime"), "Someone steals", func() -> void: ordered.emit({"type": "dev_steal"})).tooltip_text = "They set out for the closest store that nobody guards"
	var health := _row("Sickness")
	for sick: Array in [["All well", 0], ["5 more sick", 5]]:
		_add_button(health, sick[0], func() -> void:
			ordered.emit({"type": "dev_sick", "count": sick[1]})
		)
	_add_button(health, "1 dies", func() -> void: ordered.emit({"type": "dev_kill", "count": 1})).tooltip_text = "And lies there until buried"


func _add_neighbors() -> void:
	var near := _row("Neighbors")
	var water := _row("Clean water")
	_water = water
	_add_button(water, "Find a spring", func() -> void: ordered.emit({"type": "dev_spring"})).tooltip_text = "As if a party had come back from the closest"
	_add_button(water, "Fill the casks", func() -> void: ordered.emit({"type": "dev_water"})).tooltip_text = "Of every water house"
	_add_button(water, "Ambush", func() -> void: ordered.emit({"type": "dev_ambush"})).tooltip_text = "On whoever is carrying water, where nobody guards them"
	_add_button(near, "Visit now", func() -> void: ordered.emit({"type": "dev_visit"}))
	for liked: Array in [["Friends", 90], ["Angry", 10]]:
		_add_button(near, liked[0], func() -> void:
			ordered.emit({"type": "dev_regard", "regard": liked[1]})
		)
	var war := _row("Fighting")
	_fighting = Widgets.button("On", true)
	_fighting.tooltip_text = "Whether there is any in this game"
	_fighting.pressed.connect(func() -> void: ordered.emit({"type": "dev_war", "on": _fighting.button_pressed}))
	war.add_child(_fighting)
	_add_button(war, "Arrows", func() -> void: ordered.emit({"type": "dev_raid"})).tooltip_text = "A few shoot from the long grass"
	_add_button(war, "Drilled", func() -> void: ordered.emit({"type": "dev_drill", "skill": 80}))
	var raids := _row("Raiders")
	for size: int in [3, 15, 30, 120, 200]:
		_add_button(raids, str(size), func() -> void: raid_wanted.emit(size, SIDES[_side])).tooltip_text = "So many come now"
	_from = _add_button(raids, "", func() -> void:
		_side = (_side + 1) % SIDES.size()
		_name_side()
	)
	_from.tooltip_text = "Which side they come from"
	_name_side()
	var town := _row("Their town")
	_add_button(town, "Demand", func() -> void: ordered.emit({"type": "dev_demand"})).tooltip_text = "They come to ask for something"
	_add_button(town, "Weaken", func() -> void: ordered.emit({"type": "dev_fighters", "count": 8})).tooltip_text = "They have 8 men left to fight. If their town burns now, they leave"
	_add_button(town, "Burn", func() -> void: ordered.emit({"type": "dev_burn"})).tooltip_text = "As if you had stormed it"


func _add_england() -> void:
	var ship := _row("Ship")
	_add_button(ship, "Next thing now", func() -> void: ordered.emit({"type": "dev_ship"})).tooltip_text = "It comes into sight, lands or sails"
	_cards = _row("People aboard")
	_add_button(_cards, "Offer to stay", func() -> void: ordered.emit({"type": "dev_cards"})).tooltip_text = "Four to choose from, as when a ship is in and London is pleased"
	for card: int in Cards.SECOND + [Cards.Card.HUNTSMAN, Cards.Card.THATCHER, Cards.Card.CHAPLAIN]:
		_add_button(_cards, Cards.CARDS[card]["trade"].capitalize(), func() -> void: ordered.emit({"type": "dev_card", "card": card})).tooltip_text = "They come to stay"
	_add_button(_cards, "Next rank", func() -> void: ordered.emit({"type": "dev_rank"})).tooltip_text = "From camp to settlement, town and chartered town"
	_add_button(_cards, "Wells go bad", func() -> void: ordered.emit({"type": "dev_wells"})).tooltip_text = "Tomorrow, for good"
	var london := _row("London")
	for thinks: Array in [["Delighted", 85], ["Ill content", 30]]:
		_add_button(london, thinks[0], func() -> void:
			ordered.emit({"type": "dev_reputation", "reputation": thinks[1]})
		)
	var explorers := _row("Explorers")
	_add_button(explorers, "Bring back now", func() -> void: ordered.emit({"type": "dev_return"}))
	_boat = _add_button(explorers, "Shallop", func() -> void: ordered.emit({"type": "dev_boat"}))
	_boat.tooltip_text = "One that is ready to go"
	_add_button(explorers, "Show the whole map", func() -> void: ordered.emit({"type": "dev_reveal"}))


## `can_finish` is whether the window shows a building that isn't finished.
func refresh(sim: Colony, can_finish: bool) -> void:
	if not visible:
		return
	var kind := [sim.ship.is_real, sim.war.temper]
	if _made_for != kind:
		_made_for = kind
		_make(sim)
	var room := get_viewport_rect().size.y - global_position.y - _scroll.position.y - BELOW
	_scroll.custom_minimum_size.y = minf(room, _list.get_combined_minimum_size().y)
	reset_size()
	for button in _events:
		button.disabled = not _events[button].call(sim)
	_map.text = "Map %d" % sim.rng.seed
	_work_slider.set_value_no_signal(sim.work_speed)
	_work_text.text = "%d%%" % sim.work_speed
	for hold in _hold_buttons:
		_hold_buttons[hold].set_pressed_no_signal(hold == sim.weather.hold)
	var days := sim.weather.ticks_left / float(B.TICKS_PER_DAY)
	_forecast.text = ""
	if sim.weather.hold == Weather.Hold.NONE:
		_forecast.text = ("dry in %.1f days" if sim.weather.raining else "rain in %.1f days") % days
	_lumber.text = str(Construction.lumber_to_spare(sim))
	_food.text = str(sim.total_stored(B.Good.FOOD))
	_catch.text = str(sim.total_stored(B.Good.CATCH))
	_water.visible = not sim.picks_work
	_cards.visible = sim.picks_work
	_women.visible = sim.picks_work
	_axes.get_parent().visible = not sim.picks_work
	_hooks.get_parent().visible = not sim.picks_work
	_muskets.get_parent().visible = not sim.picks_work
	_axes.text = str(Tools.total(sim, B.Good.AXE))
	_hooks.text = str(Tools.total(sim, B.Good.HOOKS))
	_muskets.text = str(Tools.total(sim, B.Good.MUSKET))
	_corn.text = str(sim.total_stored(B.Good.CORN))
	_seed.text = str(sim.seeds.min() if sim.picks_work else sim.total_stored(B.Good.SEED))
	_copper.text = str(sim.copper)
	_staves.text = str(sim.staves)
	_casks.text = str(sim.casks)
	_casks.get_parent().visible = sim.picks_work
	_tar.text = str(sim.tar)
	_tar.get_parent().visible = sim.picks_work
	_leaf.text = str(sim.leaf)
	_leaf.get_parent().visible = sim.picks_work
	_boards.text = str(sim.clapboard)
	_people.text = str(sim.settlers.size())
	_meals.text = str(Food.meals_ready(sim))
	_needs.set_pressed_no_signal(sim.needs_off)
	_picks_work.set_pressed_no_signal(sim.picks_work)
	_plenty.get_parent().visible = sim.picks_work
	_boat.visible = Boats.is_needed(sim)
	var run := Plenty.sturgeon(sim, sim.day())
	var geese := Plenty.geese(sim, sim.day())
	if run.until <= sim.day():
		run = Plenty.sturgeon(sim, sim.day() + 200)
	if geese.until <= sim.day():
		geese = Plenty.geese(sim, sim.day() + 200)
	_plenty.text = "Sturgeon from %s to %s, %s\nGeese from %s to %s, %s" % [
		Calendar.text(run.from), Calendar.text(run.until), PLENTY[run.size], Calendar.text(geese.from), Calendar.text(geese.until), PLENTY[geese.size],
	]
	_finish_one.disabled = not can_finish
	_unlock.set_pressed_no_signal(sim.unlock_all)
	_fighting.set_pressed_no_signal(sim.war.is_on)


func _row(text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	var heading := Widgets.label(text)
	heading.custom_minimum_size.x = HEADING_WIDTH
	Widgets.tint(heading, Widgets.INK_FADED)
	line.add_child(heading)
	_list.add_child(line)
	return line


## Returns the label for how much there is.
func _stock_row(text: String, step: int, change: Callable) -> Label:
	var line := _row(text)
	var amount := Widgets.label()
	amount.custom_minimum_size.x = AMOUNT_WIDTH
	line.add_child(amount)
	_add_button(line, "−%d" % step, change.bind(-step))
	_add_button(line, "+%d" % step, change.bind(step))
	return amount


func _add_button(line: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Widgets.button(text)
	button.pressed.connect(action)
	line.add_child(button)
	return button


func _name_side() -> void:
	_from.text = "From anywhere" if _side == 0 else "From the %s" % Widgets.COMPASS[SIDES[_side]].trim_suffix("ward")
