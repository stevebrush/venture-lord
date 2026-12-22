extends "res://scripts/view/modal.gd"
## What an exploring party has to say when it comes home. Covers everything else
## until the player has read it.

signal read

const Colony := preload("res://scripts/sim/colony.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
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
	_title.text = "The explorers are back" if report["back"] > 0 else "Nobody has come back"
	_text.text = what_happened(sim, report)
	_remark.text = _remark_on(sim, report["goal"], report)
	_remark.visible = _remark.text != ""
	_next.text = "The country they saw is on your map."
	if report["goal"] == Expedition.Goal.TOWN and report["end"]:
		_next.text = "The %s are %s." % [sim.neighbors.people()["name"], Widgets.feeling(sim.neighbors.regard)]
		if not report["traded"]:
			_next.text += " Expect some of them to come and trade."
	elif report["fish"] > 0:
		_next.text = "You can now build fishing stages there. Look for ripples in the water."
	visible = true


## What the explorers had to say.
static func what_happened(sim: Colony, report: Dictionary) -> String:
	var goal: Expedition.Goal = report["goal"]
	var lost: Array = report["lost"]
	var went: int = report["went"]
	var said: Array[String] = []
	if report["back"] == 0:
		return "You sent %s, and none of them came home.%s" % [Widgets.people(went), " The shallop is lost with them. The next ship will bring another." if report["boat"] else ""]
	if lost.is_empty():
		said.append("%s came home%s after %s." % [Widgets.sentence(Widgets.people(report["back"])), " in the shallop" if report["boat"] else "", Widgets.days(report["days"])])
	else:
		said.append("You sent %d, and %d came home after %s. %s." % [went, report["back"], Widgets.days(report["days"]), _missing(lost)])
		said.append("There were too few of them to fight off whoever came in the night.")
	match int(report["turned"]):
		Expedition.Turned.FOR_FOOD:
			said.append("They turned back when half their food was gone, with more ahead of them.")
		Expedition.Turned.HURT:
			said.append("They turned for home at once.")
	if report["traded"]:
		var carried: Array[String] = []
		if report["seed"] > 0:
			carried.append("%s of seed corn" % Widgets.barrels(report["seed"]))
		if report["food"] > 0:
			carried.append("%s of food" % Widgets.barrels(report["food"]))
		if report["end"]:
			said.append("They carried home %s." % " and ".join(carried) if not carried.is_empty() else "They brought nothing home from the town.")
		else:
			said.append("They never reached the town.")
		if report["regard"] < 0:
			said.append("%d armed strangers put the whole town on edge, and it will be remembered." % went)
	elif goal == Expedition.Goal.TOWN and report["end"]:
		var people := sim.neighbors.people()
		said.append("They have been to the smoke, and met the %s." % people["name"])
	elif goal == Expedition.Goal.TOWN:
		said.append("They never reached the smoke.")
	elif Exploring.is_upstream(sim, goal) and report["end"]:
		said.append("They followed the %s up to where the %s comes into it. It goes on, as broad as ever, and nobody has seen another sea." % [sim.map.water, sim.map.river_name])
	elif Expedition.is_shore(goal) and report["end"]:
		said.append("They followed the shore as far as it goes.")
	elif goal == Expedition.Goal.RIVER:
		if report["end"]:
			said.append("They followed the river as far up as it goes.")
		said.append("Far enough up, the salt goes out of it, and it is good to drink." if report["fresh"] else "It was still salt from the tide where they stopped.")
	if report["fish"] > 0:
		said.append("They saw fish breaking the water in %s." % ("1 place" if report["fish"] == 1 else "%d places" % report["fish"]))
	elif Expedition.is_shore(goal):
		said.append("They saw no fish that you didn't know of.")
	return " ".join(said)


## What the governor might have done better, from someone who would know.
func _remark_on(sim: Colony, goal: Expedition.Goal, report: Dictionary) -> String:
	var lost: int = report["lost"].size()
	if report["back"] == 0:
		return "Captain Hale: “I'd not send so few again, sir.”"
	if report["traded"] and lost == 0 and report["regard"] >= 0:
		return ""
	if goal == Expedition.Goal.TOWN and report["end"]:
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
	if int(report["turned"]) == Expedition.Turned.FOR_FOOD:
		if Expedition.is_shore(goal):
			return "Ned Pascoe: “An army marches on its stomach, they say, and so does a shore party. Send them with more, and they'll find the rest.”"
		return "Captain Hale: “They wanted more food, sir. Another few days would have done it.”" if goal == Expedition.Goal.TOWN else ""
	if Expedition.is_shore(goal):
		if Exploring.is_upstream(sim, goal):
			return "Ned Pascoe: “You can tell London their river is discovered, sir, or as much of it as anyone's likely to thank us for.”"
		return "Ned Pascoe: “That's the whole of it, sir. There's nothing past there worth the trouble.”"
	return ""


## "John Smith and 3 others did not".
static func _missing(lost: Array) -> String:
	if lost.size() > 2:
		return "%s and %d others did not" % [lost[0], lost.size() - 1]
	return "%s did not" % " and ".join(lost)
