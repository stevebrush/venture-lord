extends RefCounted
## The whole colony as plain data, moved forward one fixed tick at a time.
##
## The same seed and the same commands always give the same result. Nothing here
## knows how the game is drawn. The view reads this state and changes it only
## through apply_command().
##
## This file holds the state, moves it on, takes the player's commands and saves it.
## Everything else is in a file for each system, such as farming.gd, as static
## functions that are given the colony. They change it, and keep nothing themselves.

const Training := preload("res://scripts/sim/training.gd")
const Tally := preload("res://scripts/sim/tally.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Children := preload("res://scripts/sim/children.gd")
const Footfall := preload("res://scripts/sim/footfall.gd")
const Weddings := preload("res://scripts/sim/weddings.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Arrival := preload("res://scripts/sim/arrival.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Weirs := preload("res://scripts/sim/weirs.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Dev := preload("res://scripts/sim/dev.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Food := preload("res://scripts/sim/food.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Health := preload("res://scripts/sim/health.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Names := preload("res://scripts/sim/names.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Place := preload("res://scripts/sim/place.gd")
const Planters := preload("res://scripts/sim/planters.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Roads := preload("res://scripts/sim/roads.gd")
const Research := preload("res://scripts/sim/research.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Supply := preload("res://scripts/sim/supply.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Story := preload("res://scripts/sim/story.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Water := preload("res://scripts/sim/water.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Body := preload("res://scripts/sim/body.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Worship := preload("res://scripts/sim/worship.gd")

## What a building needs next. A site moves between TIMBER and WORK as loads
## arrive and are used up. FELL is a lumber camp with trees still to cut. TEND is
## a place whose work never ends, like a kitchen. MOVE is the landing place with
## barrels that could go to a storehouse.
enum Stage { TIMBER, WORK, FELL, TEND, MOVE, DONE }

## Raise this whenever what is saved changes, as old games can't be loaded then.
const SAVE_VERSION := 134
const NOWHERE := Vector2i(-1, -1)

const MOST_NEWS := 60

var rng := RandomNumberGenerator.new()
var parties: Array[Expedition] = []  ## Out exploring, or about to be.
## What each party came back with, in order: its "goal" and which "stage" of it, how many
## "went" and came "back", the names of those "lost", whether anyone got to the "end" and
## home, how many "days" they took, how many cells they were the first to have "seen", and
## the fishing spots found as "fish", patches of good soil as "fields", and "greens". Also
## whether they "traded", and the barrels of "seed" and "food" they carried home.
var reports: Array[Dictionary] = []
## Each time explorers met a people for the first time: "who" (see peoples.gd), how many
## "went", or 0 if they came to the colony instead, and the "day".
var meetings: Array[Dictionary] = []
## What the advisers have stopped the governor to say: which "kind", on which "day". See
## warnings.gd.
var warnings: Array[Dictionary] = []
## What the engineer is working out how to build, or "" for nothing, and how many
## days' work he has done on each kind. See research.gd.
var studying := ""
var studied: Dictionary[String, int] = {}
## Who has come and stayed (Cards.Card), those who offer to now, each with a "card" and a "name", and how many times any have.
## See cards.gd.
var cards: Array[int] = []
var interpreter := ""  ## Who lives with the neighbors, and speaks for the colony there.
var hand: Array[Dictionary] = []
var hands := 0
var reputation := B.REPUTATION  ## With London, out of 100. See standing.gd.
## Each judgment, in order: the "day", the reputation "before" and "after", whether it was
## the "last", and the "matters" that were weighed, as [Standing.Matter, change, number].
var evaluations: Array[Dictionary] = []
var last_look := {"dead": 0, "corn": 0, "deserted": 0}  ## What there had been when they last judged.
var deserted: Array[Dictionary] = []  ## {"name", "day", "took"}, of those who ran off.
var ending := Standing.Ending.PLAYING
## The day that the colony came to each rank after the first, what has been ticked of the list for the next (Ranks.Goal),
## and how much of that since the last ship. See ranks.gd.
var ranked_on: Array[int] = []
var ticked: Array[int] = []
var ticked_lately := 0
var tick_count := 0
## The day from which the shallop is ready, or less than 0 if it is lost. See boats.gd.
var boat_from := B.BOAT_BUILT
var map := WorldMap.new()
var weather := Weather.new()
var neighbors := Neighbors.new()
## Those who live past the edge of the map, by the Expedition.Goal that is to go to them. They
## never come to the colony.
var others: Dictionary[int, Neighbors] = {}
var ship := Ship.new()
var war := WarState.new()  ## Raids, and the militia. See war.gd.
var settlers: Array[Settler] = []
var buildings: Array[Building] = []
## Where in those lists each was when last asked, by id, so that nobody has to go through them. Checked each
## time, so the lists can be changed freely. Not saved.
var _settler_at: Dictionary[int, int] = {}
var _building_at: Dictionary[int, int] = {}
var _workers: Dictionary[int, Array] = {}  ## Ids of those who work at each building, and those who live in it. Not saved.
var _residents: Dictionary[int, Array] = {}
var _counted := Vector2i(-1, -1)  ## What Settler.moves was then, and how many people there were.
var _answers: Dictionary[Variant, Variant] = {}  ## See once().
var _is_ticking := false
## Goods lying on the ground. The key is (x, y, good).
var piles: Dictionary[Vector3i, int] = {}
var copper := B.START_COPPER
var clapboard := 0  ## Loads split, and not yet sent home or put on walls. See clapboard.gd.
var staves := 0  ## Bundles of them made, and waiting for a ship.
var trees_felled := 0
var loads_cut := 0  ## Timber from all of them, and from those part cut.
var barrels_caught := 0
var deer_taken := 0
var fell_sick := 0  ## Times that anyone did.
var lumber_had := 0  ## What there was to begin with, and what the sailors have cut.
var fowl_taken := 0  ## Barrels of geese and ducks.
var barrels_smoked := 0
var thefts := 0
var thieves_caught := 0
var deterred_until := 0  ## The day until which thieves think twice. See discipline.gd.
## The broken barrels left where thieves ate, each the cell and the day it is gone.
var wrecks: Array[Vector3i] = []
var fires := 0  ## How many there have been.
## The one that is burning now: when it "began", in which building "first", the ids "saved"
## from it, and what is "burning", as [id, jumps from the first]. Then what is gone so far:
## "lost" buildings, the "food" in them and the "homeless". See fire.gd.
var fire := {}
## Where buildings burned, each as x, y, width, height and the day it is overgrown.
var ashes: Array[Array] = []
var barrels_cooked := 0
var barrels_eaten_cold := 0
var barrels_gone_bad := 0  ## Not counting the fresh catch.
var catch_gone_bad := 0
var catch_lost := 0  ## The same this week, and
var catch_lost_before := 0  ## in the week before. Only where people choose their own work.
var catch_told := -1000  ## The day that the player last heard of it.
var hogs := 0  ## See hogs.gd.
var hog_growth := 0  ## Toward the next, out of HOG_WHOLE, or if less than 0, toward the next to stray.
var rats_from := -1  ## The day that rats came ashore, or less than 0.
var barrels_gnawed := 0  ## Eaten by them.
var barrels_spoiled := 0  ## Bad ones that were lost, or thrown out.
var food_bought := 0
var seed_bought := 0
var store_answer := 0  ## Of PrivateStore.Answer, and the day it was given. See private_store.gd.
var store_answered := 0
var journal: Array[Dictionary] = []  ## The pages written so far, each a "page" (Story.Page), its "day" and what they say. See story.gd.
var guns := 0  ## Cannon that Captain Newport has left, and the day he did, or less than 0. See fort.gd.
var saluted_on := -1
var children: Array[Dictionary] = []  ## Each with an "id", "name", "is_girl", the day they were "born" and the id of their homestead, "place". See children.gd.
var next_child_id := 1
var trod: Dictionary[int, int] = {}  ## How much people have walked over each cell lately, by its index. See footfall.gd.
var wed_on := -1  ## The day of the last wedding, or -1. See weddings.gd.
var root_until := 0  ## The day that the root the neighbors gave for the sick runs out.
var seeds: Array[int] = [0, 0, 0, 0, 0]  ## How many times Crops.SEED_CELLS there is enough for, by Crops.Kind, where the player chooses what to sow.
var has_had_seed := false
var casks := 0  ## Of ale out of a ship, for the public houses. See public_house.gd.
## Barrels ready for a ship, the cargoes sent home, those not paid for yet, and how many more of those in `hand` may stay. See exports.gd.
var tar := 0
var leaf := 0  ## The same, of tobacco.
var cargoes := 0
var owed := 0
var choices := 0
var is_tidal := false  ## See Place. The shore is deadly in summer and fresh from autumn.
## Every kind of building that can be built, in the order that they could be.
var opened: Array[String] = []
var learned: Array[int] = []  ## What the neighbors have taught the colony. See gifts.gd.
var corn_grown := 0
var corn_before_season := 0  ## How much of that was before this planting season.
var last_season_corn := 0
var loads_burned := 0

var ration := B.Ration.FULL
var landed := 0  ## How many came ashore on the first day.
var stolen_on := -1000  ## The last day that anything was stolen or smashed.
var keeps_sabbath := false  ## Nobody works on Sundays but the cooks. See worship.gd.
var no_work_no_food := false  ## Those without work, or who won't, get starvation rations.
var rested_on := -100  ## The last day the Sabbath was kept.
var bodies: Array[Body] = []  ## The dead who lie unburied. See burial.gd.
var next_body_id := 0
var buried := 0
var deaths_lately: Array[int] = []  ## The days of them.
var last_harvest := -100  ## The day of it.
var last_safe_return := -100  ## The same, of explorers who lost nobody.
var last_rain := -100  ## The last day it rained.
var dead: Array[Dictionary] = []  ## "name" and the "day" they died.
## What has happened lately, for the player to be told. Each has a "kind":
##   "death" with a "name"
##   "set_upon", an exploring party on its way to its "goal", with how many were "lost"
##   "told" by the neighbors of places, with how many "fields" and "greens"
##   "food_bad", once a few barrels are, with where it is "at"
##   "outpost", finished, with its "name" and how many "fish" spots were seen from it
##   "storehouse", finished, with its "name" and the "barrels" still to move
##   "traded", for how much "food" and "seed"
##   "unlocked", more to build, and "by" what (Defs.Unlock)
##   "trader_away" for a while, with a "name"
##   "plant", "plant_soon" and "plant_late": it is time to, nearly too late to or
##       too late to plant, with how many "fields" haven't been
##   "frost_soon", with how many "fields" still have corn standing
##   "ripe", "harvest" when the last is picked, and "frost" when it kills what is
##       still standing, with the field's "name" and how much "corn"
##   "relief", corn that the neighbors of that "name" gave unasked, and how much "food"
##   "armed_men", when the neighbors first come
##   "far_smoke", when that of a town past the edge of the map is first seen
##   "copper_falls" in worth, as a ship's sailors trade it
##   "sailors_had" more "tools" from people, for how much "food"
##   "hog_gone", and "why": it was "stolen", or "strayed" with no pen. How many are "left"
##   "river_fresh" and "river_salt", as the time of year changes it
##   "ship_full", so that she sails
##   "burned", when a fire is out: how many buildings were "lost" and "saved", with how much
##       "food", and how many people it left "homeless"
##   "word_kept", when a promise to the neighbors has run its time: see patience.gd
##   "town_rebuilt", after it was burned: see town.gd
##   "hard_frost" sets in, with how many people are "exposed" to it
var news: Array[Dictionary] = []
var news_count := 0  ## Ever, so a view can tell when there is more.
## For testing: nobody gets hungry and nothing spoils.
var needs_off := false
## On trial, in Survival: people choose their own work, and need no tools for it. See choosing.gd.
var picks_work := false
var work_speed := 100  ## For testing: percent of how fast people usually work. They walk as they always do.
var unlock_all := false  ## For testing: everything can be built from the start.
## Goes up whenever trees, marks, piles or buildings change, so a view can tell
## when it needs to look again.
var revision := 0

var next_building_id := 1
var next_settler_id := 0
var banks: Dictionary[Vector3i, Vector2i] = {}  ## See Water.bank_by(). Not saved.


func setup(seed_value: int, place := Place.new()) -> void:
	rng.seed = seed_value
	map.generate(rng, place)
	neighbors.who = place.neighbors
	is_tidal = place.is_tidal
	picks_work = place.picks_work
	War.set_out(self, place)
	neighbors.bargains_hard = place.bargains_hard
	neighbors.relief_from = B.RELIEF_FROM if place.bargains_hard else -1
	for goal in place.others:
		others[goal] = Neighbors.new()
		others[goal].who = place.others[goal]
		others[goal].bargains_hard = place.bargains_hard

	var landing := Construction.add_building(self, Defs.LANDING, map.landing)
	landing.done = true
	landing.add(B.Good.FOOD, place.food)
	landing.add(B.Good.TIMBER, B.START_LUMBER)
	if not picks_work:  # Nobody needs any tools there.
		landing.add(B.Good.AXE, place.axes)
		landing.add(B.Good.HOOKS, place.hooks)
		landing.add(B.Good.MUSKET, place.muskets)
	copper = place.copper
	ship.is_real = place.keeps_history
	if picks_work:
		Crops.start(self)
	landed = place.settlers
	ship.food_sent = place.ship_food
	ship.is_often = place.picks_work and not place.keeps_history
	ship.brings_cards = place.picks_work
	map.block(landing.rect())

	var spots := Tasks.cells_around(self, landing.rect(), 45)
	var real: Array[String] = Planters.names() if place.keeps_history else ([] as Array[String])
	var names := Names.pick(rng, place.settlers, real)
	for i in place.settlers:
		var settler := Settler.new()
		settler.id = i
		settler.name = names[i]
		settler.pos = Vector2(spots[i % spots.size()])
		settler.wait = rng.randi_range(0, 200)
		settlers.append(settler)
	for skill: int in B.START_SKILLS:
		var left: int = B.START_SKILLS[skill]
		while left > 0:
			var settler := settlers[rng.randi_range(0, settlers.size() - 1)]
			if settler.skill == B.Skill.NONE:
				settler.skill = skill as B.Skill
				left -= 1
	weather.rainfall = place.rainfall
	weather.setup(rng)
	for settler in settlers:  # Their last meals were on different days.
		settler.hunger = rng.randi_range(0, B.MEAL)
		settler.burned = settler.hunger
		settler.since_meal = settler.hunger
	Newcomers.make_characters(self, settlers)
	if place.keeps_history or not picks_work:  # In Survival the chaplain comes by ship.
		_ordain(place)
		if picks_work:
			cards.append(Cards.Card.CHAPLAIN)
	if place.keeps_history:
		Planters.name_them(settlers, Planters.LANDED)
	next_settler_id = settlers.size()
	var dice := rng
	if place.map_seed >= 0:
		dice = RandomNumberGenerator.new()
		dice.seed = place.map_seed
	Fishing.stock_the_shore(self, dice)
	Fishing.know_the_near(self)
	Hunting.stock_the_woods(self)
	ship.plan(seed_value, 0)
	if place.ship_stays > 0:  # The ship that brought them lies at the landing place a while.
		ship.at = Ship.At.HERE
		ship.ticks_left = place.ship_stays * B.TICKS_PER_DAY
	Sight.look_from_the_ship(self)
	Sight.update(self)
	Story.begin(self)
	Construction.note_opened(self)


func tick() -> void:
	_answers.clear()
	_is_ticking = true
	_step()
	_is_ticking = false


## Something about the whole colony that many people ask in the same tick, such as how many are sick, is only worked
## out for the first of them. Between ticks it is always worked out anew, but for at_a_glance().
func once(what: Variant, work_out: Callable) -> Variant:
	if not _is_ticking:
		return work_out.call()
	if not _answers.has(what):
		_answers[what] = work_out.call()
	return _answers[what]


## The same for whoever only looks, such as a window that lists everyone. Nothing may change while it does.
func at_a_glance(look: Callable) -> Variant:
	if _is_ticking:
		return look.call()
	_answers.clear()
	_is_ticking = true
	var found: Variant = look.call()
	_is_ticking = false
	return found


func _step() -> void:
	if War.stops_the_clock(self):  # No time passes while the player watches a fight.
		Fighting.fight(self)
		return
	tick_count += 1
	weather.tick(rng)
	Winter.update(self)
	if tick_count % B.TICKS_PER_DAY == 0:
		map.breed_fish((B.WEIR_BREEDS if not picks_work and Gifts.knows(self, Gifts.Gift.WEIRS) else 100) * plenty())
		neighbors.new_day(day(), weather.raining)
		for goal in others:
			others[goal].new_day(day(), weather.raining)
		Trading.new_day(self)
		Water.tell_season(self)
		Lading.new_day(self)
		Sailors.new_day(self)
		Fire.new_day(self)
		Arrival.new_day(self)
		War.new_day(self)
		Story.new_day(self)
		Farming.new_farm_day(self)
		Housing.house_people(self)
		Burial.tidy(self)
		Hunting.new_day(self)
		Hunting.dismiss_if_hunted_out(self)
		Fishing.tell_season(self)
		Fishing.find_what_is_seen(self)
		Hunting.tell_season(self)
		Fishing.dismiss_if_fished_out(self)
		if Worship.is_rest_day(self):
			rested_on = day()
		Boats.new_day(self)
		Standing.new_day(self)
		Chapter.new_day(self)
		Ranks.new_day(self)
		Research.new_day(self)
		PrivateStore.new_day(self)
		Warnings.new_day(self)
		Construction.note_opened(self)
		Food.new_day(self)
		Rats.new_day(self)
		Repairs.new_day(self)
		Tally.new_day(self)
		Fittings.new_day(self)
		Hogs.new_day(self)
		Weddings.new_day(self)
		Homesteads.new_day(self)
		Children.new_day(self)
		Footfall.new_day(self)
		Dismantling.new_day(self)
		Woodcutting.new_day(self)
		Crews.fill_places(self)
		Discipline.new_day(self)
	Shifts.update(self)
	Tally.update(self)
	Choosing.update(self)
	if weather.raining and not Winter.is_snowing(self):
		last_rain = day()
	Trading.update_neighbors(self)
	Exploring.update_parties(self)
	Supply.update_ship(self)
	Fire.update(self)
	Farms.burn(self)
	for i in W.TICKS_AT_ONCE if war.battle != null and (war.battle.goes_on or picks_work) else 1:
		if war.battle != null and war.battle.is_small():
			Fighting.fight(self)
	for i in W.TICKS_AT_ONCE if picks_work else 1:
		Fighting.see_off(self)
	for settler: Settler in settlers.duplicate():  # Someone may run off.
		Tasks.update(self, settler)
	Sight.update(self)
	if needs_off:
		return
	for building in buildings:
		Food.spoil(self, building)
	for settler: Settler in settlers.duplicate():
		if settler.site >= 0 or not Exploring.is_away(self, settler):
			settler.live(Shifts.hungriest(self, settler))
		if settler.is_dead():
			Health.die(self, settler, "hunger")
		elif (tick_count + settler.id) % B.TICKS_PER_DAY == 0:
			Needs.new_day(self, settler)
			Morale.update_morale(self, settler)
			Discipline.update(self, settler)
			Health.update_health(self, settler)


## One of the first comes as the colony's chaplain: a steady man, who minds no work.
func _ordain(place: Place) -> void:
	for i in range(settlers.size() - 1, -1, -1):
		var settler := settlers[i]
		if settler.skill == B.Skill.NONE:
			settler.skill = B.Skill.CHAPLAIN
			settler.demeanor = B.Demeanor.STEADY
			settler.hates = Defs.Work.NONE
			if place.chaplain != "":
				settler.name = place.chaplain
			return


# --- Reading the state -------------------------------------------------------


## How many times as much fish and game there is as at Jamestown.
func plenty() -> int:
	return 1 if ship.is_real else B.PLENTY


func day() -> int:
	return tick_count / B.TICKS_PER_DAY


## Goods in store. Firewood already at a kitchen doesn't count.
## Barrels in store that have gone bad, whatever they were.
func total_bad() -> int:
	var total := 0
	for good: int in B.ROTTEN.values():
		total += total_stored(good)
	return total


func total_stored(good: int) -> int:
	var total := 0
	for building in buildings:
		if building.keeps(good):
			total += building.amount(good)
	return total


func total_on_ground(good: int) -> int:
	var total := 0
	for key in piles:
		if key.z == good:
			total += piles[key]
	return total


func total_carried(good: int) -> int:
	var total := 0
	for settler in settlers:
		if settler.carrying == good:
			total += settler.load
	return total


func settler_by_id(id: int) -> Settler:
	var at: int = _settler_at.get(id, -1)
	if at >= 0 and at < settlers.size() and settlers[at].id == id:
		return settlers[at]
	if id < 0:  # As for whoever has nobody.
		return null
	for settler in settlers:
		if settler.id == id:  # Someone has come or gone since.
			_settler_at.clear()
			for i in settlers.size():
				_settler_at[settlers[i].id] = i
			return settler
	return null


func idle_count() -> int:
	return workers_at(0).size()


## Those and whoever has work of their own: everyone who could be sent somewhere now.
func free_count() -> int:
	return settlers.filter(func(each: Settler) -> bool: return each.is_idle()).size()


## The ids of everyone sent to a building. Use 0 for the idle, which those with work of
## their own are not.
func workers_at(building_id: int) -> Array[int]:
	var ids: Array[int] = []
	if building_id != 0:
		_count_heads()
		ids.assign(_workers.get(building_id, []))
		return ids
	var busy := Crews.own_work(self)
	for settler in settlers:
		if settler.is_idle() and not busy.has(settler.id):
			ids.append(settler.id)
	return ids


## Whether anyone who is well and willing is at work somewhere.
func has_hands(building_id: int) -> bool:
	return workers_at(building_id).any(func(id: int) -> bool: return settler_by_id(id).sick == 0 and not settler_by_id(id).refuses)


## Everyone whose home a building is.
func residents_of(building_id: int) -> Array[Settler]:
	var found: Array[Settler] = []
	_count_heads()
	found.assign(_residents.get(building_id, []))
	return found


func _count_heads() -> void:
	var now := Vector2i(Settler.moves, settlers.size())
	if now == _counted:
		return
	_counted = now
	_workers.clear()
	_residents.clear()
	for settler in settlers:
		if settler.site != 0:
			if not _workers.has(settler.site):
				_workers[settler.site] = []
			_workers[settler.site].append(settler.id)
		if settler.home != 0:
			if not _residents.has(settler.home):
				_residents[settler.home] = []
			_residents[settler.home].append(settler)


## How much of something people are bringing here now.
func on_the_way(building: Building, good: int) -> int:
	var total := 0
	for settler in settlers:
		if settler.task == Settler.Task.HAUL and settler.to_id == building.id and settler.good == good:
			total += settler.load
	return total


func building_by_id(id: int) -> Building:
	var at: int = _building_at.get(id, -1)
	if at >= 0 and at < buildings.size() and buildings[at].id == id:
		return buildings[at]
	if id <= 0:  # As for whoever has no work.
		return null
	for building in buildings:
		if building.id == id:
			_building_at.clear()
			for i in buildings.size():
				_building_at[buildings[i].id] = i
			return building
	return null


func building_at(cell: Vector2i) -> Building:
	for building in buildings:
		if building.has_ground(cell):
			return building
	return null


## Barrels of everything that can be eaten and hasn't gone bad, wherever they are: in store, with
## the cooks, being carried, or waiting at a fishing stage or a hunter's camp to be fetched.
## What an outpost's builders have with them counts too. What is in people's lofts doesn't, as
## that is their own.
func total_food() -> int:
	var total := 0
	for good in B.FRESH:
		total += total_carried(good)
		for building in buildings:
			if building.keeps(good) or building.kind == Defs.OUTPOST:
				total += building.amount(good)
	return total


## How many people are out exploring, or about to be.
func away_count() -> int:
	return settlers.filter(func(each: Settler) -> bool: return each.site < 0).size()


func is_lost() -> bool:
	return settlers.is_empty()


# --- Commands ----------------------------------------------------------------


## The only way for the player to change anything. Returns "" if it worked, or
## the reason it didn't. Commands:
##   {"type": "place_building", "kind": String, "cell": Vector2i,
##       "workers": Array[int], "trees": Array[Vector2i], "crop": int}  trees are for a camp, and
##       the crop, a Crops.Kind, for a field where the player chooses it, or -1 to say so later
##   {"type": "choose_crop", "id": int, "crop": int}  what a field is to have next, or -1 for it to rest
##       (and for a farm "clearing", a Farms.Trees)
##   {"type": "clear_trees", "id": int, "how": int}  what to do about those in a farm, a Farms.Trees
##   {"type": "cancel_building", "id": int}  one that isn't finished
##   {"type": "empty_store", "id": int, "on": bool}  stops using a storehouse, so that
##       people sent there carry everything out of it, or takes it back into use
##   {"type": "move_goods", "id": int}  sends everyone idle to carry what is at the
##       landing place, an outpost or a storehouse to the storehouses. A storehouse goes
##       out of use
##   {"type": "dismantle", "id": int}  one that is finished
##   {"type": "send_workers", "id": int, "workers": Array[int]}  everyone there,
##       out of those who are there already and the idle
##   {"type": "open_place", "id": int, "on": bool}  where people choose their own work, whether they can choose this
##   {"type": "mend_first", "id": int, "on": bool}  has carpenters see to a building before the rest
##   {"type": "inspect_every", "id": int, "days": int}  how often they look one over
##   {"type": "renew", "id": int, "on": bool}  has them build an old one anew, or starts on a ruin. See repairs.gd
##   {"type": "set_places", "id": int, "count": int}  how many of them may
##   {"type": "free_people", "people": Array[int]}  makes them idle
##   {"type": "mark_trees", "camp": int, "rect": Rect2i, "marked": bool}
##   {"type": "cut_rations", "on": bool}
##   {"type": "clear_bad", "id": int}  throws out what has gone bad in a store
##   {"type": "keep_sabbath", "on": bool}  once there is a chapel
##   {"type": "no_work_no_food", "on": bool}  once there is a watch house
##   {"type": "explore", "goal": Expedition.Goal}  sends a party on the one trip there is
##       that way now, for the price of it. See Exploring.offer()
##   {"type": "load_lumber", "count": int}  on a ship that waits to be filled
##   {"type": "load_boards", "count": int}  the same, of clapboard
##   {"type": "build_carts", "id": int, "on": bool}  at a lumber camp
##   {"type": "build_weir", "id": int, "on": bool}  at a seine landing, once the neighbors have taught how
##   {"type": "upgrade", "id": int, "on": bool}  a cook fire into a kitchen or a sick tent into a sick house, where people choose their own work
##   {"type": "brew", "id": int, "on": bool}  whether a public house brews ale
##   {"type": "board_walls", "id": int, "on": bool}  puts clapboard on the walls of a
##       bunkhouse, or stops, which gives it all back
##   {"type": "fight_fire", "saved": Array[int], "pulled": Array[int]}  which buildings to keep a fire from, and to pull down before it
##   {"type": "answer_store", "answer": PrivateStore.Answer}  about the governor's own store
##   {"type": "sailors_build", "kind": String}  what Newport's sailors are to help with. See arrival.gd
##   {"type": "eat_seed"}  once there is nothing else
##   {"type": "trade", "seeds": int, "barrels": int, "axes": int, "gift": bool}
##       with visitors, or for a party in the neighbors' town: seed corn, and corn
##       to eat, for copper, axes for more corn, and a gift of copper
##   {"type": "choose_gift", "gift": Gifts.Gift}  one of those the visitors brought
##   {"type": "choose_card", "place": int}  whoever is there in `hand` stays, in Survival
##   {"type": "choose_pay", "pay": Exports.Pay}  what a ship pays for a cargo of tar or tobacco
##   {"type": "train", "id": int, "on": bool}  the men at a bulwark
##   {"type": "fit", "id": int, "on": bool, "of": int}  tight casks at a storehouse, a scarecrow or dog in a field (`of` is a Fittings.Of), or stone round a well. See fittings.gd
##   {"type": "slaughter", "count": int}  so many hogs
##   {"type": "send_hogs", "id": int, "farm": int}  those of a pen into a farm, where people choose their own work
##   {"type": "plan_road", "cells": Array[Vector2i]}  people clear one there, in Survival. What is in the way is left out
##   {"type": "take_up_road", "cells": Array[Vector2i]}  or gives up the plan for one
##   {"type": "call_hogs", "id": int}  home again
##   {"type": "forbid_sailors", "on": bool}  whether people may trade with a ship's sailors
##   {"type": "send_ship_home"}  before she has done what she came for
##   {"type": "end_visit"}  sends them home without trading
## Those to do with fighting are in war.gd.
## Those for testing begin with "dev_" and are in dev.gd.
func apply_command(command: Dictionary) -> String:
	match command["type"]:
		"place_building":
			return Construction.place_building(
				self, command["kind"], command["cell"], command["workers"], command["trees"],
				command.get("facing", 0), command.get("crop", -1), command.get("clearing", 0)
			)
		"cancel_building":
			return Dismantling.abandon(self, command["id"])
		"empty_store":
			return Hauling.empty_store(self, command["id"], command["on"])
		"move_goods":
			return Crews.move_goods(self, command["id"])
		"dismantle":
			return Dismantling.start(self, command["id"])
		"open_place":
			return Choosing.open_place(self, command["id"], command["on"])
		"brew":
			return PublicHouse.set_brewing(self, command["id"], command["on"])
		"upgrade":
			return Upgrades.set_upgrading(self, command["id"], command["on"])
		"train":
			return Training.set_training(self, command["id"], command["on"])
		"fit":
			return Fittings.set_fitting(self, command["id"], command["on"], command.get("of", 0))
		"choose_card":
			return Cards.choose(self, command["place"])
		"choose_pay":
			return Exports.choose_pay(self, command["pay"])
		"mend_first":
			return Repairs.mend_first(self, command["id"], command["on"])
		"inspect_every":
			return Repairs.set_every(self, command["id"], command["days"])
		"renew":
			return Repairs.renew(self, command["id"], command["on"])
		"set_places":
			return Choosing.set_places(self, command["id"], command["count"])
		"send_workers", "free_people" when picks_work:
			return "People choose their own work here."
		"send_workers":
			return Crews.send_workers(self, command["id"], command["workers"])
		"free_people":
			return Crews.free_people(self, command["people"])
		"mark_trees":
			return Woodcutting.mark_trees(self, command["camp"], command["rect"], command["marked"])
		"cut_rations":
			return Food.cut_rations(self, command["on"])
		"clear_bad":
			return Food.clear_bad(self, command["id"])
		"keep_sabbath":
			return Worship.keep_sabbath(self, command["on"])
		"no_work_no_food":
			return Discipline.rule_idle(self, command["on"])
		"study":
			return Research.study(self, command["kind"])
		"explore":
			return Exploring.explore(self, command["goal"])
		"board_walls":
			return Clapboard.board_walls(self, command["id"], command["on"])
		"build_carts":
			return Carts.set_building(self, command["id"], command["on"])
		"build_weir":
			return Weirs.set_building(self, command["id"], command["on"])
		"load_boards":
			return Clapboard.load_boards(self, command["count"])
		"load_lumber":
			return Lading.load_lumber(self, command["count"])
		"plan_road":
			return Roads.plan(self, command["cells"])
		"take_up_road":
			return Roads.take_up(self, command["cells"])
		"send_hogs":
			return Hogs.send(self, command["id"], command["farm"])
		"call_hogs":
			return Hogs.call_home(self, command["id"])
		"slaughter":
			return Hogs.slaughter(self, command["count"])
		"forbid_sailors":
			return Sailors.forbid(self, command["on"])
		"send_ship_home":
			return Sailors.send_home(self)
		"answer_store":
			return PrivateStore.answer(self, int(command["answer"]) as PrivateStore.Answer)
		"sailors_build":
			return Arrival.set_to_build(self, command["kind"])
		"fight_fire":
			return Fire.fight(self, command["saved"], command.get("pulled", []))
		"choose_crop":
			return Crops.choose(self, command["id"], command["crop"])
		"clear_trees":
			return Farms.clear_trees(self, command["id"], command["how"])
		"eat_seed":
			return Farming.eat_seed(self)
		"trade":
			return Trading.trade(self, command["seeds"], command["barrels"], command["axes"], command["gift"])
		"choose_gift":
			return Trading.choose_gift(self, command["gift"])
		"end_visit":
			return Trading.end_visit(self)
	if War.COMMANDS.has(command["type"]):
		return War.apply(self, command)
	if String(command["type"]).begins_with("dev_"):
		return Dev.apply(self, command)
	return "Unknown command."


## `where` is what it is about, if the player can be shown it: a building, one of the settlers, or a cell.
func tell(item: Dictionary, where: Variant = null) -> void:
	item["day"] = day()
	if where is Building:
		item["id"] = where.id
	elif where is Settler:
		item["who"] = where.id
	elif where is Vector2i and where != NOWHERE:
		item["x"] = where.x
		item["y"] = where.y
	news.append(item)
	news_count += 1
	if news.size() > MOST_NEWS:
		news.pop_front()


# --- Saving ------------------------------------------------------------------


func to_json() -> String:
	return JSON.stringify(to_dict(), "", true, true)


## Each cell and how much, one after the other.
func _trod_to_save() -> Array[int]:
	var flat: Array[int] = []
	for at in trod:
		flat.append(at)
		flat.append(trod[at])
	return flat


func to_dict() -> Dictionary:
	var settler_list := []
	for settler in settlers:
		settler_list.append(settler.to_dict())
	var building_list := []
	for building in buildings:
		building_list.append(building.to_dict())
	var pile_keys := piles.keys()
	pile_keys.sort()
	var pile_list := []
	for key: Vector3i in pile_keys:
		pile_list.append([key.x, key.y, key.z, piles[key]])
	return {
		"version": SAVE_VERSION,
		# 64-bit numbers don't survive JSON, so these are kept as text.
		"rng_seed": str(rng.seed),
		"rng_state": str(rng.state),
		"tick_count": tick_count,
		"trees_felled": trees_felled,
		"loads_cut": loads_cut,
		"barrels_caught": barrels_caught,
		"deer_taken": deer_taken,
		"fowl_taken": fowl_taken, "fell_sick": fell_sick, "lumber_had": lumber_had,
		"barrels_smoked": barrels_smoked,
		"thefts": thefts,
		"wrecks": wrecks.map(func(wreck: Vector3i) -> Array: return [wreck.x, wreck.y, wreck.z]),
		"fires": fires,
		"fire": fire.duplicate(true),
		"ashes": ashes.duplicate(true),
		"deserted": deserted.duplicate(true),
		"thieves_caught": thieves_caught,
		"deterred_until": deterred_until,
		"barrels_cooked": barrels_cooked,
		"barrels_eaten_cold": barrels_eaten_cold,
		"barrels_gone_bad": barrels_gone_bad,
		"catch_gone_bad": catch_gone_bad,
		"catch_lost": catch_lost,
		"catch_lost_before": catch_lost_before,
		"catch_told": catch_told,
		"hogs": hogs,
		"hog_growth": hog_growth,
		"rats_from": rats_from,
		"barrels_gnawed": barrels_gnawed,
		"barrels_spoiled": barrels_spoiled,
		"landed": landed,
		"keeps_sabbath": keeps_sabbath,
		"stolen_on": stolen_on,
		"no_work_no_food": no_work_no_food,
		"rested_on": rested_on,
		"bodies": bodies.map(func(body: Body) -> Dictionary: return body.to_dict()),
		"next_body_id": next_body_id,
		"buried": buried,
		"food_bought": food_bought,
		"seed_bought": seed_bought,
		"root_until": root_until, "wed_on": wed_on, "children": children.duplicate(true), "next_child_id": next_child_id, "trod": _trod_to_save(), "store_answer": store_answer, "store_answered": store_answered, "journal": journal.duplicate(true), "guns": guns, "saluted_on": saluted_on,
		"has_had_seed": has_had_seed,
		"seeds": seeds.duplicate(),
		"casks": casks, "tar": tar, "leaf": leaf, "cargoes": cargoes, "owed": owed, "choices": choices,
		"is_tidal": is_tidal,
		"opened": opened.duplicate(),
		"learned": learned.duplicate(),
		"corn_grown": corn_grown,
		"corn_before_season": corn_before_season,
		"last_season_corn": last_season_corn,
		"boat_from": boat_from,
		"parties": parties.map(func(each: Expedition) -> Dictionary: return each.to_dict()),
		"reports": reports.duplicate(true),
		"meetings": meetings.duplicate(true),
		"warnings": warnings.duplicate(true),
		"studying": studying,
		"cards": cards.duplicate(),
		"interpreter": interpreter,
		"hand": hand.duplicate(true),
		"hands": hands,
		"studied": studied.duplicate(),
		"reputation": reputation,
		"evaluations": evaluations.duplicate(true),
		"last_look": last_look.duplicate(),
		"ending": ending,
		"ranked_on": ranked_on.duplicate(), "ticked": ticked.duplicate(), "ticked_lately": ticked_lately,
		"unlock_all": unlock_all,
		"copper": copper,
		"staves": staves,
		"clapboard": clapboard,
		"neighbors": neighbors.to_dict(),
		"others": others.keys().map(func(goal: int) -> Array: return [goal, others[goal].to_dict()]),
		"ship": ship.to_dict(),
		"war": war.to_dict(),
		"next_settler_id": next_settler_id,
		"loads_burned": loads_burned,
		"ration": ration,
		"dead": dead.duplicate(true),
		"deaths_lately": deaths_lately.duplicate(),
		"last_harvest": last_harvest,
		"last_safe_return": last_safe_return,
		"last_rain": last_rain,
		"news": news.duplicate(true),
		"news_count": news_count,
		"needs_off": needs_off,
		"picks_work": picks_work,
		"work_speed": work_speed,
		"next_building_id": next_building_id,
		"map": map.to_dict(),
		"weather": weather.to_dict(),
		"settlers": settler_list,
		"buildings": building_list,
		"piles": pile_list,
	}


## JSON turns every number into a decimal. These lists only hold whole ones.
func _whole_numbers(list: Array) -> Array:
	return list.map(_whole)


static func _whole(value: Variant) -> Variant:
	if value is float:
		return int(value)
	if value is Array:
		return value.map(_whole)
	if value is Dictionary:
		var copy := {}
		for key: String in value:
			copy[key] = _whole(value[key])
		return copy
	return value


func from_dict(data: Dictionary) -> void:
	rng.seed = String(data["rng_seed"]).to_int()
	rng.state = String(data["rng_state"]).to_int()
	tick_count = int(data["tick_count"])
	trees_felled = int(data["trees_felled"])
	loads_cut = int(data["loads_cut"])
	barrels_caught = int(data["barrels_caught"])
	deer_taken = int(data["deer_taken"])
	fowl_taken = int(data["fowl_taken"])
	fell_sick = int(data["fell_sick"])
	lumber_had = int(data["lumber_had"])
	barrels_smoked = int(data["barrels_smoked"])
	thefts = int(data["thefts"])
	wrecks.clear()
	for entry: Array in data["wrecks"]:
		wrecks.append(Vector3i(int(entry[0]), int(entry[1]), int(entry[2])))
	fires = int(data["fires"])
	fire = _whole(data["fire"])
	ashes.assign(_whole_numbers(data["ashes"]))
	deserted.assign(data["deserted"].map(func(each: Dictionary) -> Dictionary: return _whole(each)))
	thieves_caught = int(data["thieves_caught"])
	deterred_until = int(data["deterred_until"])
	barrels_cooked = int(data["barrels_cooked"])
	barrels_eaten_cold = int(data["barrels_eaten_cold"])
	barrels_gone_bad = int(data["barrels_gone_bad"])
	catch_gone_bad = int(data["catch_gone_bad"])
	catch_lost = int(data["catch_lost"])
	catch_lost_before = int(data["catch_lost_before"])
	catch_told = int(data["catch_told"])
	hogs = int(data["hogs"])
	hog_growth = int(data["hog_growth"])
	rats_from = int(data["rats_from"])
	barrels_gnawed = int(data["barrels_gnawed"])
	barrels_spoiled = int(data["barrels_spoiled"])
	landed = int(data["landed"])
	keeps_sabbath = data["keeps_sabbath"]
	stolen_on = int(data["stolen_on"])
	no_work_no_food = data["no_work_no_food"]
	rested_on = data["rested_on"]
	bodies.clear()
	for each: Dictionary in data["bodies"]:
		var body := Body.new()
		body.from_dict(each)
		bodies.append(body)
	next_body_id = int(data["next_body_id"])
	buried = int(data["buried"])
	food_bought = int(data["food_bought"])
	seed_bought = int(data["seed_bought"])
	wed_on = int(data["wed_on"])
	children.clear()
	for child: Dictionary in data["children"]:
		children.append({"id": int(child["id"]), "name": child["name"], "is_girl": child["is_girl"], "born": int(child["born"]), "place": int(child["place"])})
	next_child_id = int(data["next_child_id"])
	trod.clear()
	for i in data["trod"].size() / 2:
		trod[int(data["trod"][i * 2])] = int(data["trod"][i * 2 + 1])
	root_until = int(data["root_until"])
	store_answer = int(data["store_answer"])
	store_answered = int(data["store_answered"])
	guns = int(data["guns"])
	journal.assign(_whole_numbers(data["journal"]))
	saluted_on = int(data["saluted_on"])
	has_had_seed = data["has_had_seed"]
	casks = int(data["casks"])
	tar = int(data["tar"])
	leaf = int(data["leaf"])
	cargoes = int(data["cargoes"])
	owed = int(data["owed"])
	choices = int(data["choices"])
	seeds.assign(data["seeds"].map(func(each: float) -> int: return int(each)))
	is_tidal = data["is_tidal"]
	opened.assign(data["opened"])
	learned.clear()
	for lesson: Variant in data["learned"]:
		learned.append(int(lesson))
	corn_grown = int(data["corn_grown"])
	corn_before_season = int(data["corn_before_season"])
	last_season_corn = int(data["last_season_corn"])
	unlock_all = data["unlock_all"]
	boat_from = int(data["boat_from"])
	parties.clear()
	for entry: Dictionary in data["parties"]:
		var party := Expedition.new()
		party.from_dict(entry)
		parties.append(party)
	reports.assign(_whole_numbers(data["reports"]))
	meetings.assign(_whole_numbers(data["meetings"]))
	warnings.assign(_whole_numbers(data["warnings"]))
	studying = data["studying"]
	interpreter = data["interpreter"]
	cards.assign(data["cards"].map(func(each: float) -> int: return int(each)))
	hand.assign(_whole_numbers(data["hand"]))
	hands = int(data["hands"])
	studied.clear()
	for kind: String in data["studied"]:
		studied[kind] = int(data["studied"][kind])
	reputation = int(data["reputation"])
	evaluations.assign(_whole_numbers(data["evaluations"]))
	last_look = _whole(data["last_look"])
	ending = int(data["ending"]) as Standing.Ending
	ranked_on.clear()
	for on: Variant in data["ranked_on"]:
		ranked_on.append(int(on))
	ticked.clear()
	for goal: Variant in data["ticked"]:
		ticked.append(int(goal))
	ticked_lately = int(data["ticked_lately"])
	copper = int(data["copper"])
	staves = int(data["staves"])
	clapboard = int(data["clapboard"])
	neighbors.from_dict(data["neighbors"])
	others.clear()
	for each: Array in data["others"]:
		others[int(each[0])] = Neighbors.new()
		others[int(each[0])].from_dict(each[1])
	ship.from_dict(data["ship"])
	war = WarState.new()
	war.from_dict(data.get("war", {}), _whole)
	next_settler_id = int(data["next_settler_id"])
	loads_burned = int(data["loads_burned"])
	ration = int(data["ration"]) as B.Ration
	dead.assign(_whole_numbers(data["dead"]))
	deaths_lately.clear()
	for when: Variant in data["deaths_lately"]:
		deaths_lately.append(int(when))
	last_harvest = int(data["last_harvest"])
	last_safe_return = int(data["last_safe_return"])
	last_rain = int(data["last_rain"])
	news.assign(_whole_numbers(data["news"]))
	news_count = int(data["news_count"])
	needs_off = data["needs_off"]
	picks_work = data["picks_work"]
	work_speed = int(data["work_speed"])
	next_building_id = int(data["next_building_id"])
	map.from_dict(data["map"])
	weather.from_dict(data["weather"])
	settlers.clear()
	for entry: Dictionary in data["settlers"]:
		var settler := Settler.new()
		settler.from_dict(entry)
		settlers.append(settler)
	buildings.clear()
	for entry: Dictionary in data["buildings"]:
		var building := Building.new()
		building.from_dict(entry)
		buildings.append(building)
		if building.kind == Defs.GRAVEYARD and building.done:
			map.wall_in(building.rect())
		elif building.is_farm() and building.done:
			map.wall_in(building.field())
	piles.clear()
	for entry: Array in data["piles"]:
		if int(entry[3]) > 0:  # Some saves have piles of nothing.
			piles[Vector3i(int(entry[0]), int(entry[1]), int(entry[2]))] = int(entry[3])
	revision += 1
