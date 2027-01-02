extends RefCounted
## One building, or the site where one is going up.

const WorldMap := preload("res://scripts/sim/world_map.gd")
const B := preload("res://scripts/sim/balance.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")

const PLANNED := -1  ## The id of a building that is still only being planned.

## A wall still stands in the way when it has broken down, and people go on living in a home.
const NEVER_SHUT: Array[String] = [Defs.PALISADE, Defs.BUNKHOUSE, Defs.HUT, Defs.HOUSE]

var id := PLANNED
var kind := ""
var cell := Vector2i.ZERO  ## The footprint's lowest x and y.
var number := 1  ## Which one of its kind this is.
var facing := 0  ## Quarters of the way round that it is turned, against the clock.
var done := false
var delivered := 0  ## Timber brought to the site.
var work := 0  ## Person-ticks spent on it.
var stock: Dictionary[int, int] = {}
var wet := 0  ## Percent of the country about a hunter's camp that is marsh or water.
var damp := 0  ## Tiles of marsh nearby, up to Balance.DAMPEST. Food spoils faster.
var rot := 0  ## Spoiling since the last whole barrel went bad.
var turned := 0  ## The same for the fresh catch, which has its own pace.
var ruin := 0  ## The same for bad ones, since the last was lost.
var rats := 0  ## Living on the food here.
var rats_told := -1000  ## The day that the player last heard that it was infested.
var gnawed := 0  ## What they have eaten since the last whole barrel.
var cooked := 0  ## Meals ready at a kitchen, counted in ticks of rest.
var pot: Array[int] = []  ## The last few foods cooked here, and how good that makes the meals: a Meals.Grade.
var grade := 0
var opened := 0  ## Left in a barrel people are eating from, counted the same way.
var rancid := 0  ## How bad the food in either is: up to Balance.BAD_COOKED or BAD_COLD.
var making := 0  ## Work done on the next barrel cooked, or caught.
var burned := 0  ## Barrels cooked over the load of firewood that is burning now.
var spot := Vector2i(-1, -1)  ## Where a fishing stage fishes.
var foul := 0  ## How bad the water at a kitchen is: the Balance.Water of each measure, added up.
var taint := 0  ## The same for the meals that are ready, as a hundred times the average.
var boggy := false  ## Whether any of it stands on marsh.
var fewer := 0  ## How many people the player wants here, if not as many as it takes.
var places := 0  ## How many may work here, where people choose for themselves, or 0 for all it takes. See choosing.gd.
var missed := 0  ## Days running that nobody has come to work here, though they could. See choosing.gd.
var closed := false  ## The player sent its people home, so nobody else goes there unasked.
const FIELD_SIZE := Vector2i(12, 6)  ## Of a farm, as it is before it is turned.

