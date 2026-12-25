extends RefCounted
## Everything that is remembered about the fighting. See war.gd.

const Battle := preload("res://scripts/sim/battle.gd")
const Place := preload("res://scripts/sim/place.gd")
const W := preload("res://scripts/sim/war_balance.gd")

## Things the player is told, each of which stops the game.
enum Notice { QUARREL, STRANGERS, RESULT, TRUCE, WARNING }

var is_on := false  ## Whether there is any fighting in this game.
var temper := Place.Temper.HISTORY  ## What the neighbors are like. See place.gd.
var quarrel := -1  ## The day it began, or less than 0.
var attacks := 0  ## How many times they have come, but for a few arrows out of the grass.
var next_raid := -1  ## The day of it, or less than 0.
var last_raid := -100
var snipes := 0  ## How many more times they will shoot from the grass.
var next_snipe := -1
var is_truce := false  ## Whether they have come in peace since the first attack.
var blood := 0  ## What the colony has done to them.
var paid := 0  ## Times they were bought off. It wears off.
var taken := 0  ## Barrels of their corn that were taken.
var arms := W.ARMS  ## Matchlocks.
var drills := false  ## The men at the bulwarks drill on Saturdays.
var skill: Dictionary[int, int] = {}  ## How well each is drilled, out of 100, by id.
var killed := 0  ## Of theirs,
var lost := 0  ## and of ours.
var battle: Battle = null
var notices: Array[Dictionary] = []  ## Each with its "kind" and "day".
var ahead: RefCounted = null  ## The same, with one more wall that is only drawn. See Forts.lay_with().
var ahead_for := ""
var lay: RefCounted = null  ## What the walls shut in, or null until it is asked for. Not saved. See forts.gd.


func skill_of(id: int) -> int:
	return skill.get(id, 0)


func learn(id: int, gain: int) -> void:
	skill[id] = mini(100, skill_of(id) + gain)


func notice(kind: Notice, day: int, more := {}) -> void:
	var given := {"kind": kind, "day": day}
	given.merge(more)
	notices.append(given)


func to_dict() -> Dictionary:
	var ids := skill.keys()
	ids.sort()
	return {
		"is_on": is_on, "temper": temper, "quarrel": quarrel, "attacks": attacks, "next_raid": next_raid, "last_raid": last_raid,
		"snipes": snipes, "next_snipe": next_snipe, "is_truce": is_truce, "blood": blood, "paid": paid, "taken": taken,
		"arms": arms, "drills": drills, "skill": ids.map(func(id: int) -> Array: return [id, skill[id]]),
		"killed": killed, "lost": lost, "battle": battle.to_dict() if battle != null else {}, "notices": notices.duplicate(true),
	}


## `whole` turns the decimals that JSON makes back into whole numbers.
func from_dict(data: Dictionary, whole: Callable) -> void:
	if data.is_empty():  # Saved before there was any fighting.
		return
	for key: String in ["is_on", "is_truce", "drills"]:
		set(key, data[key])
	lay = null
	temper = int(data["temper"]) as Place.Temper
	for key: String in ["quarrel", "attacks", "next_raid", "last_raid", "snipes", "next_snipe", "blood", "paid", "taken", "arms", "killed", "lost"]:
		set(key, int(data[key]))
	skill.clear()
	for entry: Array in data["skill"]:
		skill[int(entry[0])] = int(entry[1])
	notices.assign(data["notices"].map(whole))
	battle = null
	if not data["battle"].is_empty():
		battle = Battle.new()
		battle.from_dict(data["battle"])
