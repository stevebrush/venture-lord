extends "res://scripts/view/modal.gd"
## Stops the game when the colony has a new rank: what that brings, and what the next one takes.

signal read

const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Roads := preload("res://scripts/sim/roads.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")

const WIDTH := 480.0

var _title: Label
var _brings: Label
var _roads := Unlocked.new(WIDTH)  ## Which aren't a building.
var _buildings: Array[Unlocked] = []
var _next: Label
var _line := HSeparator.new()
var _goals: VBoxContainer
var done := Widgets.button("")


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_brings = Widgets.paragraph(WIDTH)
	column.add_child(_brings)
	column.add_child(_roads)
	for i in 5:
		_buildings.append(Unlocked.new(WIDTH))
		column.add_child(_buildings[i])
	column.add_child(_line)
	_next = Widgets.label("")
	column.add_child(_next)
	_goals = VBoxContainer.new()
	_goals.add_theme_constant_override("separation", 7)
	column.add_child(_goals)
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	column.add_child(done)


## What the next rank takes, when the player asks.
func show_next(sim: Colony) -> void:
	_title.text = Widgets.RANKS[Ranks.rank(sim)]
	_brings.hide()
	_roads.hide()
	for building in _buildings:
		building.show_building(sim, "")
	_line.hide()
	_next.show()
	if not Ranks.goals(sim).is_empty():
		_next.text = Widgets.next_rank(sim) + ", you need all of these at once:"
	else:
		_next.text = "This is as far as it goes." if Ranks.rank(sim) >= Ranks.last(sim) else "See to the objectives first."
	Widgets.fill_goals(_goals, sim, WIDTH)
	done.text = "Close"
	visible = true


func open(sim: Colony) -> void:
	_brings.show()
	_line.show()
	done.text = "Very good"
	var rank := Ranks.rank(sim)
	_title.text = "Your %s is now a %s" % [Widgets.RANKS[rank - 1].to_lower(), Widgets.RANKS[rank].to_lower()]
	_brings.text = Widgets.RANK_BRINGS[rank].replace("a turner, ", "" if sim.ship.is_real else "a turner, ").replace("A chaplain, a swineherd", "A swineherd" if sim.ship.is_real else "A chaplain, a swineherd") if rank != Ranks.Rank.TOWN or not sim.ship.is_real else "The investors now want a profit. Tar and tobacco sell well, and every ship will take some."
	var is_town := rank == Ranks.Rank.TOWN
	_roads.show_roads(rank == Ranks.Rank.SETTLEMENT and Roads.are_known(sim))
	_buildings[0].show_upgrade(Defs.CHAPEL if rank == Ranks.Rank.SETTLEMENT and Upgrades.is_known(sim, Defs.MEETING_HOUSE) else "", "Chapel. A meeting house can be made into one, which reaches twice as far, and where people can marry.")
	_buildings[1].show_building(sim, Defs.TAR_KILN if rank == Ranks.Rank.SETTLEMENT else Defs.PALISADE if is_town and sim.war.is_on and sim.war.attacks == 0 else "")
	_buildings[2].show_building(sim, Defs.HUT if is_town else "")
	_buildings[3].show_building(sim, Defs.OUTPOST if is_town else "")
	_buildings[4].show_building(sim, Defs.WATCHTOWER if is_town and sim.war.is_on else "")
	_next.visible = not Ranks.goals(sim).is_empty()
	_next.text = Widgets.next_rank(sim) if _next.visible else ""
	Widgets.fill_goals(_goals, sim, WIDTH)
	visible = true