var emptying := false  ## A storehouse that people are to take everything out of.
var dismantling := false  ## Being taken down: not `done`, with `work` running back to nothing. See dismantling.gd.
var sweet := false  ## Whether a well is in a green hollow.
var crop := Crop.new()  ## What is growing here, if this is a field.
## Only for a farm. See farms.gd.
var land: Dictionary[Vector2i, int] = {}  ## Every cell inside its fence that can be farmed, and the work done on it.
var sown: Dictionary[Vector2i, bool] = {}  ## Where this year's crop is.
var alight: Dictionary[Vector2i, Vector2i] = {}  ## What of it burns now: for how many ticks, and how many squares farther it will get.
var burnt: Dictionary[Vector2i, bool] = {}  ## Where it has burned, until something is sown again.
var clearing := 0  ## What to do about trees: a Farms.Trees.
var worth := 0  ## What all of its land gives, where each good cell is 100.
var tended := 0  ## Cells of it that aren't under trees to be left alone.
var graves := 0  ## Dug in a graveyard.
var embers := 0  ## Left of the load that is burning at a home, in hundredths.
var boarding := false  ## Its walls are being covered with clapboard, with `making` for how far.
var boarded := false  ## They have been, and it burns less. See clapboard.gd.
var bricked := false  ## And then built up in brick, with `boarding` for that too while it goes on.
var boarded_with_lumber := false  ## Not with clapboard split at a yard, as in Survival.
var carting := false  ## A lumber camp whose people are building carts, with `making` for how far. See carts.gd.
var woods: Array[Vector2i] = []  ## For a lumber camp: see Woodcutting.woods(). Never saved.
var walks := {}  ## and the walks that went by. Never saved.
var woods_had := -1  ## How many trees there were on the map when that was worked out.
var carted := false  ## They have them.
var staking := false  ## A seine landing whose people are building a weir, with `making` for how far. See weirs.gd.
var has_weir := false
var upgrading := false  ## Being made into something better, with `making` for how far. See upgrades.gd.
var training := false  ## Targets are being put up at a bulwark, with `making` for how far. See training.gd.
var trained := false  ## They have been.
var fit_of := 0  ## Which of the things that can be, as a Fittings.Of.
var fitting := false  ## A storehouse or a well that is having what is in fittings.gd done to it, with `making` for how far.
var out_at := 0  ## The farm that the hogs of this pen are in, or 0 while they are at home.
var soil_found := 0  ## What its soil was as they came to it.
var rooted := 0  ## How far along that is, out of HOGS_ROOT.
var has_keeper := false  ## Only for a hog pen: somebody works there.
var fitted := false  ## It has been.
var dug := 0  ## The day a well was dug, or lined, where they go bad in time.
var next_child := 0  ## The day that one is due at a homestead, or 0,
var children_had := 0  ## and how many its couple have had. See children.gd.
var is_cold := false  ## A home that had no wood to burn today.
var wear := 0  ## How much of its reliability it has lost, up to Repairs.FULL.
var inspected_on := -1000  ## The day carpenters last looked it over, or fixed it,
var inspect_every := 20  ## and how often the player wants that. See Repairs.OFTEN.
var tally: Dictionary[int, Array] = {}  ## What it has made, used and lost. See tally.gd.
var guests: Array[int] = []  ## The ids of the last who ate, drank or prayed there.
var down_days: Array[int] = []  ## The days it stood broken, of the last Repairs.LATELY.
var breakdowns := 0  ## Since it was built,
var used_up := 0  ## and the lumber that went into fixing it, in hundredths of a load.
var by_fire := false  ## Whether the great fire took it. See fire.gd.
var ruined := false  ## Worn right out, so that it is no use until it is built again. It isn't `done` then.
var ale := 0  ## Drinks ready at a public house,
var is_dry := false  ## where the player has said not to brew any more.
var broken := false  ## It has broken down, and is shut until carpenters have fixed it. See repairs.gd.
var broke_on := 0  ## The day that it did.
var built_on := -1000  ## The day it was finished, or built anew.
var patching := 0  ## Work done on the next bit of that.
var to_fix := 0  ## Lumber that carpenters have brought to fix it with, in hundredths of a load. See repairs.gd.
var mend_first := false  ## The player wants it seen to before the rest.
var renewing := false  ## It is being built anew, with `renewed` for how far.
var renewed := 0  ## The same for fixing one that has broken down.
var spent := false  ## A fishing stage or hunter's camp with nothing left to catch, for now.

## Only for a palisade: the corners it is drawn through, and which cells are to be gates, bulwarks and
## posts. `up` is what there is of it so far, by cell: see Palisade.Up. The rest is worked out from
## those: what has to come down, what is still to go up, in order, and what that costs.
var corners: Array[Vector2i] = []
var gates: Array[Vector2i] = []
var bulwarks: Array[Vector2i] = []
var posts: Array[Vector2i] = []
var up: Dictionary[Vector2i, Array] = {}
var halves := 0  ## Half loads of lumber left over, as a post only takes one.
var falling: Array[Vector2i] = []
var rising: Array[Vector2i] = []
var own := {}
var edits := 0  ## The id of the wall that this one, which is only planned, would change.

## The tick that the watch was last here, for any building.
var watched_on := -100000

var manned := 0  ## How many the player sent here. Fewer than that, and some have been lost. See Crews.fill_places().


func def() -> Dictionary:
	return Defs.DEFS[kind] if own.is_empty() else own


## "Bunkhouse", "Bunkhouse 2" and so on.
func title() -> String:
	var called: String = "Field" if kind == Defs.FIELD and not crop.planned and crop.state == Crop.State.NONE else Crops.KINDS[crop.kind]["title"] if kind == Defs.FIELD else def()["name"]
	return called if number == 1 else "%s %d" % [called, number]


