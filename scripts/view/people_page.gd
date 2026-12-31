extends VBoxContainer
## The page of a building's window that says who works, lives or comes there, how full it has been, and what they think of it.

signal person_shown(id: int)

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const CrowdList := preload("res://scripts/view/crowd_list.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Faces := preload("res://scripts/view/faces.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tally := preload("res://scripts/sim/tally.gd")
const TallyTable := preload("res://scripts/view/tally_table.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

## What people might say that has to do with a place where they sleep, eat and so on: what they mind, and what they like.
const OF_HOME := [
	[B.Complaint.WEARY, B.Complaint.LEAKS, B.Complaint.RATS, B.Complaint.NO_HEARTH, B.Complaint.MARSH_AIR],
	[B.Pleasure.REFRESHED, B.Pleasure.ROOF],
]
const OF_MEALS := [
	[B.Complaint.BAD_FOOD, B.Complaint.FOUL_WATER],
	[B.Pleasure.HOT_MEAL, B.Pleasure.BREAD, B.Pleasure.GOOD_MEAL, B.Pleasure.HEARTY_MEAL],
]
const OF_TREATS := [[], [B.Pleasure.TREAT]]
const OF_PRAYER := [[B.Complaint.NO_PRAYERS, B.Complaint.NO_CHAPEL], [B.Pleasure.FAITH, B.Pleasure.PRAYERS]]
const OF_CARE := [[B.Complaint.SICK], [B.Pleasure.NURSED]]
const OF_WORK := [[B.Complaint.HARD_LABOR], [B.Pleasure.GOOD_AT_IT]]
const OF_GUESTS := {
	Defs.COOK_FIRE: OF_MEALS, Defs.KITCHEN: OF_MEALS, Defs.PUBLIC_HOUSE: OF_TREATS, Defs.NINE_PINS: OF_TREATS,
	Defs.CHAPEL: OF_PRAYER, Defs.SAIL_CHURCH: OF_PRAYER, Defs.MEETING_HOUSE: OF_PRAYER, Defs.SICK_TENT: OF_CARE, Defs.SICK_HOUSE: OF_CARE,
}

var _table: TallyTable
var _who: CrowdList
var _heading: Label
var _thoughts: CrowdList
var _said: Dictionary[String, Array] = {}  ## The ids of those in each line of either list.
var _shown: Dictionary[String, int] = {}  ## Which of them was shown last.


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_table = TallyTable.new()
	add_child(_table)
	_who = CrowdList.new()
	_who.chosen.connect(_show_next)
	add_child(_who)
	_heading = Widgets.label("What they think of it")
	Widgets.tint(_heading, Widgets.INK_FADED)
	add_child(_heading)
	_thoughts = CrowdList.new()
	_thoughts.chosen.connect(_show_next)
	add_child(_thoughts)


static func has_any(building: Building) -> bool:
	return building.kind != Defs.LANDING and (building.takes_workers() or building.homes() > 0 or building.kind == Defs.SICK_TENT)


## Each click on a line goes on to the next of those in it.
func _show_next(what: String) -> void:
	var those: Array = _said.get(what, [])
	if those.is_empty():
		return
	_shown[what] = (_shown.get(what, -1) + 1) % those.size()
	person_shown.emit(those[_shown[what]])


func show_state(sim: Colony, building: Building) -> void:
	_said.clear()
	_table.show_lines(_numbers(building))
	var workers: Array[Settler] = []
	for id in sim.workers_at(building.id):
		workers.append(sim.settler_by_id(id))
	var living: Array[Settler] = []
	if not Staff.is_place(sim, building):  # Those live where they work.
		living = sim.residents_of(building.id)
	var inside: Array[Settler] = []
	if Needs.SEATS.has(building.kind) or building.kind == Defs.NINE_PINS:
		inside = Needs.visitors(sim, building).filter(func(each: Settler) -> bool: return each.staying > 0)
	var guests: Array[Settler] = []
	for id in building.guests:
		var who := sim.settler_by_id(id)
		if who != null and not inside.has(who):
			guests.append(who)
	var groups: Array[Dictionary] = []
	# Each has its line even with nobody in it, so that they don't jump about.
	_add_group(groups, "At work here", workers, Widgets.INK, building.takes_workers())
	_add_group(groups, "Living here", living, Widgets.INK, building.homes() > 0)
	_add_group(groups, "Here now", inside, Widgets.INK, Needs.SEATS.has(building.kind) or building.kind == Defs.NINE_PINS)
	_add_group(groups, "Ate here last" if OF_GUESTS.get(building.kind) == OF_MEALS else "Here lately", guests, Widgets.INK, OF_GUESTS.has(building.kind))
	if groups.is_empty():
		groups.append({"what": "Nobody here", "looks": [] as Array[Faces.Look]})
	_who.show_groups(groups)

	var bad: Dictionary[String, Array] = {}
	var good: Dictionary[String, Array] = {}
	for who in workers:
		_listen(sim, who, OF_WORK, bad, good)
		var why := Choosing.why(sim, who)
		if Widgets.WORK_WHY.has(why):
			_say(good if why != Choosing.Why.POOR else bad, Widgets.WORK_WHY[why].trim_suffix("."), who)
	for who in living:
		_listen(sim, who, OF_HOME, bad, good)
	if OF_GUESTS.has(building.kind):
		for who: Settler in inside + guests:
			_listen(sim, who, OF_GUESTS[building.kind], bad, good)
	var lines: Array[Dictionary] = []
	for said: Dictionary in [bad, good]:
		var order: Array = said.keys()
		order.sort_custom(func(a: String, b: String) -> bool: return said[a].size() > said[b].size() if said[a].size() != said[b].size() else a < b)
		for line: String in order:
			var those: Array[Settler] = []
			those.assign(said[line])
			_add_group(lines, line, those, Widgets.WAX if said == bad else Widgets.LEAF)
	_thoughts.show_groups(lines)
	_heading.visible = not lines.is_empty()


func _listen(sim: Colony, who: Settler, about: Array, bad: Dictionary[String, Array], good: Dictionary[String, Array]) -> void:
	for line in Widgets.minds(sim, who, about[0]):
		_say(bad, line, who)
	for line in Widgets.likes(sim, who, about[1]):
		_say(good, line, who)


func _say(said: Dictionary[String, Array], line: String, who: Settler) -> void:
	if not said.has(line):
		said[line] = []
	if not said[line].has(who):
		said[line].append(who)


func _add_group(groups: Array[Dictionary], what: String, those: Array[Settler], tint := Widgets.INK, is_always := false) -> void:
	if those.is_empty() and not is_always:
		return
	var looks: Array[Faces.Look] = []
	for who in those:
		looks.append(Faces.look(who))
	groups.append({"what": what, "looks": looks, "tint": tint})
	_said[what] = those.map(func(who: Settler) -> int: return who.id)


func _numbers(building: Building) -> Array[Array]:
	var full: Array = ["Beds taken" if building.kind in Defs.SHARED_HOMES or building.kind in Defs.WARDS else "Seats taken" if OF_GUESTS.has(building.kind) and OF_GUESTS[building.kind] != OF_MEALS else "Places filled"]
	for when: Tally.When in Tally.When.values():
		var part := Tally.fullness(building, when)
		full.append("%d%%" % part if part >= 0 else "–")
	var lines: Array[Array] = [full]
	var came: Dictionary = {Defs.SICK_TENT: [Tally.What.PATIENTS, "Patients"], Defs.SICK_HOUSE: [Tally.What.PATIENTS, "Patients"]}
	for kind: String in OF_GUESTS:
		if kind not in Defs.WARDS and OF_GUESTS[kind] != OF_MEALS:
			came[kind] = [Tally.What.VISITS, "Visits"]
	if came.has(building.kind):
		var what: Tally.What = came[building.kind][0]
		lines.append([came[building.kind][1]] + Tally.When.values().map(func(when: Tally.When) -> String: return str(Tally.of(building, what, when))))
	return lines
