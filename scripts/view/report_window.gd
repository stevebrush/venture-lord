extends "res://scripts/view/modal.gd"
## What an exploring party has to say when it comes home. Covers everything else
## until the player has read it.

signal read
## The player wants the Build window, at this kind of building.
signal build_wanted(kind: String)

const Crops := preload("res://scripts/sim/crops.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Town := preload("res://scripts/sim/town.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")

const WIDTH := 440.0

var _title: Label
var _text: Label
var _next: Label
var building: Unlocked  ## What can be built now that couldn't be before.
var go: Button
var _build := ""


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
	_next = Widgets.paragraph(WIDTH)
	column.add_child(_next)
	building = Unlocked.new(WIDTH)
	column.add_child(building)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.pressed.connect(func() -> void: read.emit())
	buttons.add_child(done)
	go = Widgets.button("Build it")
	go.custom_minimum_size.x = 130
	go.pressed.connect(func() -> void: build_wanted.emit(_build))
	buttons.add_child(go)


func open(sim: Colony, report: Dictionary) -> void:
	_title.text = "Nobody has come back" if report["back"] == 0 else "Your men are back" if WarWords.march(sim, report) != "" else "The explorers are back"
	_text.text = what_happened(sim, report)
	_next.text = _what_next(sim, report)
	_build = Defs.WATER_HOUSE if report["goal"] == Expedition.Goal.SPRING and report["back"] > 0 else ""
	building.show_building(sim, _build)
	go.visible = building.visible
	visible = true


## What to call the trip that a report is of.
static func title(sim: Colony, report: Dictionary) -> String:
	if int(report.get("aim", Expedition.Aim.TRADE)) == Expedition.Aim.PEACE:
		return "Talks with the %s" % sim.neighbors.people()["name"]
	if WarWords.march(sim, report) != "":
		return "The march on the %s" % sim.neighbors.people()["name"]
	if report["goal"] == Expedition.Goal.TOWN and not report["traded"]:
		return "A column of smoke"
	return Widgets.goal_title(sim, report["goal"], report["stage"])


## What the explorers had to say.
static func what_happened(sim: Colony, report: Dictionary) -> String:
	var goal: Expedition.Goal = report["goal"]
	var lost: Array = report["lost"]
	var said: Array[String] = []
	if report["back"] == 0:
		return "You sent %s, and none of them came home.%s" % [Widgets.people(report["went"]), " The shallop is lost with them. The next ship will bring another." if report["boat"] else ""]
	var march := WarWords.march(sim, report)
	if march != "":
		return "%s came home after %s. %s" % [Widgets.sentence(Widgets.people(report["back"])).trim_suffix("."), Widgets.days(report["days"]), march]
	if lost.is_empty():
		said.append("%s came home safe after %s." % [Widgets.sentence(Widgets.people(report["back"])).trim_suffix("."), Widgets.days(report["days"])])
	else:
		said.append("They were attacked on the way home. You sent %d, and %d came back after %s. %s." % [report["went"], report["back"], Widgets.days(report["days"]), _missing(lost)])
	if report["traded"]:
		var carried: Array[String] = []
		if report["seed"] > 0:
			carried.append(("seed for %d squares of corn, and as many of beans and squash" % (report["seed"] * Crops.SEED_CELLS)) if sim.picks_work else "%s of seed corn" % Widgets.barrels(report["seed"]))
		if report["food"] > 0:
			carried.append("%s of corn" % Widgets.barrels(report["food"]))
		said.append("They carried home %s." % " and ".join(carried) if not carried.is_empty() else "They brought nothing home from the town.")
	elif Expedition.is_far(goal):
		said.append("They have been to the smoke, and met the %s, who will trade with you." % sim.others[int(goal)].people()["name"])
	elif goal == Expedition.Goal.TOWN:
		said.append("They have been to the smoke, and met the %s." % sim.neighbors.people()["name"])
	elif Exploring.is_upstream(sim, goal):
		said.append("They followed the %s up to where a smaller river comes into it. It goes on, as broad as ever, and nobody has seen another sea." % sim.map.water)
	elif goal == Expedition.Goal.RIVER:
		said.append("They followed the river as far up as it goes. Far enough up, the salt goes out of it, and it is good to drink.")
	elif goal == Expedition.Goal.SPRING:
		said.append("They tasted every ditch and hollow for days, until they came on a spring under a mossy ledge, running cold and clear. It is a long way to go for a drink.")
	elif Expedition.is_shore(goal) and report["stage"] > 0:
		said.append("They followed the shore as far as it goes.")
	var found: Array[String] = []
	if report["fish"] > 0:
		found.append("fish breaking the water in %s" % _places(report["fish"]))
	if report["fields"] > 0 and not sim.ship.keeps_waiting(Defs.FIELD):
		found.append("black earth, good for corn, in %s" % _places(report["fields"]))
	if report["greens"] > 0 and not sim.ship.keeps_waiting(Defs.WELL):
		found.append("green hollows, where a well is always sweet, in %s" % _places(report["greens"]))
	if not found.is_empty():
		said.append("They found %s." % "; ".join(found))
	return " ".join(said)


static func _places(count: int) -> String:
	return "1 place" if count == 1 else "%d places" % count


## What the player can do now that they couldn't before.
func _what_next(sim: Colony, report: Dictionary) -> String:
	if report["back"] == 0:
		return "Whatever they saw is on your map."
	if Expedition.is_town(report["goal"]):
		if report["traded"] or WarWords.march(sim, report) != "":
			if report["goal"] == Expedition.Goal.TOWN and Town.is_gone(sim):
				return "The %s have left their land." % sim.neighbors.people()["name"]
			var near := sim.others[int(report["goal"])] if Expedition.is_far(report["goal"]) else sim.neighbors
			return "The %s are %s." % [near.people()["name"], Widgets.feeling(near.regard)]
		if Expedition.is_far(report["goal"]):
			return "A party can go back in the shallop to trade with them. They have most to sell in the autumn."
		return "Expect some of the %s to come and trade." % sim.neighbors.people()["name"]
	if report["goal"] == Expedition.Goal.SPRING:
		return "People can carry the water home from there, if there is somewhere to keep it."
	if report["fish"] > 0:
		return "You can now build seine landings there. Look for ripples in the water."
	return "The country they saw is on your map."


## "John Smith and 3 others did not".
static func _missing(lost: Array) -> String:
	if lost.size() > 2:
		return "%s and %d others did not" % [lost[0], lost.size() - 1]
	return "%s did not" % " and ".join(lost)
