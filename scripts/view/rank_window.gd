extends "res://scripts/view/modal.gd"
## What the colony is, and what its next rank takes, when the player asks.

signal read

const Colony := preload("res://scripts/sim/colony.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")

const WIDTH := 480.0

var _title: Label
var _next: Label
var _goals: VBoxContainer
var done := Widgets.button("Close")


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_next = Widgets.label("")
	column.add_child(_next)
	_goals = VBoxContainer.new()
	_goals.add_theme_constant_override("separation", 7)
	column.add_child(_goals)
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	column.add_child(done)


func show_next(sim: Colony) -> void:
	_title.text = Widgets.RANKS[Ranks.rank(sim)]
	if not Ranks.goals(sim).is_empty():
		_next.text = Widgets.next_rank(sim) + ", you need all of these at once:"
	else:
		_next.text = "This is as far as it goes." if Ranks.rank(sim) >= Ranks.last(sim) else "See to the objectives first."
	Widgets.fill_goals(_goals, sim, WIDTH)
	visible = true
