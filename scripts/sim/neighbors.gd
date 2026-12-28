extends RefCounted
## The people who already live here. Once they have been met, some of them come to the
## colony with food and seed corn, and now and then with a gift. They have good years and
## bad, want some things more than others, and remember how they have been treated.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")

## Where the trading party is.
enum Visit { AWAY, COMING, HERE, GOING }

var who: String = Peoples.PASPAHEGH
var is_met := false  ## Whether explorers have been to their town, or they have come to the colony.
var regard := B.REGARD  ## What they think of the colony, from 0 to 100.
var harvest := 100  ## Their last one, as a percentage of a normal year's.
var wet_days := 0  ## This growing season.
var copper_had := 0  ## What they have had lately, in hundredths. It makes them
var axes_had := 0  ## want less of it, and wears off.
var food_gone := 0  ## Food they have parted with lately, the same way. They have less to spare.

var visit := Visit.AWAY
var ticks_left := 0  ## Until they set out, or go home.
var home := Vector2i.ZERO  ## Where they come out of the woods.
var pos := Vector2.ZERO
var path: Array[Vector2i] = []

## The last time they came to trade: the day, or -1, and what they asked for a
## barrel of seed corn and of food, in copper, and gave for an axe, in barrels.
var last_visit := -1
var visits := 0  ## How many times they have come.
var last_seed := 0
var last_food := 0
var last_axe := 0

## This visit: what they have brought, and how it has gone.
var food := 0
var seed := 0
var wants_axes := false  ## More than copper. Otherwise the other way round.
var pleased := false  ## They got something out of coming.
var last_deal := -1  ## The day that a bargain in their town last made them better friends, or -1.
var gifts: Array[int] = []  ## To choose from, until the player has. See gifts.gd.

## Whether they come first and bargain as those round Jamestown did. See Place.
var bargains_hard := false
var relief_from := -1  ## The day from which they give corn to those short of it, or less than 0.
var helped := 0  ## How many times they have brought food to the starving,
var helped_on := -1  ## and the last day they set out to, or -1.
var given := 0  ## Barrels they have brought this time, for nothing.
var presses := 100  ## Percent of the usual that they ask, having seen how things are.
var copper_worth := 100  ## Percent of what it was. Sailors trade it away.

var gifts_had := 0  ## How many the colony has given them,
var gift_days: Array[int] = []  ## and the days of those of the last year.
var owes_gift := false  ## They have been given one, and will bring one when they next come.


## Their people's "name", its "leader", and the "speaker" who comes to the colony.
func people() -> Dictionary:
	return Peoples.PEOPLES[who]


func is_about() -> bool:
	return visit != Visit.AWAY


## Whether these are the ones who come to see who has landed, and not to trade.
func only_looks() -> bool:
	return bargains_hard and visits == (0 if visit in [Visit.AWAY, Visit.COMING] else 1)


## How many of them have come, or are on the way.
func party_size() -> int:
	return B.FIRST_MEN if only_looks() else B.VISITORS


## Whether they are too busy at home to go visiting.
func stays_home(day: int) -> bool:
	var month: int = Calendar.date(day)["month"]
	return bargains_hard and month >= B.STAY_HOME.x and month <= B.STAY_HOME.y


## Things wear off from day to day, and rain makes their harvest.
func new_day(day: int, raining: bool) -> void:
	copper_had = copper_had * B.GLUT_LASTS / 100
	axes_had = axes_had * B.GLUT_LASTS / 100
	food_gone = food_gone * B.GLUT_LASTS / 100
	var date := Calendar.date(day)
	if date["month"] >= B.GROWS_FROM and date["month"] <= B.GROWS_TO:
		wet_days += int(raining)
	elif date["month"] == B.GROWS_TO + 1 and date["day"] == 1:
		harvest = clampi(wet_days * 100 / B.WET_SUMMER, B.WORST_HARVEST, B.BEST_HARVEST)
		wet_days = 0