## What people do here now that it is built, or NONE before then.
func job() -> Defs.Job:
	if emptying or dismantling or is_ruin() and holds_anything():
		return Defs.Job.MOVE
	if renewing and not ruined:
		return Defs.Job.BOARD
	if broken:
		return Defs.Job.NONE
	if boarding or carting or staking or upgrading or fitting or training:
		return Defs.Job.BOARD
	if has_keeper and done:
		return Defs.Job.HERD
	return def()["job"] if done else Defs.Job.NONE


## Whether this is somewhere that food is kept, not just passing through.
func is_food_store() -> bool:
	if broken and def()["job"] != Defs.Job.NONE:
		return false
	return keeps(B.Good.FOOD) and (upgrading or fitting or renewing or job() in [Defs.Job.NONE, Defs.Job.MOVE])


## How many slots are free. Places without a limit always have some.
func room() -> int:
	if broken:
		return 0
	var most: int = def()["slots"]
	return 1000000 if most < 0 else most - slots_taken()


## Everything inside that takes a slot: barrels of any kind, and tools.
func slots_taken() -> int:
	var total := 0
	for good in B.SLOTTED:
		total += amount(good)
	return total


## Barrels of anything that can be eaten and hasn't gone bad.
func fresh() -> int:
	var total := 0
	for good in B.FRESH:
		total += amount(good)
	return total


## Barrels of what has gone bad, whatever it was.
func bad() -> int:
	return food() - fresh()


## Barrels of anything that can be eaten at all.
func food() -> int:
	var total := 0
	for good in B.FOODS:
		total += amount(good)
	return total


## The kind of work there is here, for those who can't stand one of them.
func work_kind() -> Defs.Work:
	if dismantling:
		return Defs.Work.BUILDING
	if kind == Defs.LUMBER_CAMP:
		return Defs.Work.FELLING
	if is_field() and (done or kind == Defs.FIELD):
		return Defs.Work.FARMING
	if is_ruin():
		return Defs.Work.NONE
	if not done or boarding or upgrading or fitting or training or renewing:
		return Defs.Work.BUILDING
	match job():
		Defs.Job.COOK, Defs.Job.SMOKE, Defs.Job.BREW:
			return Defs.Work.COOKING
		Defs.Job.FISH:
			return Defs.Work.FISHING
		Defs.Job.HUNT:
			return Defs.Work.HUNTING
		Defs.Job.MEND:
			return Defs.Work.BUILDING
	return Defs.Work.NONE


## Whether anything grows here: a field of the older rules, or a farm.
func is_field() -> bool:
	return kind == Defs.FIELD or kind == Defs.FARM


func is_farm() -> bool:
	return kind == Defs.FARM


## Every cell that it stands on, and for a farm all inside its fence.
func ground() -> Array[Vector2i]:
	var cells := WorldMap.cells_in(rect())
	if not land.is_empty():
		for each in WorldMap.cells_in(field()):
			if not rect().has_point(each):
				cells.append(each)
	return cells


## All that the fence of a farm goes round, with its shed in one corner.
func field() -> Rect2i:
	return field_round(rect(), facing)


static func field_round(shed: Rect2i, way: int) -> Rect2i:
	var size := FIELD_SIZE if way % 2 == 0 else Vector2i(FIELD_SIZE.y, FIELD_SIZE.x)
	match posmod(way, 4):  # Its door faces into the field.
		1:
			return Rect2i(Vector2i(shed.position.x, shed.end.y - size.y), size)
		2:
			return Rect2i(shed.end - size, size)
		3:
			return Rect2i(Vector2i(shed.end.x - size.x, shed.position.y), size)
	return Rect2i(shed.position, size)


## Whether it stands on a cell, or has it inside its fence.
func has_ground(at: Vector2i) -> bool:
	return rect().has_point(at) or not land.is_empty() and field().has_point(at)


## Whether people can walk across it even when it is done.
func is_open() -> bool:
	return def().get("open", false)


func rect() -> Rect2i:
	return Rect2i(cell, Defs.size_of(kind, facing))


## The corner of a homestead that its house stands in. Nobody can walk through that.
func house_rect() -> Rect2i:
	return Rect2i(Vector2i((middle() + turned_round(Vector2(-1, -1)) - Vector2(0.5, 0.5)).round()), Vector2i(2, 2))


## Its middle, in cells, which may be on the line between two.
func middle() -> Vector2:
	return Vector2(cell) + Vector2(rect().size - Vector2i.ONE) / 2.0


