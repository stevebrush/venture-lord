extends "res://scripts/view/modal.gd"
## What an exploring party has to say when it comes home. Covers everything else
## until the player has read it.

signal read

const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")

const WIDTH := 440.0

var _title: Label
var _text: Label
var _next: Label


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_text = _paragraph()
	column.add_child(_text)
	column.add_child(HSeparator.new())
	_next = _paragraph()
	column.add_child(_next)
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	column.add_child(done)


func open(sim: Colony, report: Dictionary) -> void:
	var goal: Expedition.Goal = report["goal"]
	var lost: Array = report["lost"]
	var back := Widgets.people(report["went"] - lost.size())
	_title.text = "The explorers are back"
	var said: Array[String] = []
	said.append("All %s came home safe." % back if lost.is_empty() else "%s came home." % Widgets.sentence(back))
	if not lost.is_empty():
		said.append("%s did not. Nobody knows what became of %s." % [
			" and ".join(lost), "him" if lost.size() == 1 else "them"
		])
	if goal == Expedition.Goal.TOWN:
		said.append("They followed the smoke to your neighbors' town, with corn growing all round it. %s met them." % sim.neighbors.trader)
		if report["regard"] < 0:
			said.append("So many armed strangers put the town on edge.")
		elif report["regard"] > 0:
			said.append("So small a party alarmed nobody, and was made welcome.")
		_next.text = "You can now build a trading post. The neighbors are %s." % (
			Widgets.feeling(sim.neighbors.regard)
		)
	else:
		said.append("They walked %s along the shore and saw fish breaking the water in %d places." % [
			Widgets.GOALS[goal].to_lower(), report["fish"]
		])
		_next.text = "You can now build fishing stages there. Look for ripples in the water."
	_text.text = " ".join(said)
	visible = true


func _paragraph() -> Label:
	var made := Widgets.label()
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = WIDTH
	return made
