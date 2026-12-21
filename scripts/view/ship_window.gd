extends "res://scripts/view/modal.gd"
## A ship from England is in: how the orders stood, what it has brought, and what
## London wants next. Covers everything else until the player has read it.

signal read

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Orders := preload("res://scripts/sim/orders.gd")

const WIDTH := 500.0
## What the Council makes of how many orders were carried out.
const VERDICTS := [
	"None of it has been done. London will not thank you, and the next ship will bring little.",
	"Little of it has been done. The next ship won't bring much.",
	"Half of it has been done. The next ship will bring a fair amount.",
	"Most of it has been done. London will be pleased, and send well.",
	"All of it has been done. London will be delighted, and send all it can.",
]

var _column: VBoxContainer


func _init() -> void:
	super()
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 7)
	panel.add_child(_column)


## `landing` is one of Ship.landings.
func open(sim: Colony, landing: Dictionary) -> void:
	Widgets.clear(_column)
	_column.add_child(Widgets.title("A ship from England"))
	_column.add_child(Widgets.section("Your orders"))
	for order: int in landing["met"] + landing["missed"]:
		_column.add_child(Widgets.order_row(order, landing["met"].has(order), "", WIDTH))
	_say(VERDICTS[landing["met"].size()])
	_column.add_child(Widgets.section("What it has brought"))
	_say("%s of food, %d axes, %d sets of fish hooks, %d pieces of copper and %d new settlers." % [
		Widgets.barrels(landing["food"]), landing["axes"], landing["hooks"], landing["copper"], landing["people"]
	])
	_say("It is all at the landing place, and won't keep there. The settlers have nowhere to live yet.")
	_column.add_child(Widgets.section("New orders from the Council"))
	for order in Orders.current(sim):
		_column.add_child(Widgets.order_row(order, Orders.is_met(sim, order), "", WIDTH))
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	_column.add_child(done)
	visible = true


func _say(text: String) -> void:
	var line := Widgets.paragraph(WIDTH)
	line.text = text
	_column.add_child(line)
