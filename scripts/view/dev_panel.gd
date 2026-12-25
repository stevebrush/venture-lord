extends PanelContainer
## Controls for testing the game: the weather, stores, time and buildings. Only
## made in debug builds, so players never see it.

## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)
signal raid_wanted(size: int, side: Vector2i)  ## From that side of the camp, or any if it is zero.
signal days_skipped(count: int)
## Finish the building in the window, or every site.
signal finish_chosen(all: bool)

const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Food := preload("res://scripts/sim/food.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const HEADING_WIDTH := 84.0
const AMOUNT_WIDTH := 46.0
const HOLDS := {
	Weather.Hold.NONE: "Natural", Weather.Hold.DRY: "Always dry", Weather.Hold.RAIN: "Always rain", Weather.Hold.FROST: "Hard frost",
}

const SIDES: Array[Vector2i] = [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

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
var _staves: Label
var _boards: Label
var _meals: Label
var _needs: Button
var _finish_one: Button
var _unlock: Button
var _fighting: Button


func _init() -> void:
	visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)

	var bar := HBoxContainer.new()
	column.add_child(bar)
	bar.add_child(Widgets.title("Testing"))
	bar.add_child(Widgets.gap())
	_map = Widgets.small()
	bar.add_child(_map)
	var close := Widgets.button("×")
	close.pressed.connect(hide)
	bar.add_child(close)

	var weather := _row(column, "Weather")
	for hold: int in HOLDS:
		var button := Widgets.button(HOLDS[hold], true)
		button.pressed.connect(func() -> void:
			ordered.emit({"type": "dev_weather", "hold": hold})
		)
		weather.add_child(button)
		_hold_buttons[hold] = button
	var sky := _row(column, "")
	_add_button(sky, "Rain in a day", func() -> void: ordered.emit({"type": "dev_bring_rain"}))
	_forecast = Widgets.small()
	sky.add_child(_forecast)

	_lumber = _stock_row(column, "Lumber", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.TIMBER, "count": count})
	)
	_food = _stock_row(column, "Provisions", 50, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.FOOD, "count": count})
	)
	_catch = _stock_row(column, "Fresh catch", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.CATCH, "count": count})
	)
	_axes = _stock_row(column, "Axes", 5, func(count: int) -> void:
		ordered.emit({"type": "dev_axes", "count": count})
	)
	_hooks = _stock_row(column, "Fish hooks", 6, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.HOOKS, "count": count})
	)
	_muskets = _stock_row(column, "Fowling pieces", 4, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.MUSKET, "count": count})
	)

	_corn = _stock_row(column, "Corn", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.CORN, "count": count})
	)
	_seed = _stock_row(column, "Seed corn", 2, func(count: int) -> void:
		ordered.emit({"type": "dev_stock", "good": B.Good.SEED, "count": count})
	)
	var fields := _row(column, "Corn fields")
	_add_button(fields, "Ripen now", func() -> void: ordered.emit({"type": "dev_ripen"}))
	_copper = _stock_row(column, "Copper", 20, func(count: int) -> void:
		ordered.emit({"type": "dev_copper", "count": count})
	)
	_staves = _stock_row(column, "Staves", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_staves", "count": count})
	)
	_boards = _stock_row(column, "Clapboard", 10, func(count: int) -> void:
		ordered.emit({"type": "dev_boards", "count": count})
	)
	var near := _row(column, "Neighbors")
	_add_button(near, "Visit now", func() -> void: ordered.emit({"type": "dev_visit"}))
	for liked: Array in [["Friends", 90], ["Angry", 10]]:
		_add_button(near, liked[0], func() -> void:
			ordered.emit({"type": "dev_regard", "regard": liked[1]})
		)
	_add_button(near, "Meet the rest", func() -> void: ordered.emit({"type": "dev_meet"})).tooltip_text = "Those past the edge of the map"
	var war := _row(column, "Fighting")
	_fighting = Widgets.button("On", true)
	_fighting.tooltip_text = "Whether there is any in this game"
	_fighting.pressed.connect(func() -> void: ordered.emit({"type": "dev_war", "on": _fighting.button_pressed}))
	war.add_child(_fighting)
	_add_button(war, "Arrows", func() -> void: ordered.emit({"type": "dev_raid"})).tooltip_text = "A few shoot from the long grass"
	_add_button(war, "Drilled", func() -> void: ordered.emit({"type": "dev_drill", "skill": 80}))
	var raids := _row(column, "Raiders")
	for size: int in [3, 30, 200]:
		_add_button(raids, str(size), func() -> void: raid_wanted.emit(size, SIDES[_side])).tooltip_text = "So many come now"
	_from = _add_button(raids, "", func() -> void:
		_side = (_side + 1) % SIDES.size()
		_name_side()
	)
	_from.tooltip_text = "Which side they come from"
	_name_side()
	var town := _row(column, "Their town")
	_add_button(town, "Demand", func() -> void: ordered.emit({"type": "dev_demand"})).tooltip_text = "They come to ask for something"
	_add_button(town, "Weaken", func() -> void: ordered.emit({"type": "dev_fighters", "count": 10})).tooltip_text = "They have 10 men left to fight. If their town burns now, they leave"
	_add_button(town, "Burn", func() -> void: ordered.emit({"type": "dev_burn"})).tooltip_text = "As if you had stormed it"
	var ship := _row(column, "Ship")
	_add_button(ship, "Next thing now", func() -> void: ordered.emit({"type": "dev_ship"})).tooltip_text = "It comes into sight, lands or sails"
	_add_button(ship, "Fire", func() -> void: ordered.emit({"type": "dev_fire"})).tooltip_text = "Sets the first home alight"
	var london := _row(column, "London")
	for thinks: Array in [["Delighted", 85], ["Ill content", 30]]:
		_add_button(london, thinks[0], func() -> void:
			ordered.emit({"type": "dev_reputation", "reputation": thinks[1]})
		)
	_add_button(london, "End the term", func() -> void: ordered.emit({"type": "dev_term"}))
	var explorers := _row(column, "Explorers")
	_add_button(explorers, "Bring back now", func() -> void: ordered.emit({"type": "dev_return"}))
	_add_button(explorers, "Shallop", func() -> void: ordered.emit({"type": "dev_boat"})).tooltip_text = "One that is ready to go"
	_add_button(explorers, "Show the whole map", func() -> void: ordered.emit({"type": "dev_reveal"}))
	_meals = _stock_row(column, "Meals", 50, func(count: int) -> void:
		ordered.emit({"type": "dev_meals", "count": count})
	)
	var fish := _row(column, "Fish")
	for percent: int in [100, 40, 0]:
		_add_button(fish, "%d%%" % percent, func() -> void:
			ordered.emit({"type": "dev_fish", "percent": percent})
		)
	var rats := _row(column, "Rats")
	for count: int in [0, 60, 200]:
		_add_button(rats, str(count), func() -> void:
			ordered.emit({"type": "dev_rats", "count": count})
		).tooltip_text = "In every store with food"
	_add_button(rats, "Bring a family", func() -> void: ordered.emit({"type": "dev_families", "count": 1})).tooltip_text = "A couple, sent from England"
	var people := _row(column, "Hunger")
	for days: Array in [["Fed", 0], ["Hungry", 16], ["Starving", 30]]:
		_add_button(people, days[0], func() -> void:
			ordered.emit({"type": "dev_hunger", "days": days[1]})
		)
	_needs = Widgets.button("Off", true)
	_needs.tooltip_text = "Nobody gets hungry and no food spoils"
	_needs.pressed.connect(func() -> void:
		ordered.emit({"type": "dev_needs", "on": not _needs.button_pressed})
	)
	people.add_child(_needs)
	var morale := _row(column, "Morale")
	for percent: int in [100, 40, 5]:
		_add_button(morale, "%d%%" % percent, func() -> void:
			ordered.emit({"type": "dev_morale", "percent": percent})
		)

	var health := _row(column, "Sickness")
	for sick: Array in [["All well", 0], ["5 more sick", 5]]:
		_add_button(health, sick[0], func() -> void:
			ordered.emit({"type": "dev_sick", "count": sick[1]})
		)
	_add_button(health, "1 dies", func() -> void: ordered.emit({"type": "dev_kill", "count": 1}))

	var time := _row(column, "Skip")
	for count: int in [1, 10, 30]:
		_add_button(time, Widgets.days(count), func() -> void: days_skipped.emit(count))
	var sites := _row(column, "Finish")
	_finish_one = _add_button(sites, "This building", func() -> void: finish_chosen.emit(false))
	_add_button(sites, "Every site", func() -> void: finish_chosen.emit(true))
	_add_button(sites, "The plans", func() -> void: ordered.emit({"type": "dev_plans"})).tooltip_text = "The engineer is ready tomorrow with what he is working on"
	_unlock = Widgets.button("Unlock all", true)
	_unlock.tooltip_text = "Everything can be built, though it still has to be paid for"
	_unlock.pressed.connect(func() -> void:
		ordered.emit({"type": "dev_unlock", "on": _unlock.button_pressed})
	)
	sites.add_child(_unlock)


