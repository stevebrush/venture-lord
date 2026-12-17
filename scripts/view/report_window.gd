extends "res://scripts/view/modal.gd"
## What an exploring party has to say when it comes home. Covers everything else
## until the player has read it.

signal read

const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")

const WIDTH := 440.0

var _title: Label
var _text: Label
var _remark: Label  ## What an expert thinks of how many were sent.
var _next: Label


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_text = Widgets.paragraph(WIDTH)
	column.add_child(_text)
	_remark = Widgets.paragraph(WIDTH)
	Widgets.tint(_remark, Widgets.INK_FADED)
	column.add_child(_remark)
	column.add_child(HSeparator.new())
	_next = Widgets.paragraph(WIDTH)
	column.add_child(_next)
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	column.add_child(done)


func open(sim: Colony, report: Dictionary) -> void:
	_title.text = "The explorers are back"
	_text.text = what_happened(sim, report)
	_remark.text = _remark_on(report["goal"], report)
	_remark.visible = _remark.text != ""
	if report["goal"] == Expedition.Goal.TOWN:
		_next.text = "The neighbors are %s. You can now build a trading post." % (
			Widgets.feeling(sim.neighbors.regard)
		)
	else:
		_next.text = "You can now build fishing stages there. Look for ripples in the water."
	visible = true


## What the explorers had to say.
static func what_happened(sim: Colony, report: Dictionary) -> String:
	var goal: Expedition.Goal = report["goal"]
	var lost: Array = report["lost"]
	var back := Widgets.people(report["went"] - lost.size())
	var went: int = report["went"]
	var said: Array[String] = []
	if lost.is_empty():
		said.append("All %s came home safe." % back)
	else:
		said.append("You sent %d, and %d came home. %s." % [went, went - lost.size(), _missing(lost)])
		said.append("There were too few of them to fight off whoever came in the night.")
	if goal == Expedition.Goal.TOWN:
		said.append("The smoke came from a native town. A man called %s came out to meet them." % sim.neighbors.trader)
		if report["regard"] < 0:
			said.append("%d armed strangers put the whole town on edge, and it will be remembered." % went)
		elif report["regard"] > 0:
			said.append("They were enough to be respected and too few to be feared, and were fed and made welcome.")
		else:
			said.append("Nobody there took so small a party very seriously.")
	else:
		said.append("They followed the shore and saw fish breaking the water in %s." % (
			"1 place" if report["fish"] == 1 else "%d places" % report["fish"]
		))
		if report["more"]:
			said.append("They turned back with more shore ahead of them than %d people could cover." % went)
		else:
			said.append("They saw all there is to see that way.")
	return " ".join(said)


## What the governor might have done better, from someone who would know.
func _remark_on(goal: Expedition.Goal, report: Dictionary) -> String:
	var lost: int = report["lost"].size()
	if goal == Expedition.Goal.TOWN:
		if report["regard"] < 0:
			return "Captain Hale: “You don't call on a neighbor with an army at your back, sir. Fewer men would have got a warmer welcome.”"
		if report["regard"] > 0:
			return "Captain Hale: “%s”" % (
				"About the right number, sir, and bad luck. It's never quite safe." if lost > 0
				else "You judged that well, sir. Just enough of them."
			)
		return "Captain Hale: “%s”" % (
			"So few of them, sir? It was asking for trouble. I'd have sent a good few more." if lost > 0
			else "They were lucky, sir. So few would have been easy to make away with."
		)
	if lost > 0:
		return "Captain Hale: “Too few, sir. A bigger party would have been left alone.”"
	if report["more"]:
		return "Ned Pascoe: “You want more legs on a shore that long, sir. Send another lot and they'll find the rest.”"
	return "Ned Pascoe: “That's the whole of it, sir. There's nothing past there worth the walk.”"


## "John Smith and 3 others did not".
static func _missing(lost: Array) -> String:
	if lost.size() > 2:
		return "%s and %d others did not" % [lost[0], lost.size() - 1]
	return "%s did not" % " and ".join(lost)
