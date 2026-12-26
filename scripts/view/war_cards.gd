extends VBoxContainer
## What the Explore window has about fighting: marching on the neighbors' town for corn or to burn
## it, and making peace with them.

## Something for the sim to do. See War.apply().
signal ordered(command: Dictionary)

const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Town := preload("res://scripts/sim/town.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

var demand: Button
var seize: Button
var burn: Button
var pay: Button
var give_back: Button
var _sizes: Dictionary[int, Button] = {}
var _count: int = W.MARCHERS[0]
var _marching: VBoxContainer
var _title: Label
var _cost: Label
var _problem: Label
var _peace: VBoxContainer
var _asked: Label


func _init(width: float) -> void:
	add_theme_constant_override("separation", 8)
	_marching = _column()
	var line := HBoxContainer.new()
	_marching.add_child(line)
	_title = Widgets.label()
	_title.add_theme_font_size_override("font_size", 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_title)
	for count in W.MARCHERS:
		_sizes[count] = Widgets.button("%d men" % count, true)
		_sizes[count].pressed.connect(func() -> void: _count = count)
		line.add_child(_sizes[count])
	_cost = Widgets.paragraph(width)
	_marching.add_child(_cost)
	_problem = Widgets.paragraph(width)
	_marching.add_child(_problem)
	var orders := HBoxContainer.new()
	orders.add_theme_constant_override("separation", 10)
	_marching.add_child(orders)
	demand = _order(orders, "Demand corn", func() -> Dictionary: return {"type": "march", "aim": Expedition.Aim.DEMAND, "count": _count})
	demand.tooltip_text = "They may give some, to be rid of you. They won't forget it"
	seize = _order(orders, "Seize corn", func() -> Dictionary: return {"type": "march", "aim": Expedition.Aim.SEIZE, "count": _count})
	seize.tooltip_text = "Fight for it. They will never forgive it, and others will hear"
	burn = _order(orders, "Burn the town", func() -> Dictionary: return {"type": "march", "aim": Expedition.Aim.BURN, "count": _count})
	burn.tooltip_text = "They will build it again, if enough of them are left. If not, they will go, and nobody will trade with you here. They have friends who will hear of it"
	_marching.add_child(HSeparator.new())

	_peace = _column()
	var heading := Widgets.label("Make peace")
	heading.add_theme_font_size_override("font_size", 17)
	_peace.add_child(heading)
	_asked = Widgets.paragraph(width)
	_peace.add_child(_asked)
	var terms := HBoxContainer.new()
	terms.add_theme_constant_override("separation", 10)
	_peace.add_child(terms)
	pay = _order(terms, "", func() -> Dictionary: return {"type": "make_peace", "in_corn": false})
	give_back = _order(terms, "", func() -> Dictionary: return {"type": "make_peace", "in_corn": true})
	_peace.add_child(HSeparator.new())


func _column() -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", 5)
	add_child(made)
	return made


func _order(line: HBoxContainer, text: String, command: Callable) -> Button:
	var button := Widgets.button(text)
	button.pressed.connect(func() -> void: ordered.emit(command.call()))
	line.add_child(button)
	return button


func refresh(sim: Colony) -> void:
	var is_marching := Exploring.party_to(sim, Expedition.Goal.TOWN) != null  # Its own card says so.
	_marching.visible = sim.neighbors.is_met and Town.stands(sim) and not Militia.bulwarks(sim).is_empty() and not is_marching
	if _marching.visible:
		_title.text = "March on the %s" % sim.neighbors.people()["name"]
		for count in _sizes:
			_sizes[count].set_pressed_no_signal(count == _count)
		var problem := War.march_problem(sim, _count)
		var is_known := problem == "" or War.march_food(sim, _count) > 0
		_cost.text = "%d armed men%s for about %s, and %s of food. The colony is without them." % [_count, "" if War.goes_by_boat(sim, _count) else ", on foot,", Widgets.days(War.march_days(sim, _count)), Widgets.barrels(War.march_food(sim, _count))] if is_known else ""
		_problem.text = problem
		_problem.visible = problem != ""
		Widgets.tint(_problem, Widgets.WAX)
		demand.disabled = problem != ""
		seize.disabled = problem != ""
		burn.disabled = problem != ""
	_peace.visible = War.wants_peace(sim)
	if _peace.visible:
		_asked.text = "The %s hold it against you that blood was spilled. They would let it rest for a price." % sim.neighbors.people()["name"]
		pay.text = "Give %d copper" % War.peace_price(sim, false)
		pay.disabled = War.peace_problem(sim, false) != ""
		pay.tooltip_text = War.peace_problem(sim, false)
		give_back.visible = War.peace_price(sim, true) > 0
		give_back.text = "Give back %s of corn" % Widgets.barrels(War.peace_price(sim, true))
		give_back.disabled = War.peace_problem(sim, true) != ""
		give_back.tooltip_text = War.peace_problem(sim, true)