## What a barrel of food is worth to them. More when they are short of it, and
## less to people they like. `asks` is the percent of the usual that they want here, in copper.
func barrel_worth(day: int, asks := 100) -> int:
	var worth: int = B.FOOD_WORTH[int(Calendar.date(day)["month"]) - 1]
	worth = worth * 100 / harvest
	return maxi(1, worth * (120 - regard * 2 / 5) / 100 * presses / 100 * asks / 100)


## What a bargain comes to: the "copper" they want for this many barrels of seed
## corn and of food, and the "food" they give for this many axes. Each piece is
## worth a little less to them than the one before.
## They have `spare` barrels with them.
func quote(day: int, seeds: int, barrels: int, axes: int, spare: int, asks := 100) -> Dictionary:
	var had := copper_had
	var copper := 0
	for i in seeds + barrels:
		var price := seed_price(day, had, asks) if i < seeds else copper_price(day, had, asks)
		copper += price
		had += price * 100
	var for_axes := 0
	for i in axes:
		for_axes += axe_price(day, axes_had + i * 100)
	return {"copper": copper, "food": clampi(for_axes, 0, maxi(0, spare - barrels))}


## Pieces of copper for a barrel of food, once they have had this much.
func copper_price(day: int, had := copper_had, asks := 100) -> int:
	return _in_copper(barrel_worth(day, asks), had)


## The same for a barrel of seed corn.
func seed_price(day: int, had := copper_had, asks := 100) -> int:
	var in_season := Calendar.is_between(day, B.PLANT_FROM, B.PLANT_BY)
	var percent := B.SEED_IN_SEASON if in_season else B.SEED_OUT_OF_SEASON
	return _in_copper(barrel_worth(day, asks) * percent / 100, had)


func _in_copper(value: int, had: int) -> int:
	var worth := B.COPPER_WORTH * (100 if wants_axes else B.WANTED) * B.COPPER_GLUT / 100 * copper_worth
	worth /= B.COPPER_GLUT + had
	return maxi(1, ceili(value * 100.0 / worth))


## Barrels for an axe, once they have had this many.
func axe_price(day: int, had := axes_had) -> int:
	var worth := B.AXE_WORTH * (B.WANTED if wants_axes else 100) * B.AXE_GLUT
	worth /= B.AXE_GLUT + had
	if bargains_hard:
		worth = worth * B.AXE_WORTH_LESS / 100
	return maxi(1, worth / 100 / barrel_worth(day))


## Sets out with as much as they can spare.
func set_out(day: int, from: Vector2i, rng: RandomNumberGenerator) -> void:
	visit = Visit.COMING
	home = from
	pos = Vector2(from)
	food = 0 if only_looks() else food_to_spare(day, rng)
	seed = 0 if only_looks() else rng.randi_range(B.SEED_TO_SPARE.x, B.SEED_TO_SPARE.y)
	wants_axes = rng.randf() < 0.5
	pleased = false
	gifts.clear()


## Whether it is the time of year when they have next to nothing to sell.
func is_lean(day: int) -> bool:
	var month: int = Calendar.date(day)["month"]
	return bargains_hard and month >= B.LEAN.x and month <= B.LEAN.y


## Barrels they could part with now.
func food_to_spare(day: int, rng: RandomNumberGenerator) -> int:
	var by_month := B.LEAN_TO_SPARE if bargains_hard else B.FOOD_TO_SPARE
	var spare := by_month[int(Calendar.date(day)["month"]) - 1]
	spare = spare * rng.randi_range(75, 125) / 100
	spare = spare * harvest / 100
	spare = spare * B.GAVE_GLUT / (B.GAVE_GLUT + food_gone)
	return maxi(1, spare * (60 + regard * 4 / 5) / 100)


func arrive(day: int) -> void:
	visit = Visit.HERE
	visits += 1
	last_visit = day
	last_seed = seed_price(day)
	last_food = copper_price(day)
	last_axe = axe_price(day)
	ticks_left = B.FIRST_STAYS if only_looks() else B.VISIT_DAYS * B.TICKS_PER_DAY