## What is this far from its middle before it is turned, with its front toward y, is
## this far once it has been.
func turned_round(from_middle: Vector2) -> Vector2:
	match facing:
		1:
			return Vector2(from_middle.y, -from_middle.x)
		2:
			return -from_middle
		3:
			return Vector2(-from_middle.y, from_middle.x)
	return from_middle


## Whether a cell is out beyond the side of it that was toward `side` before it was turned.
func is_beyond(spot: Vector2i, side: Vector2) -> bool:
	var size := Vector2(Defs.size_of(kind))
	return (Vector2(spot) - middle()).dot(turned_round(side)) > absf(size.dot(side)) / 2.0


## Whether there is, or could be, anything here for people to do.
func takes_workers() -> bool:
	if kind == Defs.HOMESTEAD and not dismantling and not ruined:  # Only its couple. See homesteads.gd.
		return false
	return holds_anything() if is_ruin() else not done or job() != Defs.Job.NONE


## Whether it stands there of no use to anyone. See repairs.gd.
func is_ruin() -> bool:
	return ruined and not dismantling


## Whether nobody can use it for now: the player shut it, or it has broken down.
func is_shut() -> bool:
	return closed or broken and kind not in NEVER_SHUT or is_ruin()


## How many people can live here.
func homes() -> int:
	return Defs.CABINS[kind] if has_cabin() else int(def()["homes"]) if done else 0


## Whether whoever works here has a bed here. See fittings.gd.
func has_cabin() -> bool:
	return done and fitted and Defs.CABINS.has(kind)


func holds_anything() -> bool:
	return stock.values().any(func(count: int) -> bool: return count > 0)


## Everyone it takes.
func workers_full() -> int:
	return _crew()["workers"]


## Who is best sent here, as it is now.
func skill() -> B.Skill:
	if dismantling:
		return B.Skill.CARPENTER
	return def()["staff_skill"] if done and def().has("staff_skill") else def()["skill"]


## Whether the player decides how many go, and not only who.
func crew_varies() -> bool:
	return _crew().has("workers_fewest")


## The fewest people it can be started with.
func workers_fewest() -> int:
	return _crew().get("workers_fewest", workers_full())


## Emptying a storehouse takes the same people as emptying the landing place, and so does
## moving what is at an outpost, or taking anything down.
func _crew() -> Dictionary:
	if upgrading:
		return {"workers": Defs.DEFS[Defs.BECOMES[kind]]["workers"], "workers_fewest": 1}
	if boarding or fitting or training or staking or renewing and not ruined:
		return {"workers": B.WALL_HANDS, "workers_fewest": 1}
	if is_farm() and done and not dismantling and not is_ruin():
		var most := maxi(100, int(Crops.KINDS[crop.kind]["hoeing"]) if crop.planned else 0)
		return {"workers": maxi(2, ceili(tended * most / (B.CELLS_EACH * 100.0))), "workers_fewest": 1}
	if done and def().has("staff"):
		return {"workers": def()["staff"], "workers_fewest": 1}
	if has_weir and done and not dismantling and not emptying:
		return {"workers": B.WEIR_HANDS, "workers_fewest": 1}
	if done and has_keeper and not dismantling and not is_ruin():
		return {"workers": 1, "workers_fewest": 1}
	return Defs.DEFS[Defs.LANDING] if emptying or dismantling or is_ruin() or (done and kind == Defs.OUTPOST) else def()


func keeps(good: int) -> bool:
	if dismantling or is_ruin():  # Only what hasn't been carried out yet.
		return amount(good) > 0
	return done and good in def()["keeps"]


func amount(good: int) -> int:
	return stock.get(good, 0)


## Whether this is somewhere unhealthy to live.
func is_boggy_home() -> bool:
	return boggy and int(def()["homes"]) > 0


## Whether marsh does harm here to whoever lives, eats or lies sick in it. The last two only count where people choose their work.
func is_bad_on_marsh(picks_work: bool) -> bool:
	return is_boggy_home() or boggy and picks_work and kind in [Defs.COOK_FIRE, Defs.KITCHEN, Defs.SICK_TENT, Defs.SICK_HOUSE]


## Whether this is a storehouse on ground where food goes off sooner.
func is_damp_store() -> bool:
	return kind == Defs.STOREHOUSE and damp > 0


func add(good: int, count: int) -> void:
	stock[good] = amount(good) + count


func timber_missing() -> int:
	return 0 if dismantling else int(def()["timber"]) - delivered


