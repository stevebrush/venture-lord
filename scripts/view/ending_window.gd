extends "res://scripts/view/modal.gd"
## How the game has ended: everyone is dead, the governor has been recalled, the three years are up, or the colony has
## its charter.

signal restarted
## Back to the colony: to go on playing after the three years, or only to look.
signal closed

const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Judgment := preload("res://scripts/view/judgment.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Town := preload("res://scripts/sim/town.gd")
const Standing := preload("res://scripts/sim/standing.gd")

const WIDTH := 460.0

var _title: Label
var _text: Label
var _facts: RowGrid
var _truth: Label  ## What became of the neighbors in life, where the player has changed it.
var _go_on: Button


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_text = Widgets.paragraph(WIDTH)
	column.add_child(_text)
	column.add_child(HSeparator.new())
	_facts = RowGrid.new()
	column.add_child(_facts)
	_truth = Widgets.paragraph(WIDTH)
	Widgets.tint(_truth, Widgets.INK_FADED)
	column.add_child(_truth)
	column.add_child(HSeparator.new())
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	var again := Widgets.button("Start again")
	again.custom_minimum_size.x = 130
	again.pressed.connect(func() -> void: restarted.emit())
	buttons.add_child(again)
	_go_on = Widgets.button("")
	_go_on.custom_minimum_size.x = 130
	_go_on.pressed.connect(func() -> void: closed.emit())
	buttons.add_child(_go_on)


func open(sim: Colony) -> void:
	_go_on.text = "Look around"
	if sim.is_lost():
		_title.text = "The colony is lost"
		_text.text = "There is nobody left. The next ship will find empty houses, if it finds anything."
		if not sim.dead.is_empty():
			_text.text = "The last of them, %s, died on %s. The next ship will find empty houses, if it finds anything." % [
				sim.dead.back()["name"], Calendar.text(sim.dead.back()["day"])
			]
	else:
		match sim.ending:
			Standing.Ending.RECALLED:
				_title.text = "You have been recalled"
				_text.text = "You go home by the same ship that brought the letter. The colony goes on under someone else, and it is their name that will be remembered."
			Standing.Ending.CHARTERED:
				_title.text = "A chartered town"
				_text.text = "The King has set his seal to it. What began as a camp on a strange shore is a town in its own right, with its own council, and people who call it home. You have won."
			Standing.Ending.PRAISED:
				_title.text = "A governor to remember"
				_text.text = "You brought a colony through its first three years, and London can't praise you enough. There is talk of a knighthood. What so many had failed at, you have done."
			_:
				_title.text = "Your term is over"
				_text.text = "You brought a colony through its first three years, which is more than most have managed. London thanks you, politely, and will send another governor in good time."
		if sim.ending != Standing.Ending.RECALLED:
			_go_on.text = "Play on"
	var ships := sim.ship.landings.size()
	var rows: Array[Dictionary] = [
		{"heading": "Lasted", "text": "%s, until %s" % [Widgets.days(sim.day()), Calendar.text(sim.day())]},
		{"heading": "People", "text": "%d living, %d dead" % [sim.settlers.size(), sim.dead.size()]},
		{"heading": "Ships", "text": "1 has come" if ships == 1 else "%d have come" % ships},
		{"heading": "Corn", "text": "%s grown" % Widgets.barrels(sim.corn_grown)},
		{"heading": "London", "text": Judgment.word_for(sim.reputation)},
	]
	var history: String = sim.neighbors.people().get("history", "")
	if sim.war.burnings > 0:
		rows.append({"heading": "The %s" % sim.neighbors.people()["name"], "text": "You burned their town%s" % (", and drove them\nfrom their land on %s" % Calendar.text(sim.war.gone_on) if Town.is_gone(sim) else "")})
		_truth.text = "As it really was: %s" % history
	_truth.visible = sim.war.burnings > 0 and history != ""
	var known := [sim.neighbors] + sim.others.values()
	known = known.filter(func(each: Neighbors) -> bool: return each.is_met and not (each == sim.neighbors and Town.is_gone(sim)))
	if not known.is_empty():
		rows.append({"heading": "Neighbors", "text": "\n".join(known.map(func(each: Neighbors) -> String:
			return "The %s are %s" % [each.people()["name"], Widgets.feeling(each.regard)]
		))})
	_facts.show_rows(rows)
	visible = true
