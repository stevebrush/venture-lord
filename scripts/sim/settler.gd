extends RefCounted
## One settler: who they are, where they stand, what they are doing and how they
## are faring.

const B := preload("res://scripts/sim/balance.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")

enum Task { NONE, WANDER, CHOP, HAUL, BUILD, COOK, FISH, EAT, FARM, MARCH, BURY, HUNT, STEAL, PATROL, DESERT, STOCKS, SMOKE, COOPER, DIG, SPLIT, GUARD, DRILL, FIGHT, SHELTER, VISIT, MEND, BREW, HERD, TEND, TAR, GRUB, ROAD, REPORT }
enum Hunger { FED, HUNGRY, STARVING }
enum Meal { NONE, HOT, COLD, BAKED, GOOD, HEARTY }  ## BAKED is from a kitchen, and hot too. GOOD and HEARTY are in meals.gd.
## What makes people sick. CAUGHT is from someone they live with, WOUND from fighting, and CHANCE a fever that nobody could have helped.
enum Cause { WATER, FOOD, MARSH, COLD, BODIES, HOGS, CAUGHT, WOUND, CHANCE }

const FROM_GROUND := -1
const TO_HAND := -2  ## For `to_id`, when it is a tool they are fetching for themselves.

var id := 0
var name := ""
var skill := B.Skill.NONE
var trade := ""  ## What a real person was, such as "gentleman", if it is known. See planters.gd.
var is_woman := false
var spouse := -1  ## The id of the husband or wife who came with them, or less than 0.
## The building they have been sent to, or 0 when idle. Less than 0 while they are with
## an exploring party. See Expedition.site().
var site := 0:
	set(value):
		if value != site:
			moves += 1
		site = value

## How often anyone anywhere has changed their work or their bed, so that Colony.workers_at() knows when what it
## found last time is out of date. Not saved.
static var moves := 0

## Position in grid units. Whole numbers are the middle of a cell.
var pos := Vector2.ZERO
var path: Array[Vector2i] = []
var looked_from := Vector2i(-1, -1)  ## Where they last looked round. Not saved. See sight.gd.

var task := Task.NONE
var target := Vector2i.ZERO  ## The tree being cut, or the pile being fetched.
var from_id := FROM_GROUND  ## Building the load comes from, or FROM_GROUND.
var to_id := 0  ## Building being supplied, built, worked at or eaten at.
var good := B.Good.NONE  ## What this haul is for.
var carrying := B.Good.NONE
var load := 0  ## How much they are carrying, or going to fetch.
var tool := B.Good.NONE  ## What they have for their work. See tools.gd.
var wait := 0  ## Ticks before doing anything else. When farming, left of a stint.
var gathers_at := 0  ## The storehouse they idle around, or 0 for the landing place.

var demeanor := B.Demeanor.STEADY
var hates := Defs.Work.NONE  ## The one kind of work they can't stand, if any.
var friends: Array[int] = []
var mourns := ""  ## The friend they lost last.
var grief := 0  ## Days of it left.
var home := 0:  ## The bunkhouse or house they live in, or 0 for none.
	set(value):
		if value != home:
			moves += 1
		home = value
