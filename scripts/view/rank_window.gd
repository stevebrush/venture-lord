extends "res://scripts/view/modal.gd"
## Stops the game when the colony has a new rank: what that brings, and what the next one takes.

signal read

const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")

const WIDTH := 480.0

var _title: Label
var _brings: Label
var _building: Unlocked
var _next: Label
var _goals: VBoxContainer


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_brings = Widgets.paragraph(WIDTH)
	column.add_child(_brings)
	_building = Unlocked.new(WIDTH)
	column.add_child(_building)
	column.add_child(HSeparator.new())
	_next = Widgets.label("")
	column.add_child(_next)
	_goals = VBoxContainer.new()
	_goals.add_theme_constant_override("separation", 7)
	column.add_child(_goals)
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	column.add_child(done)


func open(sim: Colony) -> void:
	var rank := Ranks.rank(sim)
	_title.text = "Your %s is now a %s" % [Widgets.RANKS[rank - 1].to_lower(), Widgets.RANKS[rank].to_lower()]
	_brings.text = Widgets.RANK_BRINGS[rank]
	_building.show_building(sim, Defs.PALISADE if rank == Ranks.Rank.TOWN and sim.war.is_on and sim.war.attacks == 0 else "")
	_next.text = Widgets.next_rank(sim)
	Widgets.fill_goals(_goals, sim, WIDTH)
	visible = true
