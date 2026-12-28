extends "res://scripts/view/modal.gd"
## Why food goes bad, and what can be done about it, opened from beside the button that clears
## bad barrels out. It only names buildings that the player can have by now.

signal closed

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Research := preload("res://scripts/sim/research.gd")

const WIDTH := 500.0
const PICTURE := 26.0

var _column: VBoxContainer
var _rows: VBoxContainer
var _done: Button


func _init() -> void:
	super()
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	panel.add_child(_column)
	_column.add_child(Widgets.title("Why food goes bad"))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_column.add_child(_rows)
	_done = Widgets.button("Okay")
	_done.custom_minimum_size.x = 130
	_done.size_flags_horizontal = Control.SIZE_SHRINK_END
	_done.pressed.connect(func() -> void: closed.emit())
	_column.add_child(_done)


func open(sim: Colony) -> void:
	Widgets.clear(_rows)
	var lost := so_far(sim)
	if lost != "":
		_rows.add_child(Widgets.small(lost))
	_rows.add_child(Widgets.section("What causes it"))
	for each: Array in causes(sim):
		_say(each[0], each[1])
	_rows.add_child(Widgets.section("What you can do"))
	for each: Array in remedies(sim):
		_say(each[0], each[1])
	visible = true


## What has gone bad since the landing, so that it is plain which food is the trouble.
static func so_far(sim: Colony) -> String:
	if sim.catch_gone_bad + sim.barrels_gone_bad == 0:
		return ""
	return "Gone bad so far: %s of fish and meat, and %s of other food" % [Widgets.barrels(sim.catch_gone_bad), Widgets.barrels(sim.barrels_gone_bad)]


## Each with the thing to show beside it.
static func causes(sim: Colony) -> Array[Array]:
	if sim.picks_work:
		return [
			[B.Good.CATCH, "Fresh fish and meat don't keep in any store."],
			[B.Good.FOOD, "Other food lasts for months under a roof, but not in the open, nor in the damp beside a marsh."],
			[B.Good.BAD, "Rats, leaking roofs and the unburied dead cost food too."],
		]
	return [
		[B.Good.BAD_CATCH, "Fresh fish and meat go bad within days in any store. Nothing goes bad at a cook fire or kitchen."],
		[B.Good.BAD, "Other food lasts for months under a roof, but not on open ground, and rain is worse. Marsh makes a storehouse damp."],
		[B.Good.BAD_CORN, "A bad barrel turns the ones beside it. So do the unburied dead."],
	]


static func remedies(sim: Colony) -> Array[Array]:
	var said: Array[Array] = []
	if sim.picks_work:
		said.append([B.Good.FOOD, "Keep food in storehouses on dry ground, and not all in one."])
	else:
		said.append([B.Good.CATCH, "Don't catch more fish and meat than your cooks can use. They always take it first."])
		said.append([B.Good.FOOD, "Keep the rest in a storehouse on dry ground, away from marsh."])
		said.append([B.Good.BAD, "People throw out bad barrels every day, before the rot spreads."])
	if _can_have(sim, Defs.SMOKEHOUSE):
		said.append([B.Good.CATCH, "Smoke the fish and meat that are left over, and they will keep."])
	if _can_have(sim, Defs.COOPERAGE):
		said.append([B.Good.FOOD, "Build a cooperage near the stores. Tight casks halve the rot in all but fresh food."])
	return said


## Whether there is one, or it could be built or worked out by now.
static func _can_have(sim: Colony, kind: String) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.kind == kind) or Construction.waits_for(sim, kind) == Defs.Unlock.NONE or Research.is_suggested(sim, kind)


func _say(good: int, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var image := TextureRect.new()
	image.texture = InventoryView.picture(good)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.custom_minimum_size = Vector2.ONE * PICTURE
	image.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(image)
	var words := Widgets.paragraph(WIDTH - PICTURE - 10.0)
	words.text = text
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	_rows.add_child(row)
