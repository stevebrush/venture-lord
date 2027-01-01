extends RefCounted
## Everything that is remembered about the fighting. See war.gd.

const Battle := preload("res://scripts/sim/battle.gd")
const Place := preload("res://scripts/sim/place.gd")
const W := preload("res://scripts/sim/war_balance.gd")

## Things the player is told. Most of them stop the game.
enum Notice { QUARREL, STRANGERS, RESULT, TALKS, WARNING, BROKE_WORD, LEFT, FRIENDS, TOWER, WALL }
## Those that bring nothing new to build or to do, and are only told on the Advice page.
const ADVICE_ONLY: Array[Notice] = [Notice.WALL, Notice.STRANGERS, Notice.BROKE_WORD, Notice.LEFT, Notice.FRIENDS]
## What has become of the neighbors' town. See town.gd.
enum Town { STANDS, BURNED, GONE }

var is_on := false  ## Whether there is any fighting in this game.
var temper := Place.Temper.HISTORY  ## What the neighbors are like. See place.gd.
var quarrel := -1  ## The day it began, or less than 0.
var attacks := 0  ## How many times they have come, but for a few arrows out of the grass.
var next_raid := -1  ## The day of it, or less than 0.
var last_raid := -100
var due := 0  ## The day from which they may come again, where people choose their own work.
var snipes := 0  ## How many more times they will shoot from the grass.
var next_snipe := -1
var is_truce := false  ## Whether peace has been made since the first attack.
var peace_until := -1  ## The day until which a peace that was paid for keeps every raid off, or less than 0.
var blood := 0  ## What the colony has done to them.
var taken := 0  ## Barrels of their corn that were taken.
var fighters := 40  ## Men they can fight with, now and at most.
var fighters_most := 40
var town := Town.STANDS
var burnings := 0  ## How many times it has been burned,
var burned_on := -1  ## the last day of it,
var gone_on := -1  ## and the day they left for good, or less than 0.
var friends_on := -1  ## The day that others come to make the colony pay for that, or less than 0.
## What they have asked for and wait to hear about: see patience.gd. Its "asks", "cause", "id" of an outpost,
## "day" and what they would take in "copper". Empty if there is nothing.
var demand := {}
var word := {}  ## What the governor has promised: "asks", "id" and the day it is "until". Empty if nothing.
var asked := 0  ## How many times they have come with a demand,
var asked_on := -1  ## and the last day they did.
var settled_until := -1  ## The day until which they have been paid for the land, or are content.
var refused_on := -1000  ## The day the governor last refused them, or broke their word.
var broke := 0  ## Times the governor's word was broken. It wears off.
var arms := W.ARMS  ## Matchlocks.
var drills := false  ## The men at the bulwarks drill on Saturdays.
var skill: Dictionary[int, int] = {}  ## How well each is drilled, out of 100, by id.
var killed := 0  ## Of theirs,
var lost := 0  ## and of ours.
var battle: Battle = null
var leaving: Battle = null  ## The last one, while those who broke are still running off. Only to be seen: nothing hangs on it. Not saved.
var notices: Array[Dictionary] = []  ## Each with its "kind" and "day".
var ahead: RefCounted = null  ## The same, with one more wall that is only drawn. See Approach.lay_with().
var ahead_for := ""
var lay: RefCounted = null  ## What the walls shut in, or null until it is asked for. Not saved. See approach.gd.


## Whether the game doesn't stop for it. How a small raid ended is said at the foot of the screen.
func is_only_advice(place: int) -> bool:
	var kind := int(notices[place]["kind"])
	return kind in ADVICE_ONLY or kind == Notice.RESULT and notices[place].get("quiet", false)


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
		"is_on": is_on, "temper": temper, "quarrel": quarrel, "attacks": attacks, "next_raid": next_raid, "last_raid": last_raid, "due": due,
		"snipes": snipes, "next_snipe": next_snipe, "is_truce": is_truce, "peace_until": peace_until, "blood": blood, "taken": taken,
		"arms": arms, "drills": drills, "skill": ids.map(func(id: int) -> Array: return [id, skill[id]]),
		"fighters": fighters, "fighters_most": fighters_most, "town": town, "burnings": burnings, "burned_on": burned_on,
		"gone_on": gone_on, "friends_on": friends_on, "demand": demand.duplicate(), "word": word.duplicate(), "asked": asked, "asked_on": asked_on,
		"settled_until": settled_until, "refused_on": refused_on, "broke": broke,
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
	for key: String in ["quarrel", "attacks", "next_raid", "last_raid", "due", "snipes", "next_snipe", "blood", "taken", "arms", "killed", "lost",
			"fighters", "fighters_most", "burnings", "burned_on", "gone_on", "friends_on", "asked", "asked_on", "settled_until", "refused_on", "broke"]:
		set(key, int(data[key]))
	peace_until = int(data.get("peace_until", -1))  # Nobody could pay for it in older games.
	town = int(data["town"]) as Town
	demand = whole.call(data["demand"])
	word = whole.call(data["word"])
	skill.clear()
	for entry: Array in data["skill"]:
		skill[int(entry[0])] = int(entry[1])
	notices.assign(data["notices"].map(whole))
	battle = null
	leaving = null
	if not data["battle"].is_empty():
		battle = Battle.new()
		battle.from_dict(data["battle"])
