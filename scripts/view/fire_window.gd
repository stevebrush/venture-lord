extends "res://scripts/view/modal.gd"
## The town is on fire: where it began, what it could reach, and which of those to save with
## the people there are to carry water. Stops the game, with the fire in sight beside it.

signal fought(saved: Array)  ## The ids to keep wet.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fire := preload("res://scripts/sim/fire.gd")

const WIDTH := 480.0
const STATE_WIDTH := 130.0
const SHADE := 0.2
const FROM := 0.40  ## How far across the screen the window's side of it begins.

var boxes: Dictionary[int, CheckBox] = {}
var _states: Dictionary[int, Label] = {}
var _title: Label
var _text: Label
var _heading: Control
var _list: VBoxContainer
var _done: Button
var _sim: Colony


func _init() -> void:
	super()
	shade.color.a = SHADE
	middle.anchor_left = FROM
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_text = Widgets.paragraph(WIDTH)
	column.add_child(_text)
	_heading = Widgets.section("What will you save?")
	column.add_child(_heading)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	column.add_child(_list)
	_done = Widgets.button("")
	_done.custom_minimum_size.x = 150
	_done.size_flags_horizontal = Control.SIZE_SHRINK_END
	_done.pressed.connect(func() -> void: fought.emit(chosen()))
	column.add_child(_done)


func chosen() -> Array[int]:
	var ids: Array[int] = []
	for id in boxes:
		if boxes[id].button_pressed:
			ids.append(id)
	return ids


func open(sim: Colony) -> void:
	_sim = sim
	var first := sim.building_by_id(sim.fire["first"])
	var there := Fire.at_risk(sim)
	var name := first.title().to_lower()
	var is_raid: bool = sim.fire["by_raiders"]
	_title.text = "Fire at the %s" % name
	var hands := Fire.hands(sim)
	var most := Fire.can_save(sim)
	var words := "Its thatch has caught from the hearth, and nobody can save it. "
	if is_raid:
		var also: Array = sim.fire["also"].map(func(id: int) -> String: return "the " + sim.building_by_id(id).title().to_lower())
		words = "The raiders put a torch to %s, and nobody can save %s. " % [" and ".join(["it"] + also), "it" if also.is_empty() else "them"]
	if there.is_empty():
		words += "Nothing else stands close enough for the fire to reach."
	else:
		words += "It will spread to the roofs beside it, but not past one that is kept wet. You have %s fit to carry water, and each roof takes %d: enough for %s." % [
			Widgets.people(hands), B.FIRE_HANDS, "none of them" if most == 0 else ("all of them" if most >= there.size() else str(most))
		]
	_text.text = words
	_heading.visible = not there.is_empty()
	_done.text = "Let it burn" if there.is_empty() or most == 0 else "Fetch water"
	boxes.clear()
	_states.clear()
	Widgets.clear(_list)
	for building in there:
		_add(building, sim.fire["saved"].has(building.id))
	_refresh()
	visible = true


func _add(building: Building, is_saved: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_list.add_child(row)
	var box := CheckBox.new()
	box.text = building.title() + _inside(building)
	box.button_pressed = is_saved
	box.custom_minimum_size.x = WIDTH - STATE_WIDTH - 10.0
	box.toggled.connect(func(_on: bool) -> void: _refresh())
	row.add_child(box)
	var state := Widgets.label()
	state.custom_minimum_size.x = STATE_WIDTH
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(state)
	boxes[building.id] = box
	_states[building.id] = state


## What would go with it.
func _inside(building: Building) -> String:
	var things: Array[String] = []
	var living := _sim.settlers.filter(func(each: Object) -> bool: return each.home == building.id).size()
	if living > 0:
		things.append("%s live there" % Widgets.people(living) if living > 1 else "1 person lives there")
	if building.food() > 0:
		things.append("%s of food" % Widgets.barrels(building.food()))
	return "" if things.is_empty() else ": " + " and ".join(things)


## What would come of the choice as it is now.
func _refresh() -> void:
	var saved := chosen()
	var burning := Fire.spread(_sim, _sim.building_by_id(_sim.fire["first"]), saved).map(func(each: Array) -> int: return each[0])
	for id in boxes:
		boxes[id].disabled = not boxes[id].button_pressed and saved.size() >= Fire.can_save(_sim)
		var will_burn := burning.has(id)
		_states[id].text = "Will burn" if will_burn else ("Kept wet" if saved.has(id) else "Out of its reach")
		Widgets.tint(_states[id], Widgets.WAX if will_burn else Widgets.LEAF)