## How far the timber delivered so far lets the work go. Each load allows its
## share, so building can start with the first one.
func work_allowed() -> int:
	if kind == Defs.PALISADE:  # It goes by the cell.
		return int(def()["work"])
	if timber_missing() <= 0:
		return int(def()["work"])
	return int(def()["work"]) * delivered / int(def()["timber"])


## Loads on the site that haven't been built into it yet.
func timber_unused() -> int:
	if kind == Defs.PALISADE:
		return delivered
	var used := ceili(float(work) * int(def()["timber"]) / maxi(1, int(def()["work"])))
	return 0 if done or dismantling else delivered - used


func progress() -> float:
	if done:
		return 1.0
	if kind == Defs.PALISADE and not dismantling:
		return preload("res://scripts/sim/palisade.gd").progress(self)
	return float(work) / float(maxi(1, int(def()["work"])))


func to_dict() -> Dictionary:
	var goods := []
	var kinds := stock.keys()
	kinds.sort()
	for good: int in kinds:
		goods.append([good, stock[good]])
	var data := {
		"id": id,
		"kind": kind,
		"cell": [cell.x, cell.y],
		"number": number,
		"facing": facing,
		"done": done,
		"delivered": delivered,
		"work": work,
		"stock": goods,
		"wet": wet,
		"damp": damp,
		"rot": rot,
		"turned": turned,
		"cooked": cooked,
		"pot": pot.duplicate(),
		"grade": grade,
		"opened": opened,
		"rancid": rancid,
		"ruin": ruin,
		"rats": rats,
		"gnawed": gnawed,
		"rats_told": rats_told,
		"making": making,
		"burned": burned,
		"spot": [spot.x, spot.y],
		"foul": foul,
		"taint": taint,
		"boggy": boggy,
		"fewer": fewer,
		"places": places,
		"closed": closed,
		"missed": missed,
		"next_child": next_child,
		"children_had": children_had,
		"embers": embers,
		"is_cold": is_cold,
		"boarding": boarding,
		"boarded": boarded,
		"bricked": bricked,
		"boarded_with_lumber": boarded_with_lumber,
		"carting": carting,
		"staking": staking,
		"has_weir": has_weir,
		"upgrading": upgrading,
		"carted": carted,
		"training": training,
		"trained": trained,
		"fitting": fitting, "fit_of": fit_of,
		"fitted": fitted,
		"has_keeper": has_keeper,
		"out_at": out_at, "soil_found": soil_found,
		"rooted": rooted,
		"dug": dug,
		"emptying": emptying,
		"dismantling": dismantling,
		"sweet": sweet,
		"graves": graves,
		"spent": spent,
		"wear": wear,
		"by_fire": by_fire, "ruined": ruined,
		"broken": broken,
		"built_on": built_on,
		"inspected_on": inspected_on,
		"inspect_every": inspect_every,
		"tally": tally.keys().map(func(what: int) -> Array: return [what] + tally[what]),
		"guests": guests.duplicate(),
		"watched_on": watched_on,
		"down_days": down_days.duplicate(),
		"breakdowns": breakdowns,
		"used_up": used_up,
		"ale": ale,
		"is_dry": is_dry,
		"patching": patching,
		"to_fix": to_fix,
		"mend_first": mend_first,
		"broke_on": broke_on,
		"renewing": renewing,
		"renewed": renewed,
		"crop": crop.to_dict(),
		"manned": manned,
	}
	if is_farm():
		data["land"] = land.keys().map(func(each: Vector2i) -> Array: return [each.x, each.y, land[each], int(sown.has(each))])
		data["alight"] = alight.keys().map(func(each: Vector2i) -> Array: return [each.x, each.y, alight[each].x, alight[each].y])
		data["burnt"] = burnt.keys().map(func(each: Vector2i) -> Array: return [each.x, each.y])
		data["clearing"] = clearing
		data["worth"] = worth
		data["tended"] = tended
	if not corners.is_empty():
		for key: String in ["corners", "gates", "bulwarks", "posts"]:
			data[key] = get(key).map(func(each: Vector2i) -> Array: return [each.x, each.y])
		data["up"] = up.keys().map(func(each: Vector2i) -> Array: return [each.x, each.y] + up[each])
		data["halves"] = halves
		data["whole"] = own["work"]
	return data