var moved_in := 0  ## The day they did.
var morale := 100
var spirits := 0  ## Good spirits on top of that. See Balance.GLAD.
var refuses := false  ## Morale is so low that they won't work.
var bandit_until := 0  ## The tick until which they look like a bandit, having stolen.
var robbed_until := 0  ## The day until which they mind that somebody is stealing. See crime.gd.
var punished_until := 0  ## The day until which they hold their whipping against you.
var held_until := 0  ## The tick until which they are held in the stocks, once there.
var low_days := 0  ## Days in a row they have been in despair. See discipline.gd.
var last_meal := Meal.NONE
var drank := 0  ## How bad the water was with it, as a hundred times a Balance.Water.
var ate := 0  ## How bad the food was, the same way.
var drank_foul := 0  ## Where people choose their own work: the chance, in 100,000, that what they have drunk since the last night makes them sick. See Health.drink().
var tainted := 0  ## What all the bad water and food so far has done to them.
var taints: Array[int] = [0, 0, 0, 0, 0, 0, 0]  ## How much of that each Cause has done, up to CAUGHT, which only counts what comes from a sick house.
var taint_from: Array[int] = [0, 0, 0, 0, 0, 0, 0]  ## The building that each of those last came from, by its id, or 0.
var sick_at := 0  ## The building that made them sick, the last time they were, or 0 for the tents and the dead lying about.
var sick_of := Cause.WATER  ## What made them sick, the last time they were.
var came := 0  ## The day they landed.
var idle_days := 0  ## In a row with nothing to do. See Discipline.goes_without().
var sick := 0  ## Days of it left. They get little done, and aren't idle either.
var water := B.Water.SWEET  ## What sort they are carrying.
var work_owed := 0  ## Part of a tick's work, in hundredths.
var hunger := 0  ## Since they were last full. See Balance.MEAL.
var burned := 0  ## The same, but since their last meal.
var since_meal := 0  ## Ticks since their last meal.
var meal := 0  ## Ticks of eating left.
## How much rest and faith they have, out of 100, by Needs.Need. What they have gone to get, how many ticks
## longer they stay, and how much of it they will have then. See needs.gd.
var needs: Array[int] = [80, 60]
var cheer := 0  ## Morale that the last treat they had is worth, such as an evening at a public house,
var cheered_until := 0  ## and the day that it wears off.
var seeks := 0
var ale_until := 0  ## The day that the good of the ale they last drank wears off. See public_house.gd.
var staying := 0
var finds := 0
## Where people work in shifts. See shifts.gd. How many ticks of this one are left, and until when they are free after one.
var shift := 0
var off_until := 0
var reported := false  ## Whether they have been to the building that their shift starts from. See staff.gd.
var fixing := 0  ## What a carpenter stays on for, until it is fixed.
var last_site := 0  ## Where they worked last.
var packed := 0  ## Food they have with them, for work far from any. See Food.pack_first().
var packed_bad := 0  ## How bad it is, like `ate`.


func _init() -> void:
	moves += 1


func cell() -> Vector2i:
	return Vector2i(pos.round())


## Free to be given something to do.
func is_idle() -> bool:
	return site == 0 and sick == 0


## How much building they get done in a tick.
func build_rate() -> int:
	return B.SKILL_RATE if skill == B.Skill.CARPENTER else 1


## How much chopping they get done in a tick.
func chop_rate() -> int:
	return B.SKILL_RATE if skill == B.Skill.WOODSMAN else 1


## The same for making staves.
func cooper_rate() -> int:
	return B.SKILL_RATE if skill == B.Skill.COOPER else 1


## Whether a kind of work is their trade.
func is_good_at(work: Defs.Work) -> bool:
	return (
		(skill == B.Skill.WOODSMAN and work == Defs.Work.FELLING)
		or (skill == B.Skill.CARPENTER and work == Defs.Work.BUILDING)
		or (skill == B.Skill.BAKER and work == Defs.Work.COOKING)
	)


## The work they would sooner do than any other: their trade, or for those without one,
## something they don't mind.
func prefers() -> Defs.Work:
	var choices: Array[Defs.Work] = []
	for work: Defs.Work in [Defs.Work.FISHING, Defs.Work.HUNTING, Defs.Work.COOKING, Defs.Work.FARMING, Defs.Work.BUILDING, Defs.Work.FELLING]:
		if is_good_at(work):
			return work
		if not dislikes(work) and not (is_woman and work in [Defs.Work.HUNTING, Defs.Work.FELLING]):
			choices.append(work)
	return Defs.Work.NONE if skill != B.Skill.NONE or choices.is_empty() else choices[id * 7 % choices.size()]


## Whether the last thing they ate was cooked.
func ate_hot() -> bool:
	return last_meal in [Meal.HOT, Meal.BAKED, Meal.GOOD, Meal.HEARTY]