## Starts for home, and makes up their mind about how it went.
func leave() -> void:
	visit = Visit.GOING
	var snubbed := B.REGARD_NO_TRADE if food >= B.LITTLE_TO_SELL else 0
	food = 0
	seed = 0
	given = 0
	if not gifts.is_empty():  # Nobody chose. They bring them again.
		owes_gift = true
	gifts.clear()
	var change := B.REGARD_TRADED if pleased else snubbed
	regard = clampi(regard + change, 0, 100)


## Decides when to come again. Returns false if they have had enough for now.
func go_home(rng: RandomNumberGenerator) -> bool:
	var is_first := only_looks()
	visit = Visit.AWAY
	if is_first:
		plan_visit(B.COME_TO_TRADE, rng)
		return true
	if regard < B.REGARD_STAYS_AWAY:
		ticks_left = B.STAYS_AWAY_DAYS * B.TICKS_PER_DAY
		regard = B.REGARD_TRIES_AGAIN
		return false
	plan_visit(B.DAYS_BETWEEN_VISITS, rng)
	if regard < 30:
		ticks_left += 15 * B.TICKS_PER_DAY
	elif regard > 70:
		ticks_left -= 8 * B.TICKS_PER_DAY
	return true


func plan_visit(days: Vector2i, rng: RandomNumberGenerator) -> void:
	ticks_left = rng.randi_range(days.x * B.TICKS_PER_DAY, days.y * B.TICKS_PER_DAY)


func to_dict() -> Dictionary:
	var steps := []
	for step in path:
		steps.append([step.x, step.y])
	return {
		"who": who,
		"is_met": is_met,
		"food_gone": food_gone,
		"bargains_hard": bargains_hard,
		"relief_from": relief_from,
		"helped": helped,
		"helped_on": helped_on,
		"given": given,
		"presses": presses,
		"copper_worth": copper_worth,
		"gifts": gifts.duplicate(),
		"gifts_had": gifts_had,
		"gift_days": gift_days.duplicate(),
		"owes_gift": owes_gift,
		"regard": regard,
		"harvest": harvest,
		"wet_days": wet_days,
		"copper_had": copper_had,
		"axes_had": axes_had,
		"visit": visit,
		"ticks_left": ticks_left,
		"home": [home.x, home.y],
		"pos": [pos.x, pos.y],
		"path": steps,
		"last_visit": last_visit,
		"visits": visits,
		"last_seed": last_seed,
		"last_food": last_food,
		"last_axe": last_axe,
		"food": food,
		"seed": seed,
		"wants_axes": wants_axes,
		"pleased": pleased,
		"last_deal": last_deal,
	}


func from_dict(data: Dictionary) -> void:
	who = data["who"]
	is_met = data["is_met"]
	food_gone = int(data["food_gone"])
	bargains_hard = data["bargains_hard"]
	relief_from = int(data["relief_from"])
	helped = int(data["helped"])
	helped_on = int(data["helped_on"])
	given = int(data["given"])
	presses = int(data["presses"])
	copper_worth = int(data["copper_worth"])
	gifts.clear()
	for gift: Variant in data["gifts"]:
		gifts.append(int(gift))
	gifts_had = int(data["gifts_had"])
	gift_days.clear()
	for given_on: Variant in data["gift_days"]:
		gift_days.append(int(given_on))
	owes_gift = data["owes_gift"]
	regard = int(data["regard"])
	harvest = int(data["harvest"])
	wet_days = int(data["wet_days"])
	copper_had = int(data["copper_had"])
	axes_had = int(data["axes_had"])
	visit = int(data["visit"]) as Visit
	ticks_left = int(data["ticks_left"])
	home = Vector2i(int(data["home"][0]), int(data["home"][1]))
	pos = Vector2(data["pos"][0], data["pos"][1])
	path.clear()
	for step: Array in data["path"]:
		path.append(Vector2i(int(step[0]), int(step[1])))
	last_visit = int(data["last_visit"])
	visits = int(data["visits"])
	last_seed = int(data["last_seed"])
	last_food = int(data["last_food"])
	last_axe = int(data["last_axe"])
	food = int(data["food"])
	seed = int(data["seed"])
	wants_axes = data["wants_axes"]
	pleased = data["pleased"]
	last_deal = int(data["last_deal"])