func from_dict(data: Dictionary) -> void:
	id = int(data["id"])
	kind = data["kind"]
	cell = Vector2i(int(data["cell"][0]), int(data["cell"][1]))
	number = int(data["number"])
	facing = int(data["facing"])
	done = data["done"]
	delivered = int(data["delivered"])
	work = int(data["work"])
	wet = int(data["wet"])
	damp = int(data["damp"])
	rot = int(data["rot"])
	turned = int(data["turned"])
	cooked = int(data["cooked"])
	pot.assign(data["pot"].map(func(each: float) -> int: return int(each)))
	grade = int(data["grade"])
	opened = int(data["opened"])
	rancid = int(data["rancid"])
	ruin = int(data["ruin"])
	rats = int(data["rats"])
	gnawed = int(data["gnawed"])
	rats_told = int(data["rats_told"])
	making = int(data["making"])
	burned = int(data["burned"])
	spot = Vector2i(int(data["spot"][0]), int(data["spot"][1]))
	foul = int(data["foul"])
	taint = int(data["taint"])
	boggy = data["boggy"]
	fewer = int(data["fewer"])
	places = int(data["places"])
	closed = data["closed"]
	missed = int(data["missed"])
	next_child = int(data["next_child"])
	children_had = int(data["children_had"])
	embers = int(data["embers"])
	is_cold = data["is_cold"]
	boarding = data["boarding"]
	boarded = data["boarded"]
	bricked = data["bricked"]
	boarded_with_lumber = data["boarded_with_lumber"]
	carting = data["carting"]
	staking = data["staking"]
	has_weir = data["has_weir"]
	upgrading = data["upgrading"]
	carted = data["carted"]
	training = data["training"]
	trained = data["trained"]
	fitting = data["fitting"]
	fit_of = int(data.get("fit_of", 0))
	fitted = data["fitted"]
	has_keeper = data["has_keeper"]
	out_at = int(data["out_at"])
	soil_found = int(data["soil_found"])
	rooted = int(data["rooted"])
	dug = int(data["dug"])
	emptying = data["emptying"]
	dismantling = data["dismantling"]
	sweet = data["sweet"]
	graves = int(data["graves"])
	spent = data["spent"]
	wear = int(data["wear"])
	by_fire = data["by_fire"]
	ruined = data["ruined"]
	broken = data["broken"]
	built_on = int(data["built_on"])
	inspected_on = int(data["inspected_on"])
	inspect_every = int(data["inspect_every"])
	tally.clear()
	for each: Array in data["tally"]:
		tally[int(each[0])] = [int(each[1]), int(each[2]), int(each[3])] as Array[int]
	guests.assign(Array(data["guests"]).map(func(who: float) -> int: return int(who)))
	watched_on = int(data["watched_on"])
	down_days.assign(Array(data["down_days"]).map(func(day: float) -> int: return int(day)))
	breakdowns = int(data["breakdowns"])
	used_up = int(data["used_up"])
	ale = int(data["ale"])
	is_dry = data["is_dry"]
	patching = int(data["patching"])
	to_fix = int(data["to_fix"])
	mend_first = data["mend_first"]
	broke_on = int(data["broke_on"])
	renewing = data["renewing"]
	renewed = int(data["renewed"])
	crop.from_dict(data["crop"])
	stock.clear()
	for entry: Array in data["stock"]:
		stock[int(entry[0])] = int(entry[1])
	manned = int(data["manned"])
	if data.has("land"):
		for each: Array in data["land"]:
			var at := Vector2i(int(each[0]), int(each[1]))
			land[at] = int(each[2])
			if int(each[3]) > 0:
				sown[at] = true
		for each: Array in data.get("alight", []):
			alight[Vector2i(int(each[0]), int(each[1]))] = Vector2i(int(each[2]), int(each[3]))
		for each: Array in data.get("burnt", []):
			burnt[Vector2i(int(each[0]), int(each[1]))] = true
		clearing = int(data["clearing"])
		worth = int(data["worth"])
		tended = int(data["tended"])
	if data.has("corners"):
		for key: String in ["corners", "gates", "bulwarks", "posts"]:
			for each: Array in data[key]:
				get(key).append(Vector2i(int(each[0]), int(each[1])))
		for each: Array in data["up"]:
			var what: Array[int] = []
			for number in each.slice(2):
				what.append(int(number))
			up[Vector2i(int(each[0]), int(each[1]))] = what
		halves = int(data["halves"])
		preload("res://scripts/sim/palisade.gd").measure(self)
		if dismantling:
			own["work"] = maxi(work, int(data["whole"]))