## Whether a kind of work makes them miserable. Their own trade never does.
func dislikes(work: Defs.Work) -> bool:
	if work == Defs.Work.NONE or is_good_at(work):
		return false
	return work == hates or (demeanor == B.Demeanor.PROUD and work in Defs.HARD_LABOR)


func clear_task() -> void:
	task = Task.NONE
	path.clear()
	from_id = FROM_GROUND
	to_id = 0
	good = B.Good.NONE
	load = 0
	wait = 0
	meal = 0
	staying = 0


## True when walking, cutting, carrying or building, not idling about.
func is_busy() -> bool:
	return task != Task.NONE and task != Task.WANDER


## True while at work in one spot.
func is_working() -> bool:
	return path.is_empty() and has_work()


## True when at work, or on the way to it.
func has_work() -> bool:
	return task in [Task.CHOP, Task.BUILD, Task.COOK, Task.FISH, Task.FARM, Task.BURY, Task.HUNT, Task.PATROL, Task.SMOKE, Task.COOPER, Task.DIG, Task.SPLIT, Task.BREW, Task.GUARD, Task.DRILL, Task.MEND, Task.TEND, Task.TAR, Task.GRUB, Task.ROAD]


## Hard work takes more food than the rest. So does the walk to it.
func is_toiling() -> bool:
	return task in [Task.CHOP, Task.BUILD, Task.HAUL, Task.FARM, Task.MARCH, Task.BURY, Task.HUNT, Task.SPLIT, Task.DRILL, Task.MEND, Task.GRUB, Task.ROAD]


## One tick of getting hungrier, though no more than `most`, unless it is less than 0.
func live(most := -1) -> void:
	since_meal += 1
	if most >= 0 and hunger >= most:
		return
	var spent := B.TOIL if is_toiling() else 1
	hunger += spent
	burned += spent


func hunger_state() -> Hunger:
	if hunger < B.HUNGRY_AT:
		return Hunger.FED
	return Hunger.HUNGRY if hunger < B.STARVING_AT else Hunger.STARVING


func is_starving() -> bool:
	return hunger >= B.STARVING_AT


func is_dead() -> bool:
	return hunger >= B.DEAD_AT


## How fast they work, as a percentage.
func pace() -> int:
	var percent := B.SLOWEST + (100 - B.SLOWEST) * morale / 100 + spirits
	if sick > 0:
		percent = percent * B.SICK_WORKS / 100
	return percent / 2 if is_starving() else percent


## How hard they have been working since their last meal: 1 is resting, and
## Balance.TOIL is never stopping.
func effort() -> float:
	return 1.0 if since_meal == 0 else float(burned) / since_meal


func wants_meal() -> bool:
	return burned >= B.EAT_AFTER


## What they are given to eat on these rations.
func portion(ration: B.Ration) -> int:
	return mini(hunger, burned * int(B.RATIONS[ration]) / 100)


## `wanted` is their portion. If there was less than that, they will be back for
## the rest of it.
func eat(amount: int, wanted: int) -> void:
	hunger -= amount
	var missing := float(wanted - amount) / maxi(1, wanted)
	burned = int(burned * missing)
	since_meal = int(since_meal * missing)


