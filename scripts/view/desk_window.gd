extends "res://scripts/view/float_window.gd"
## The governor's desk: the orders from London, the rules the colony lives by,
## and what the advisers think.

signal rations_set(ration: B.Ration)

enum Tab { ORDERS, RULES, ADVICE }

const Advice := preload("res://scripts/view/advice.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Orders := preload("res://scripts/sim/orders.gd")

const TABS := {Tab.ORDERS: "Orders", Tab.RULES: "Rules", Tab.ADVICE: "Advice"}
const WIDTH := 460.0
const HEIGHT := 316.0
const ORDERS := {
	Orders.Order.STOREHOUSE: "Raise a storehouse for the common stores, before any man builds for himself.",
	Orders.Order.COUNTRY: "Learn what people live in that country, and give them no cause to be your enemies.",
	Orders.Order.FISHERY: "Put men to fishing, so that you do not live out of our barrels alone.",
	Orders.Order.HOUSES: "See every man under a roof before the winter.",
}
const RATIONS := {
	B.Ration.FULL: ["Full", "Everyone eats as much as they need."],
	B.Ration.SHORT: ["Short", "Food lasts longer. People grumble, and slowly grow hungry."],
	B.Ration.STARVATION: ["Starvation", "Food lasts longest. People lose heart, and in the end die of it."],
}

var rations: Dictionary[int, Button] = {}

var _tab := Tab.ORDERS
var _tabs: Dictionary[int, Button] = {}
var _pages: Dictionary[int, VBoxContainer] = {}
var _marks: Dictionary[int, TextureRect] = {}  ## Order to the tick beside it.
var _meals: Label
var _advice: Array[Label] = []


func _init() -> void:
	super(false, Vector2(SIDE, TOP))
	_title.text = "Governor's desk"
	_tabs = Widgets.tabs(body, TABS, func(tab: int) -> void: _tab = tab as Tab)
	for tab: int in TABS:
		var page := VBoxContainer.new()
		page.custom_minimum_size = Vector2(WIDTH, HEIGHT)
		page.add_theme_constant_override("separation", 10)
		body.add_child(page)
		_pages[tab] = page
	_write_letter(_pages[Tab.ORDERS])
	_write_rules(_pages[Tab.RULES])
	for i in Advice.MOST:
		_advice.append(Widgets.paragraph(WIDTH))
		_pages[Tab.ADVICE].add_child(_advice[i])


func refresh(sim: Colony) -> void:
	if not visible:
		return
	stay_on_screen()
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
		_pages[tab].visible = tab == _tab
	match _tab:
		Tab.ORDERS:
			for order in _marks:
				_marks[order].texture = Widgets.icon("box_ticked" if Orders.is_met(sim, order) else "box")
		Tab.RULES:
			for ration in rations:
				rations[ration].set_pressed_no_signal(ration == sim.ration)
			_meals.text = _meals_text(sim)
		Tab.ADVICE:
			var said := Advice.for_colony(sim)
			for i in _advice.size():
				_advice[i].visible = i < said.size()
				if i < said.size():
					_advice[i].text = Widgets.says(said[i][0], said[i][1])


func _write_letter(page: VBoxContainer) -> void:
	page.add_child(_line("To the governor, from the Council in London."))
	page.add_child(_line("We have sent you out with a hundred men and what provisions could be got. Keep them alive and in good order, and above all see to these things:"))
	for order: int in ORDERS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		page.add_child(row)
		_marks[order] = Widgets.picture()
		_marks[order].size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(_marks[order])
		row.add_child(_line(ORDERS[order], WIDTH - Widgets.ICON_SIZE - 10.0))
	page.add_child(_line("Remember that others have put their money into this voyage, and will ask what came of it."))


func _write_rules(page: VBoxContainer) -> void:
	page.add_child(Widgets.section("Rations"))
	for ration: int in RATIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		page.add_child(row)
		var button := Widgets.button(RATIONS[ration][0], true)
		button.custom_minimum_size.x = 100
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: rations_set.emit(ration as B.Ration))
		row.add_child(button)
		rations[ration] = button
		row.add_child(_line(RATIONS[ration][1], WIDTH - 112.0))
	_meals = _line("")
	Widgets.tint(_meals, Widgets.INK_FADED)
	page.add_child(_meals)


## How long food lasts on these rations, and the meals that are ready.
func _meals_text(sim: Colony) -> String:
	var text := "There is food for %s at this rate" % Widgets.days(int(sim.days_of_food()))
	if not sim.buildings.any(func(each: Building) -> bool: return each.job() == Defs.Job.COOK):
		return text + ", and no cook fire."
	var days := int(sim.days_of_meals())
	return text + (", with meals ready for %s." % Widgets.days(days) if days > 0 else ", and no meals to spare.")


func _line(text: String, width := WIDTH) -> Label:
	var made := Widgets.paragraph(width)
	made.text = text
	return made
