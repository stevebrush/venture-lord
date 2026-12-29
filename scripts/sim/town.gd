extends RefCounted
## The neighbors' town: how many men they have to fight with, and what comes of burning it.
##
## Whatever they lose in a raid or at home, they are fewer by, and it takes them long to make that
## good. If their town is burned they build it again, angrier than before. But if they have too few
## men left by then to hold their land, they go to live with others and don't come back. The colony has
## peace from them and their old fields, and has lost those it traded with. Their friends come once to
## make it pay.
##
## Their women and children go into the woods before anyone can reach the town, as they did in life when
## there was warning. At Jamestown it happened in August 1610, after this game ends: see peoples.gd.
##
## Part of the fighting, and gone when that is turned off.

const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Place := preload("res://scripts/sim/place.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const Town := WarState.Town


## Whether anyone lives there now.
static func stands(sim: Colony) -> bool:
	return sim.war.town == Town.STANDS


## Whether they have left for good.
static func is_gone(sim: Colony) -> bool:
	return sim.war.town == Town.GONE


static func set_out(sim: Colony) -> void:
	sim.war.fighters_most = W.FIGHTERS[sim.war.temper]
	sim.war.fighters = sim.war.fighters_most


static func new_day(sim: Colony) -> void:
	var war := sim.war
	if is_gone(sim):
		_let_their_friends_come(sim)
		return
	if sim.day() % W.FIGHTER_EVERY == 0:
		war.fighters = mini(war.fighters_most, war.fighters + 1)
	if war.town == Town.BURNED and sim.day() - war.burned_on >= W.REBUILDS:
		war.town = Town.STANDS
		sim.tell({"kind": "town_rebuilt", "name": sim.neighbors.people()["name"]})
		sim.revision += 1


# --- Men ---------------------------------------------------------------------


## They have so many fewer, out of a band in which others may have come with them.
static func lose(sim: Colony, down: int, band: int) -> void:
	var share := mini(band, sim.war.fighters)
	sim.war.fighters -= mini(sim.war.fighters, roundi(down * share / float(maxi(1, band))))


## How many of them can come to raid.
static func raiders(sim: Colony, wanted: int) -> int:
	return mini(wanted, sim.war.fighters)


## How many are at home when someone marches on it.
static func defenders(sim: Colony) -> int:
	return maxi(W.DEFENDERS_LEAST, sim.war.fighters * sim.rng.randi_range(W.AT_HOME.x, W.AT_HOME.y) / 100)


## Where people choose their own work, others come along with them.
static func is_too_weak_to_raid(sim: Colony) -> bool:
	return is_gone(sim) or not sim.picks_work and sim.war.fighters < W.RAID_LEAST


## Whether they would leave if their town burned now.
static func would_leave(sim: Colony) -> bool:
	return sim.war.fighters * 100 < sim.war.fighters_most * W.LEAVES_BELOW


# --- Burning it --------------------------------------------------------------


static func burn(sim: Colony) -> void:
	var war := sim.war
	war.burnings += 1
	war.burned_on = sim.day()
	war.town = Town.BURNED
	var near := sim.neighbors
	near.regard = maxi(0, near.regard - W.BURNING_ANGERS)
	for goal in sim.others:
		sim.others[goal].regard = maxi(0, sim.others[goal].regard - W.ALLIES_CARE)
	if would_leave(sim):
		_leave(sim)
	sim.revision += 1


## They go to live with others, and their clearing is good land that is nobody's.
static func _leave(sim: Colony) -> void:
	var war := sim.war
	war.town = Town.GONE
	war.gone_on = sim.day()
	war.fighters = 0
	war.next_raid = -1
	war.snipes = 0
	war.next_snipe = -1
	war.is_truce = true  # There is nobody left to be at war with.
	war.blood = 0
	war.demand = {}
	war.word = {}
	war.friends_on = sim.day() + sim.rng.randi_range(W.FRIENDS_AFTER.x, W.FRIENDS_AFTER.y)
	var near := sim.neighbors
	near.regard = 0
	near.visit = Neighbors.Visit.AWAY
	near.path.clear()
	near.gifts.clear()
	near.owes_gift = false
	sim.map.clear_town()
	war.notice(WarState.Notice.LEFT, sim.day())


# --- Their friends -----------------------------------------------------------


static func _let_their_friends_come(sim: Colony) -> void:
	var war := sim.war
	if war.friends_on < 0:
		return
	if sim.day() == war.friends_on - W.FRIENDS_SEEN and not sim.picks_work:
		war.notice(WarState.Notice.FRIENDS, sim.day())
	if sim.day() < war.friends_on or war.battle != null:
		return
	war.friends_on = -1
	war.attacks += 1
	war.last_raid = sim.day()
	var size: int = W.FRIENDS_SIZE[war.temper]
	Fighting.begin(sim, Battle.Kind.ATTACK, size, 2)
	if war.battle != null:
		war.battle.is_revenge = true
