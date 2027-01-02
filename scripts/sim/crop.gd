extends RefCounted
## What grows in one field, from sowing to the last of it picked. It is maize, unless the player can choose: see
## crops.gd.

const B := preload("res://scripts/sim/balance.gd")
const Crops := preload("res://scripts/sim/crops.gd")

enum State { NONE, SOWING, GROWING, RIPE }

var state := State.NONE
var kind := 0  ## A Crops.Kind, which is what it was if nothing grows now, until something else is chosen.
## Where the player chooses what is sown: whether that is `kind` for the next time, or for the ground to rest. It is neither
## after a harvest, until the player says which.
var planned := true
var fallow := false
var rested := 0  ## Days that it has been left to rest, all at one go.
var natural := 100  ## What the soil was before anything was grown in it.
var full := B.FIELD_HARVEST  ## Barrels it would come to on soil of 100.
var cells := 0  ## Of a farm that it is sown on, or 0 for a field of the older rules, which are all alike.
var seed := 0  ## How much went into the ground.
var on_hill := false  ## In rows along a slope.
var soil := 100  ## Percent of a full harvest the ground is good for.
var days := 0  ## Since it was sown.
var wet_days := 0  ## How many of those it rained.
var hoed := 0  ## Person-ticks spent on keeping the weeds down.
var size := 0  ## Barrels it came to, once ripe.
var left := 0  ## How many of those are still to be picked.
var has_beans := false  ## Planted among the corn, as the neighbors do.
var has_scarecrow := false  ## In the field, which stays there from crop to crop. See fittings.gd.
var has_dog := false  ## The same.
var trampled := 0  ## Percent of it, trodden down or burned by raiders before it was ripe.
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
	if days >= grow_days():
		ripen()
	return state == State.RIPE


func ripen() -> void:
	state = State.RIPE
	size = harvest_for(hoed, wet_days) * soil / 100 * (100 - trampled) / 100
	left = size


## Whether it is empty, and nobody has said what comes next.
func is_undecided() -> bool:
	return state == State.NONE and not planned and not fallow


## How much of its soil is left, as a percentage of what it was at first.
func strength(of := soil) -> int:
	return roundi(of * 100.0 / maxi(1, natural))


## Raiders go through it. `share` is how many percent they spoil.
func trample(share: int) -> void:
	trampled = mini(80, trampled + share)
	if state == State.RIPE:
		left = maxi(1, left - ceili(size * share / 100.0))


## Fire has left only so many of the squares that were sown.
func burn_down(standing: int) -> void:
	if state == State.RIPE:  # By how many squares it came ripe on.
		left = mini(left, maxi(1, size * 100 * standing / maxi(1, cells * (100 - trampled))))
	else:
		trampled = mini(99, 100 - standing * 100 / maxi(1, cells))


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
	return 100 if days == 0 or hoeing() == 0 else mini(100, hoed * 100 / (days * _hoeing_a_day()))


## How much of the rain it needs has come so far, as a percentage.
func rain() -> int:
	return 100 if days == 0 else wet_days * 100 * grow_days() / (days * wet_wanted())


## What it will come to if this many people go on working here, and the rest of
## the summer is a normal one.
func forecast(people: int) -> int:
	var days_left := grow_days() - days
	var pace := mini(_hoeing_a_day(), people * B.TICKS_PER_DAY * B.HOEING_PACE / 100)
	return harvest_for(
		hoed + days_left * pace, wet_days + roundi(days_left * wet_wanted() / float(grow_days()))
	) * soil / 100 * (100 - trampled) / 100


## What it would come to with every hand it takes from now on, had it had all the rain or
## all the hoeing it wants until now. The other is as it is.
func at_best(all_rain: bool, all_hoeing: bool) -> int:
	var days_left := grow_days() - days
	var pace := _hoeing_a_day()
	var wet := wet_wanted() if all_rain else wet_days + roundi(days_left * wet_wanted() / float(grow_days()))
	return harvest_for((days if all_hoeing else 0) * _hoeing_a_day() + (0 if all_hoeing else hoed) + days_left * pace, wet) * soil / 100


## Barrels from this much hoeing and rain over the whole summer, on good ground.
func harvest_for(hoeing: int, rainy_days: int) -> int:
	var cared := 100 if hoeing() == 0 else mini(100, hoeing * 100 / (grow_days() * _hoeing_a_day()))
	var fed := clampi(rainy_days * 100 / wet_wanted(), B.DRY_HARVEST, B.WET_HARVEST)
	return (B.BEANS_HARVEST if has_beans else 100) * (full * guarded(kind) / 100) * (B.WEEDY_HARVEST + (100 - B.WEEDY_HARVEST) * cared / 100) * fed / 1000000


## What a scarecrow against birds and a dog against deer make of a harvest, as a percentage. Nothing eats tobacco.
func guarded(of: int) -> int:
	return 100 + (B.GUARD_SAVES * (int(has_scarecrow) + int(has_dog)) if Crops.is_food(of) else 0)


func _hoeing_a_day() -> int:
	if cells > 0:  # As much as the people that its land takes can do.
		return cells * B.TICKS_PER_DAY * Crops.PACE * hoeing() * (B.BEANS_HOEING if has_beans else 100) / (B.CELLS_EACH * 1000000)
	return B.FIELD_HANDS * B.TICKS_PER_DAY * (B.BEANS_HOEING if has_beans else 100) / 100 * hoeing() / 100


func grow_days() -> int:
	return Crops.KINDS[kind]["days"]


## Days of rain it wants while it grows.
func wet_wanted() -> int:
	return maxi(1, B.WET_DAYS_WANTED * grow_days() / B.GROW_DAYS)


## How much of the hoeing that maize takes, as a percentage.
func hoeing() -> int:
	return Crops.KINDS[kind]["hoeing"]


func good() -> B.Good:
	return Crops.KINDS[kind]["good"]


func is_hardy() -> bool:
	return Crops.KINDS[kind].get("hardy", false)


func to_dict() -> Dictionary:
	return {
		"trampled": trampled, "kind": kind, "full": full, "cells": cells, "seed": seed, "on_hill": on_hill,
		"state": state, "days": days, "wet_days": wet_days, "hoed": hoed,
		"size": size, "left": left, "last": last, "soil": soil, "has_beans": has_beans, "has_scarecrow": has_scarecrow, "has_dog": has_dog,
		"planned": planned, "fallow": fallow, "rested": rested, "natural": natural,
	}


func from_dict(data: Dictionary) -> void:
	state = int(data["state"]) as State
	kind = int(data["kind"])
	full = int(data["full"])
	cells = int(data["cells"])
	seed = int(data["seed"])
	on_hill = data["on_hill"]
	days = int(data["days"])
	wet_days = int(data["wet_days"])
	hoed = int(data["hoed"])
	size = int(data["size"])
	left = int(data["left"])
	last = int(data["last"])
	soil = int(data["soil"])
	trampled = int(data.get("trampled", 0))
	has_beans = data["has_beans"]
	has_scarecrow = data.get("has_scarecrow", false)
	has_dog = data.get("has_dog", false)
	planned = data["planned"]
	fallow = data["fallow"]
	rested = int(data["rested"])
	natural = int(data["natural"])