## `can_finish` is whether the window shows a building that isn't finished.
func refresh(sim: Colony, can_finish: bool) -> void:
	if not visible:
		return
	_map.text = "Map %d" % sim.rng.seed
	for hold in _hold_buttons:
		_hold_buttons[hold].set_pressed_no_signal(hold == sim.weather.hold)
	var days := sim.weather.ticks_left / float(B.TICKS_PER_DAY)
	_forecast.text = ""
	if sim.weather.hold == Weather.Hold.NONE:
		_forecast.text = ("dry in %.1f days" if sim.weather.raining else "rain in %.1f days") % days
	_lumber.text = str(Construction.lumber_to_spare(sim))
	_food.text = str(sim.total_stored(B.Good.FOOD))
	_catch.text = str(sim.total_stored(B.Good.CATCH))
	_axes.text = str(Tools.total(sim, B.Good.AXE))
	_hooks.text = str(Tools.total(sim, B.Good.HOOKS))
	_muskets.text = str(Tools.total(sim, B.Good.MUSKET))
	_corn.text = str(sim.total_stored(B.Good.CORN))
	_seed.text = str(sim.total_stored(B.Good.SEED))
	_copper.text = str(sim.copper)
	_staves.text = str(sim.staves)
	_boards.text = str(sim.clapboard)
	_meals.text = str(Food.meals_ready(sim))
	_needs.set_pressed_no_signal(sim.needs_off)
	_finish_one.disabled = not can_finish
	_unlock.set_pressed_no_signal(sim.unlock_all)
	_fighting.set_pressed_no_signal(sim.war.is_on)


func _row(column: VBoxContainer, text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	var heading := Widgets.label(text)
	heading.custom_minimum_size.x = HEADING_WIDTH
	Widgets.tint(heading, Widgets.INK_FADED)
	line.add_child(heading)
	column.add_child(line)
	return line


## Returns the label for how much there is.
func _stock_row(column: VBoxContainer, text: String, step: int, change: Callable) -> Label:
	var line := _row(column, text)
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
