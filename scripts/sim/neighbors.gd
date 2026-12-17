extends RefCounted
## The people who already live here. One of them leads a party that comes to the
## trading post with corn. They have good years and bad, want some things more than
## others, and remember how they have been treated.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")

## Where the trading party is.
enum Visit { AWAY, COMING, HERE, GOING }

var trader := B.TRADER
var regard := B.REGARD  ## What they think of the colony, from 0 to 100.
var harvest := 100  ## Their last one, as a percentage of a normal year's.
var wet_days := 0  ## This growing season.
var copper_had := 0  ## What they have had lately, in hundredths. It makes them
var axes_had := 0  ## want less of it, and wears off.

var visit := Visit.AWAY
var ticks_left := 0  ## Until they set out, or go home.
var home := Vector2i.ZERO  ## Where they come out of the woods.
var pos := Vector2.ZERO
var path: Array[Vector2i] = []

## This visit: what they have brought, and how it has gone.
var corn := 0
var wants_axes := false  ## More than copper. Otherwise the other way round.
var pleased := false  ## They got something out of coming.


func is_about() -> bool:
	return visit != Visit.AWAY


## Things wear off from day to day, and rain makes their harvest.
func new_day(day: int, raining: bool) -> void:
	copper_had = copper_had * B.GLUT_LASTS / 100
	axes_had = axes_had * B.GLUT_LASTS / 100
	var date := Calendar.date(day)
	if date["month"] >= B.GROWS_FROM and date["month"] <= B.GROWS_TO:
		wet_days += int(raining)
	elif date["month"] == B.GROWS_TO + 1 and date["day"] == 1:
		harvest = clampi(wet_days * 100 / B.WET_SUMMER, B.WORST_HARVEST, B.BEST_HARVEST)
		wet_days = 0


## What a barrel of corn is worth to them. More when they are short of it, and
## less to people they like.
func barrel_worth(day: int) -> int:
	var worth: int = B.CORN_WORTH[int(Calendar.date(day)["month"]) - 1]
	worth = worth * 100 / harvest
	return maxi(1, worth * (120 - regard * 2 / 5) / 100)


## What a bargain comes to: the "copper" they want for this many barrels, and the
## "corn" they give for this many axes. Each piece is worth a little less to them
## than the one before.
func quote(day: int, barrels: int, axes: int) -> Dictionary:
	var had := copper_had
	var copper := 0
	for i in barrels:
		var price := copper_price(day, had)
		copper += price
		had += price * 100
	var for_axes := 0
	for i in axes:
		for_axes += axe_price(day, axes_had + i * 100)
	return {"copper": copper, "corn": clampi(for_axes, 0, maxi(0, corn - barrels))}


## Pieces of copper for a barrel, once they have had this much.
func copper_price(day: int, had := copper_had) -> int:
	var worth := B.COPPER_WORTH * (100 if wants_axes else B.WANTED) * B.COPPER_GLUT
	worth /= B.COPPER_GLUT + had
	return maxi(1, ceili(barrel_worth(day) * 100.0 / worth))


## Barrels for an axe, once they have had this many.
func axe_price(day: int, had := axes_had) -> int:
	var worth := B.AXE_WORTH * (B.WANTED if wants_axes else 100) * B.AXE_GLUT
	worth /= B.AXE_GLUT + had
	return maxi(1, worth / 100 / barrel_worth(day))


## Sets out with as much as they can spare.
func set_out(day: int, from: Vector2i, rng: RandomNumberGenerator) -> void:
	visit = Visit.COMING
	home = from
	pos = Vector2(from)
	var spare: int = B.CORN_TO_SPARE[int(Calendar.date(day)["month"]) - 1]
	spare = spare * rng.randi_range(75, 125) / 100
	spare = spare * harvest / 100
	corn = maxi(1, spare * (60 + regard * 4 / 5) / 100)
	wants_axes = rng.randf() < 0.5
	pleased = false


func arrive() -> void:
	visit = Visit.HERE
	ticks_left = B.VISIT_DAYS * B.TICKS_PER_DAY


## Starts for home, and makes up their mind about how it went.
func leave() -> void:
	visit = Visit.GOING
	corn = 0
	var change := B.REGARD_TRADED if pleased else B.REGARD_NO_TRADE
	regard = clampi(regard + change, 0, 100)


## Decides when to come again. Returns false if they have had enough for now.
func go_home(rng: RandomNumberGenerator) -> bool:
	visit = Visit.AWAY
	if regard < B.REGARD_STAYS_AWAY:
		ticks_left = B.STAYS_AWAY_DAYS * B.TICKS_PER_DAY
		regard = B.REGARD_TRIES_AGAIN
		return false
	plan_visit(B.DAYS_BETWEEN_VISITS, rng)
	if regard < 30:
		ticks_left += 6 * B.TICKS_PER_DAY
	elif regard > 70:
		ticks_left -= 3 * B.TICKS_PER_DAY
	return true


func plan_visit(days: Vector2i, rng: RandomNumberGenerator) -> void:
	ticks_left = rng.randi_range(days.x * B.TICKS_PER_DAY, days.y * B.TICKS_PER_DAY)


func to_dict() -> Dictionary:
	var steps := []
	for step in path:
		steps.append([step.x, step.y])
	return {
		"trader": trader,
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
		"corn": corn,
		"wants_axes": wants_axes,
		"pleased": pleased,
	}


func from_dict(data: Dictionary) -> void:
	trader = data["trader"]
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
	corn = int(data["corn"])
	wants_axes = data["wants_axes"]
	pleased = data["pleased"]