func to_dict() -> Dictionary:
	var steps := []
	for step in path:
		steps.append([step.x, step.y])
	return {
		"id": id,
		"name": name,
		"skill": skill,
		"trade": trade,
		"is_woman": is_woman,
		"spouse": spouse,
		"site": site,
		"pos": [pos.x, pos.y],
		"path": steps,
		"task": task,
		"target": [target.x, target.y],
		"from_id": from_id,
		"to_id": to_id,
		"good": good,
		"carrying": carrying,
		"load": load,
		"tool": tool,
		"wait": wait,
		"gathers_at": gathers_at,
		"demeanor": demeanor,
		"hates": hates,
		"friends": friends.duplicate(),
		"mourns": mourns,
		"grief": grief,
		"home": home,
		"moved_in": moved_in,
		"morale": morale,
		"spirits": spirits,
		"refuses": refuses,
		"bandit_until": bandit_until,
		"punished_until": punished_until,
		"robbed_until": robbed_until,
		"held_until": held_until,
		"low_days": low_days,
		"last_meal": last_meal,
		"drank": drank,
		"ate": ate,
		"tainted": tainted,
		"drank_foul": drank_foul,
		"taints": taints.duplicate(),
		"taint_from": taint_from.duplicate(),
		"sick_at": sick_at,
		"sick_of": sick_of,
		"came": came,
		"idle_days": idle_days,
		"sick": sick,
		"water": water,
		"work_owed": work_owed,
		"hunger": hunger,
		"burned": burned,
		"since_meal": since_meal,
		"meal": meal,
		"needs": needs.duplicate(),
		"cheer": cheer,
		"cheered_until": cheered_until,
		"seeks": seeks,
		"ale_until": ale_until,
		"staying": staying,
		"finds": finds,
		"packed": packed,
		"shift": shift,
		"off_until": off_until, "reported": reported, "fixing": fixing,
		"last_site": last_site,
		"packed_bad": packed_bad,
	}


func from_dict(data: Dictionary) -> void:
	id = int(data["id"])
	name = data["name"]
	skill = int(data["skill"]) as B.Skill
	trade = data["trade"]
	is_woman = data["is_woman"]
	spouse = int(data["spouse"])
	site = int(data["site"])
	pos = Vector2(data["pos"][0], data["pos"][1])
	path.clear()
	for step: Array in data["path"]:
		path.append(Vector2i(int(step[0]), int(step[1])))
	task = int(data["task"]) as Task
	target = Vector2i(int(data["target"][0]), int(data["target"][1]))
	from_id = int(data["from_id"])
	to_id = int(data["to_id"])
	good = int(data["good"]) as B.Good
	carrying = int(data["carrying"]) as B.Good
	load = int(data["load"])
	tool = int(data["tool"]) as B.Good
	wait = int(data["wait"])
	gathers_at = int(data["gathers_at"])
	demeanor = int(data["demeanor"]) as B.Demeanor
	hates = int(data["hates"]) as Defs.Work
	friends.clear()
	for id: Variant in data["friends"]:
		friends.append(int(id))
	mourns = data["mourns"]
	grief = int(data["grief"])
	home = int(data["home"])
	moved_in = int(data["moved_in"])
	morale = int(data["morale"])
	spirits = int(data["spirits"])
	refuses = data["refuses"]
	bandit_until = int(data["bandit_until"])
	punished_until = int(data["punished_until"])
	robbed_until = int(data["robbed_until"])
	held_until = int(data["held_until"])
	low_days = int(data["low_days"])
	last_meal = int(data["last_meal"]) as Meal
	drank = int(data["drank"])
	ate = int(data["ate"])
	tainted = int(data["tainted"])
	drank_foul = int(data["drank_foul"])
	for i in mini(taints.size(), data["taints"].size()):  # Some games were saved with one fewer.
		taints[i] = int(data["taints"][i])
		taint_from[i] = int(data["taint_from"][i])
	sick_at = int(data["sick_at"])
	sick_of = int(data["sick_of"]) as Cause
	came = int(data["came"])
	idle_days = int(data["idle_days"])
	sick = int(data["sick"])
	water = int(data["water"]) as B.Water
	work_owed = int(data["work_owed"])
	hunger = int(data["hunger"])
	burned = int(data["burned"])
	since_meal = int(data["since_meal"])
	meal = int(data["meal"])
	cheer = int(data["cheer"])
	cheered_until = int(data["cheered_until"])
	for i in needs.size():
		needs[i] = int(data["needs"][i])
	seeks = int(data["seeks"])
	ale_until = int(data["ale_until"])
	staying = int(data["staying"])
	shift = int(data["shift"])
	off_until = int(data["off_until"])
	reported = data["reported"]
	fixing = int(data["fixing"])
	last_site = int(data["last_site"])
	finds = int(data["finds"])
	packed = int(data["packed"])
	packed_bad = int(data["packed_bad"])
