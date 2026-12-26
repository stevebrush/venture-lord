extends RefCounted
## The corn in one field, from sowing to the last ear picked.

const B := preload("res://scripts/sim/balance.gd")

enum State { NONE, SOWING, GROWING, RIPE }

var state := State.NONE
var soil := 100  ## Percent of a full harvest the ground is good for.
var days := 0  ## Since it was sown.
var wet_days := 0  ## How many of those it rained.
var hoed := 0  ## Person-ticks spent on keeping the weeds down.
var size := 0  ## Barrels it came to, once ripe.
var left := 0  ## How many of those are still to be picked.
var has_beans := false  ## Planted among the corn, as the neighbors do.
var trampled := 0  ## Percent of it, by raiders.
var last := -1  ## Barrels picked the last time, or -1 for never.


func sow(with_beans := false) -> void:
	state = State.SOWING
	has_beans = with_beans
	days = 0
	wet_days = 0
	hoed = 0
	trampled = 0


func start_growing() -> void:
	state = State.GROWING


## Another day of growing. Returns true if that made it ripe.
func new_day(raining: bool) -> bool:
	if state != State.GROWING:
		return false
	days += 1
	wet_days += int(raining)
	if days >= B.GROW_DAYS:
		ripen()
	return state == State.RIPE


func ripen() -> void:
	state = State.RIPE
	size = harvest_for(hoed, wet_days) * soil / 100 * (100 - trampled) / 100
	left = size


## Raiders go through it. `share` is how many percent they spoil.
func trample(share: int) -> void:
	trampled = mini(80, trampled + share)
	if state == State.RIPE:
		left = maxi(1, left - ceili(size * share / 100.0))


## Takes a barrel of it off the stalks. Returns true if that was the last.
func pick() -> bool:
	left -= 1
	if left > 0:
		return false
	last = size
	state = State.NONE
	return true


## The frost kills whatever is still standing. Returns the barrels lost.
func freeze() -> int:
	var lost := left if state == State.RIPE else 0
	last = size - left if state == State.RIPE else 0
	state = State.NONE
	left = 0
	return lost


## Hoeing there is to do now, in person-ticks. Weeds that aren't up yet can't be
## cleared, so nobody can work ahead.
func weeds() -> int:
	if state != State.GROWING:
		return 0
	return maxi(0, (days + 1) * _hoeing_a_day() - hoed)


## How well it has been hoed so far, out of 100.
func care() -> int:
	return 100 if days == 0 else mini(100, hoed * 100 / (days * _hoeing_a_day()))


## How much of the rain it needs has come so far, as a percentage.
func rain() -> int:
	return 100 if days == 0 else wet_days * 100 * B.GROW_DAYS / (days * B.WET_DAYS_WANTED)


## What it will come to if this many people go on working here, and the rest of
## the summer is a normal one.
func forecast(people: int) -> int:
	var days_left := B.GROW_DAYS - days
	var pace := mini(_hoeing_a_day(), people * B.TICKS_PER_DAY * B.HOEING_PACE / 100)
	return harvest_for(
		hoed + days_left * pace, wet_days + roundi(days_left * B.WET_DAYS_WANTED / float(B.GROW_DAYS))
	) * soil / 100 * (100 - trampled) / 100


## What it would come to with every hand it takes from now on, had it had all the rain or
## all the hoeing it wants until now. The other is as it is.
func at_best(all_rain: bool, all_hoeing: bool) -> int:
	var days_left := B.GROW_DAYS - days
	var pace := mini(_hoeing_a_day(), B.FIELD_HANDS * B.TICKS_PER_DAY)
	var wet := B.WET_DAYS_WANTED if all_rain else wet_days + roundi(days_left * B.WET_DAYS_WANTED / float(B.GROW_DAYS))
	return harvest_for((days if all_hoeing else 0) * _hoeing_a_day() + (0 if all_hoeing else hoed) + days_left * pace, wet) * soil / 100


## Barrels from this much hoeing and rain over the whole summer, on good ground.
func harvest_for(hoeing: int, rainy_days: int) -> int:
	var cared := mini(100, hoeing * 100 / (B.GROW_DAYS * _hoeing_a_day()))
	var fed := clampi(rainy_days * 100 / B.WET_DAYS_WANTED, B.DRY_HARVEST, B.WET_HARVEST)
	return (B.BEANS_HARVEST if has_beans else 100) * B.FIELD_HARVEST * (B.WEEDY_HARVEST + (100 - B.WEEDY_HARVEST) * cared / 100) * fed / 1000000


func _hoeing_a_day() -> int:
	return B.FIELD_HANDS * B.TICKS_PER_DAY * (B.BEANS_HOEING if has_beans else 100) / 100


func to_dict() -> Dictionary:
	return {
		"trampled": trampled,
		"state": state, "days": days, "wet_days": wet_days, "hoed": hoed,
		"size": size, "left": left, "last": last, "soil": soil, "has_beans": has_beans,
	}


func from_dict(data: Dictionary) -> void:
	state = int(data["state"]) as State
	days = int(data["days"])
	wet_days = int(data["wet_days"])
	hoed = int(data["hoed"])
	size = int(data["size"])
	left = int(data["left"])
	last = int(data["last"])
	soil = int(data["soil"])
	trampled = int(data.get("trampled", 0))
	has_beans = data["has_beans"]
