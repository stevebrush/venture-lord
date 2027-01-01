extends SceneTree
## Plays many colonies with a sensible governor and says how they did. Needs no window.
##
##   Godot --headless --path . --script res://tools/balance.gd -- --from=0 --to=8 --days=365
##
## It builds a graveyard once someone has died.
## Add --hogs=keep to pen the sows that Newport leaves, or --hogs=eat to eat them. Otherwise they stray.
## Add --sailors=forbid (with --watch=yes) or --sailors=send for what is done about the trade with the second supply.
## Add --save=/tmp/game to keep how each map stood at the end, and --load=/tmp/game to go on from there
## up to --days, so that several ways to play a later year needn't each play the ones before it.
## Add --james=0 to play the Jamestown scenario, or another number for land like it.
## Add --watch=yes to build a watch house after the first well.
## Add --chapel=keep to build a chapel after the first well and keep the Sabbath, or
## --chapel=work to build one and work through it, or --chapel=wise to keep it while
## there is plenty of food.
## Add --outpost=yes to build an outpost after the first cook fire, and a hunter's camp
## near it, or --outpost=well to dig a well there first.
## Add --kitchen=yes to build a kitchen once there is a well, and let the cook fires go.
## Add --smoke=yes to build a smokehouse once there is a hunter's camp, or --smoke=first to begin nothing else
## until there is the lumber for it.
## Add --racks=yes to take the lesson in smoking whenever it is offered.
## Add --well=hollow to dig a well in a green hollow as soon as there is a storehouse and a
## fire, and put the fires by it, as a careful player would.
## Add --shipfood=0 to have the ships from England bring that percentage of their usual food,
## --barrels=130 to begin with that many, or --trade=no to buy nothing. At Jamestown a party goes to buy
## corn by boat every 25 days in the autumn, or not with --boat=no. Add --far=yes to go to
## the Chickahominy too, by turns, once their smoke is seen after the first ship.
## Add --react=yes to build more fishing stages and hunter's camps when food runs short, as a
## player would, while there are idle people for them.
## Add --plans=all to have the engineer know how to build everything from the start, or
## --plans=none to never ask him for anything. Otherwise he is asked for whatever is suggested.
## Add --geese=yes to build a hunter's camp by the water in October, for the geese.
## A hunter's camp goes within reach of a cook fire, as hunters eat there, or farther out
## with a fire of its own with --hunters=fire.
##
## Add --houses=5 to build that many houses, or --houses=all for enough for everyone, by
## where they work, and no bunkhouses after that. With --houses=given they cost nothing and
## stand at once, to see how a town of houses does. They wait for a storehouse.
## Add --start=40 to begin on bunkhouses or houses on day 40, and not once the corn is in.
## Add --without=field,bunkhouse to never build those.
## Add --months=yes to print how things stood at the end of each month, as JSON.
##
## It builds more lumber camps when there is too little wood for the winter, or not with --wood=no.
##
## Add --war=yes for fighting, at Jamestown, or --war=wall for a governor who then builds a
## palisade with two men at each bulwark. When they come, people keep to the houses, or behind it.
## With --burn=yes the governor of a --war=wall also drills men, and burns the neighbors' town when
## there are enough of them, again and again until they leave. Otherwise the neighbors get what they
## ask for: --answer=agree gives them the colony's word and keeps it, --answer=pay gives copper, or
## the word if there is too little, and --answer=refuse sends them away.
## Elsewhere add --temper=friendly or --temper=aggressive for it, and --war=wall as well.
##
## Add --water=10 to look for a spring and build a water house by the fires, with that many people to
## fill it until September, and --towers=2 to put so many watchtowers along their way once there is trouble.
## With --houses-of-water=2 there are two, each by a fire of its own and with that many people.
## With --spring=20 they only look for it on day 20, and otherwise on day 6.
##
## Add --picks=yes to have people choose their own work, as in Survival. The governor then only builds.
##
## Add --regard=60 to hold what the neighbors think of the colony at that or more, as if by a good diplomat.
##
## Add --bad=keep or --bad=throw to always do that with food that has gone bad.
##
## The governor explores, builds a storehouse, camps, fires, a fishing stage, a well and
## bunkhouses, trades for seed, plants, and keeps places staffed. It is no genius, so what
## matters is how one version of the game compares with another. Colonies live or die by
## a hair, so go by the days people lived, on average, over twenty maps or more.

const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Food := preload("res://scripts/sim/food.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Health := preload("res://scripts/sim/health.gd")
const Households := preload("res://scripts/sim/households.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Place := preload("res://scripts/sim/place.gd")
const Research := preload("res://scripts/sim/research.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Town := preload("res://scripts/sim/town.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Story := preload("res://scripts/sim/story.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Rings := preload("res://tools/rings.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Water := preload("res://scripts/sim/water.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## What to have, in the order it is wanted: how many of each by when it comes up. Food
## comes first, then somewhere dry to keep it and to sleep.
const WANTED := [
	[Defs.LUMBER_CAMP, 1], [Defs.STOREHOUSE, 1], [Defs.COOK_FIRE, 1], [Defs.LUMBER_CAMP, 2],
	[Defs.FISHING_STAGE, 2], [Defs.HUNTING_CAMP, 1], [Defs.COOK_FIRE, 2], [Defs.FIELD, 3], [Defs.FISHING_STAGE, 4], [Defs.WELL, 1], [Defs.BUNKHOUSE, 3],
	[Defs.FIELD, 6], [Defs.BUNKHOUSE, 4],
]
## Builders eat twice as much, so houses wait until the corn is nearly in.
const HOUSES_FROM := 102
const MARCH_WITH := 18  ## As many as the shallop holds.
const BURNS_WITH := 12  ## At the bulwarks, before a town is marched on.
const DRILLED := 25  ## Out of 100, on average.
const BURN_FOOD := 12.0  ## Days of it that must be left.
## Cuts the rations when there are fewer days of food than this.
const WORRIED := 25.0
const WELL_STOCKED := 30.0  ## Days of food. With more, what has gone bad is thrown out.
const DESPERATE := 6.0

var _fell: Dictionary[String, int] = {}  ## How many have fallen sick of each cause.
var _was_sick: Dictionary[int, bool] = {}
var _broke := 0  ## Times that a building has broken down.
var _idle := 0  ## People with nothing to do, each day of the month so far.
var _days := 0
var _gone_to := {}  ## The same for each people, by goal, with --far=yes.
var _last_fetched := -1  ## The day that a party last left to buy corn.
var _wall: Building = null  ## Where the palisade is to go, so that nothing is put in its way.
var _looks_again := 0  ## The day to look for somewhere to put a wall, if there was nowhere.
var _waits := {}  ## For --water: how many times they were shot at, and what was lost by it.
var _fight: Battle = null
var _drawn := {}  ## Water that cooks brought to their fires each month, by how good it was.
var _options := {"from": "0", "to": "8", "days": "365"}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2:
			_options[parts[0]] = parts[1]
	for seed_value in range(int(_options["from"]), int(_options["to"])):
		_play(seed_value, int(_options["days"]))
	quit()


func _play(seed_value: int, days: int) -> void:
	_broke = 0
	_looks_again = 0
	_wall = null
	var sim := Colony.new()
	if _options.has("james"):  # The land of the scenario, or another like it.
		var place := Place.jamestown()
		place.map_seed = _options["james"].to_int() if _options["james"] != "0" else place.map_seed
		place.fighting = _options.get("war", "no") != "no"
		place.picks_work = _options.get("picks", "") == "yes"
		sim.setup(seed_value, place)
	else:
		var place: Place = Place.survival(seed_value) if _options.get("picks", "") == "yes" else Place.new()
		if _options.has("temper"):
			place.fighting = true
			place.temper = Place.Temper[_options["temper"].to_upper()]
		place.picks_work = _options.get("picks", "") == "yes"
		sim.setup(seed_value, place)
	if _options.has("load"):
		sim = Colony.new()
		sim.from_dict(JSON.parse_string(FileAccess.get_file_as_string("%s_%d.json" % [_options["load"], seed_value])))
	if _options.has("shipfood"):
		sim.ship.food_sent = int(_options["shipfood"])
	if _options.has("barrels"):
		sim.buildings[0].add(B.Good.FOOD, int(_options["barrels"]) - sim.buildings[0].amount(B.Good.FOOD))
	_last_fetched = -1
	_gone_to.clear()
	_fell.clear()
	_was_sick.clear()
	_waits = {"ambushes": 0, "dead": 0, "hurt": 0, "dry": 0, "wet": 0}
	_fight = null
	_drawn.clear()
	var first_year := -1
	var lived := 0  ## Days, by everyone together.
	for tick in range(sim.tick_count, days * B.TICKS_PER_DAY):
		if tick % (B.TICKS_PER_DAY / 2) == 0:
			_govern(sim)
		if Trading.party_in_town(sim) != null:  # It won't wait long.
			_trade(sim)
		if War.talks(sim) != null:
			for terms: War.Terms in [War.Terms.CORN, War.Terms.COPPER, War.Terms.WORD]:
				if sim.apply_command({"type": "offer_peace", "terms": terms}) == "":
					break
		if _options.get("burn", "") == "yes" and Battle.Order.STORM in Fighting.choices(sim):
			sim.apply_command({"type": "alarm", "order": Battle.Order.STORM})
		var fetching := sim.settlers.filter(func(each: Settler) -> bool: return each.carrying == B.Good.WATER and each.path.is_empty() and each.site > 0 and sim.building_by_id(each.site).job() == Defs.Job.COOK)
		for each: Settler in fetching:
			var month: int = Calendar.date(sim.day())["month"]
			_drawn[month] = _drawn.get(month, [0, 0, 0, 0])
			_drawn[month][each.water] += each.load
		sim.tick()
		if sim.war.battle != _fight:
			if _fight != null and _fight.on_water:
				_waits["ambushes"] += 1
				_waits["dead"] += _fight.dead.size()
				_waits["hurt"] += _fight.hurt
			_fight = sim.war.battle
		if tick % B.TICKS_PER_DAY == 0:
			for each in sim.buildings:
				if WaterHouse.is_one(each) and each.done:
					_waits["dry" if WaterHouse.left(sim, each) == 0 else "wet"] += 1
			lived += sim.settlers.size()
			_note_sick(sim)
			_broke += sim.buildings.filter(func(each: Building) -> bool: return each.broken and each.broke_on == sim.day()).size()
			if _options.get("months", "") == "yes":
				_note_month(sim, seed_value)
		if first_year < 0 and sim.day() == 232:  # New Year.
			first_year = sim.dead.size()
	if _options.has("save"):
		FileAccess.open("%s_%d.json" % [_options["save"], seed_value], FileAccess.WRITE).store_string(sim.to_json())
	_note_wells(sim)
	print("  DRAWN by month, from sweet to unbearable: ", _drawn)
	if _options.has("water"):
		print("  water house ", _waits, " ", sim.buildings.filter(WaterHouse.is_one).map(func(each: Building) -> String:
			var way := WaterHouse.route(sim, each)
			return "at %s, %.1f days a trip, holds %d" % [each.cell, WaterHouse.trip_days(sim, way), each.amount(B.Good.WATER)]
		), "; %d towers" % _count(sim, Defs.WATCHTOWER))
	if sim.war.is_on:
		print("  fights ", sim.war.notices.filter(func(given: Dictionary) -> bool: return given.has("fight")).map(func(given: Dictionary) -> String:
			return "day %d %s of %d: %d dead %d hurt, %d barrels, %d over" % [given["day"], Battle.Kind.keys()[given["fight"]].to_lower(), given["size"], given["dead"].size(), given["hurt"], given["barrels"], given["over"]]
		), "; regard %d, causes %s" % [sim.neighbors.regard, War.causes(sim)])
		print("  asked %d, broke %d, burned %d on day %d, gone %s, %d of %d fighters left, drilled %d" % [
			sim.war.asked, sim.war.broke, sim.war.burnings, sim.war.burned_on, "day %d" % sim.war.gone_on if Town.is_gone(sim) else "no", sim.war.fighters, sim.war.fighters_most, _drilled(sim),
		])
	var causes := {}
	for each in sim.dead:
		causes[each["of"]] = causes.get(each["of"], 0) + 1
	for wall in Palisade.standing(sim):
		print("  a wall of %d cells, %d up, %s, with %s men at its bulwarks" % [
			wall.posts.size(), wall.up.size(), "done" if wall.done else "%d loads short" % wall.timber_missing(),
			Militia.bulwarks(sim).map(func(each: Building) -> int: return sim.workers_at(each.id).size()),
		])
	print("  suggested and worked out ", sim.warnings.filter(func(given: Dictionary) -> bool: return given.has("building")).map(func(given: Dictionary) -> String: return "%s%s %d" % [given["building"], " ready" if given["kind"] == Warnings.Kind.PLANS else "", given["day"]]), "; %d rotted, not counting the catch, and %d staves" % [sim.barrels_gone_bad, sim.staves])
	if sim.picks_work:
		print("  ranked on %s, next %s" % [sim.ranked_on, Ranks.goals(sim).map(func(goal: Ranks.Goal) -> String: return "%s %s" % [Ranks.Goal.find_key(goal), Ranks.progress(sim, goal)])])
	if sim.war.is_on:
		print("  raids ", sim.war.notices.filter(func(given: Dictionary) -> bool: return given.has("size")).map(func(given: Dictionary) -> String: return "day %d: %d, %d killed" % [given["day"], given["size"], given["dead"].size()]))
	for page in sim.journal:
		if int(page["page"]) == Story.Page.FIRE:
			print("  fire %s, %d before the ship, wall %s" % [page, sim.ship.landings[0].get("found", -1), Palisade.standing(sim).map(func(each: Building) -> bool: return each.done)])
	print("  judged %s, ending %d" % [sim.evaluations.map(func(each: Dictionary) -> String: return "day %d %d>%d %s" % [each["day"], each["before"], each["after"], each["matters"].map(func(m: Array) -> int: return m[1])]), sim.ending])
	print("map %2d: %3d alive, lived %3d of %d days, %3d dead (%d by New Year) of %s; %d barrels cooked, %d eaten cold, %d fish, %d corn, %d lost, %d deer, %d fowl, %d stolen, %d caught, %d ran off; %d barrels left; of the catch %d went bad, %d smoked; rats ate %d; %d in lofts, %d houses, %d bunkhouses, %d with a roof" % [
		seed_value, sim.settlers.size(), mini(lived / B.START_SETTLERS, days), days, sim.dead.size(), first_year, causes,
		sim.barrels_cooked, sim.barrels_eaten_cold, sim.barrels_caught, sim.corn_grown, sim.barrels_spoiled, sim.deer_taken, sim.fowl_taken,
		sim.thefts, sim.thieves_caught, sim.deserted.size(), sim.total_food(),
		sim.catch_gone_bad, sim.barrels_smoked, sim.barrels_gnawed, Households.in_lofts(sim),
		_count(sim, Defs.HOUSE), _count(sim, Defs.BUNKHOUSE), Housing.housed(sim),
	])


## Counts are from the start of the game, but for those who are sick, hungry or idle.
func _note_month(sim: Colony, seed_value: int) -> void:
	_idle += sim.idle_count()
	_days += 1
	if Calendar.date(sim.day())["month"] == Calendar.date(sim.day() + 1)["month"]:
		return
	var causes := {}
	for each in sim.dead:
		causes[each["of"]] = causes.get(each["of"], 0) + 1
	print("month ", JSON.stringify({
		"map": seed_value, "day": sim.day(), "month": Calendar.date(sim.day())["month"], "alive": sim.settlers.size(), "dead": causes,
		"sick": Health.count_sick(sim), "hungry": Food.count_hungry(sim), "idle": _idle / _days,
		"morale": Morale.average_morale(sim), "ration": sim.ration, "food": sim.total_food(), "days_of_food": snappedf(Food.days_of_food(sim), 0.1),
		"fish": sim.barrels_caught, "corn": sim.corn_grown, "deer": sim.deer_taken, "fowl": sim.fowl_taken,
		"cooked": sim.barrels_cooked, "cold": sim.barrels_eaten_cold, "lost": sim.barrels_spoiled, "smoked": sim.barrels_smoked, "gnawed": sim.barrels_gnawed,
		"ship": sim.ship.landings.reduce(func(total: int, each: Dictionary) -> int: return total + int(each["food"]), 0), "bought": sim.food_bought, "stolen": sim.thefts, "fell": _fell,
		"boards": sim.clapboard, "lumber": Construction.lumber_to_spare(sim), "roof": Housing.housed(sim),
		"cold_homes": sim.buildings.filter(func(each: Building) -> bool: return each.is_cold).size(), "to_burn": Winter.until_spring(sim), "hogs": sim.hogs, "new": Health.count_new(sim),
		"broke": _broke, "ruins": sim.buildings.filter(func(each: Building) -> bool: return each.is_ruin()).size(), "buildings": sim.buildings.size(),
		"anger": War.anger(sim), "regard": sim.neighbors.regard, "raids": sim.war.attacks,
		"tools": Sailors.WANTED.map(func(tool: B.Good) -> int: return Tools.total(sim, tool)),
	}))
	_idle = 0
	_days = 0


## Counts everyone who has fallen sick since yesterday, by what of.
func _note_sick(sim: Colony) -> void:
	for settler in sim.settlers:
		if settler.sick > 0 and not _was_sick.get(settler.id, false):
			var cause: String = Settler.Cause.keys()[settler.sick_of].to_lower()
			_fell[cause] = _fell.get(cause, 0) + 1
		_was_sick[settler.id] = settler.sick > 0


## Where the wells are, for finding out why they help or don't.
func _note_wells(sim: Colony) -> void:
	for well in Water.wells(sim):
		var fires := sim.buildings.filter(func(each: Building) -> bool: return each.done and each.job() == Defs.Job.COOK)
		print("  well %d, %s, %d cells from the landing place; from the fires: %s" % [
			well.id, "sweet" if well.sweet else "ordinary", WorldMap.distance(well.cell, sim.map.landing),
			fires.map(func(each: Building) -> String: return "%d%s" % [WorldMap.distance(each.cell, well.cell), "" if Water.water_for(sim, each).get("well") == well else " (uses another)"]),
		])


func _count(sim: Colony, kind: String) -> int:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind and each.done).size()


## Whether it was told to do without a kind of building.
func _does_without(kind: String) -> bool:
	return kind in _options.get("without", "").split(",")


func _govern(sim: Colony) -> void:
	for field in Crops.undecided(sim):
		sim.apply_command({"type": "choose_crop", "id": field.id, "crop": Crops.suggest(sim, field)})
	_choose_card(sim)
	if sim.picks_work:
		for kind: String in [Defs.WORKSHOP, Defs.PUBLIC_HOUSE, Defs.CHAPEL]:
			if _count(sim, kind) == 0:
				_build(sim, kind)
		for place in sim.buildings:  # Two are enough for the towns that this governor builds.
			if Staff.is_place(sim, place) and sim.workers_at(place.id).size() < 2:
				sim.apply_command({"type": "hire", "id": place.id})
	if sim.hogs > 0 and _options.get("hogs", "") == "eat":
		sim.apply_command({"type": "slaughter", "count": sim.hogs})
	elif sim.hogs > 0 and _options.get("hogs", "") == "keep" and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.HOG_PEN):
		_build(sim, Defs.HOG_PEN)
	if Sailors.keep_her(sim) and sim.ship.tools_had >= B.WARN_TOOLS:
		if _options.get("sailors", "") == "forbid" and not sim.ship.forbids_trade:
			sim.apply_command({"type": "forbid_sailors", "on": true})
		elif _options.get("sailors", "") == "send":
			sim.apply_command({"type": "send_ship_home"})
	if _options.has("regard") and sim.neighbors.regard < int(_options["regard"]):
		sim.apply_command({"type": "dev_regard", "regard": int(_options["regard"])})
	_put_to_study(sim)
	_answer(sim)
	if _options.get("burn", "") == "yes":
		_burn(sim)
	elif sim.war.snipes == 0 and War.is_at_war(sim):
		sim.apply_command({"type": "send_envoys"})
	if _options.get("war", "") == "wall":
		if _wall == null and sim.day() >= _looks_again and Palisade.standing(sim).is_empty():
			_looks_again = sim.day() + 3
			_wall = Rings.round_the_town(sim)
		_defend(sim)
	var left := Food.days_of_food(sim)
	var cuts := left < WORRIED and Food.can_cut_rations(sim)
	if cuts != (sim.ration == B.Ration.SHORT):
		sim.apply_command({"type": "cut_rations", "on": cuts})
	var keeps := left < WELL_STOCKED
	if _options.get("bad", "") != "":
		keeps = _options["bad"] == "keep"
	if not keeps:
		for store in sim.buildings:
			if store.bad() > 0:
				sim.apply_command({"type": "clear_bad", "id": store.id})
	# The dead are buried, by two people, once anyone has died.
	if not sim.dead.is_empty() and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.GRAVEYARD and each.graves < B.GRAVES_IN_YARD - 4):
		_free_some(sim)
		_build(sim, Defs.GRAVEYARD)
	if sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.STORE):  # Unless told, the governor shares it.
		sim.apply_command({"type": "answer_store", "answer": {"share": 1, "keep": 2, "look": 3}[_options.get("store", "share")]})
	if _options.get("sail", "") == "yes" and sim.dead.size() >= 5 and not sim.buildings.any(func(each: Building) -> bool: return each.kind in Defs.CHURCHES):
		_build(sim, Defs.MEETING_HOUSE if sim.picks_work else Defs.SAIL_CHURCH)
	if _options.has("sail"):
		sim.apply_command({"type": "keep_sabbath", "on": _options["sail"] == "yes" and _options.get("sabbath", "") == "yes"})
	if _options.get("watch", "") == "early" and Construction.waits_for(sim, Defs.WATCH_HOUSE) == Defs.Unlock.NONE and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WATCH_HOUSE):
		_build(sim, Defs.WATCH_HOUSE)
	if _options.get("watch", "") == "yes" and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WATCH_HOUSE):
		if sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WELL):
			_build(sim, Defs.WATCH_HOUSE)
	if _options.has("chapel"):  # Builds one after the well, and keeps the Sabbath or not.
		if sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WELL) and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.CHAPEL):
			_build(sim, Defs.CHAPEL)
		var keep: bool = _options["chapel"] == "keep" or (_options["chapel"] == "wise" and left > WORRIED)
		if keep != sim.keeps_sabbath:
			sim.apply_command({"type": "keep_sabbath", "on": keep})
	if _options.has("outpost") and _options["outpost"] != "no":
		_send_out(sim)
	if _options.has("water"):
		_see_to_water(sim)
	_explore(sim)
	_trade(sim)
	if sim.bodies.size() >= 3:  # The dead can't wait.
		for yard in sim.buildings:
			if yard.kind == Defs.GRAVEYARD and yard.done and yard.graves < B.GRAVES_IN_YARD and sim.workers_at(yard.id).filter(func(id: int) -> bool: return sim.settler_by_id(id).sick == 0).size() < 2:
				_free_some(sim)
				sim.apply_command({"type": "send_workers", "id": yard.id, "workers": Crews.candidates(sim, yard).filter(func(id: int) -> bool: return sim.settler_by_id(id).sick == 0 and Crews.is_free_for(sim.settler_by_id(id), yard)).slice(0, 4)})
	for building in sim.buildings:
		if Woodcutting.needs_trees(sim, building):
			_mark_trees(sim, building)
	if _options.get("kitchen", "") == "yes" and Construction.waits_for(sim, Defs.KITCHEN) == Defs.Unlock.NONE:
		var kitchens := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.KITCHEN)
		if kitchens.is_empty():
			_build(sim, Defs.KITCHEN)
		elif kitchens[0].done:
			for fire in sim.buildings:
				if fire.kind == Defs.COOK_FIRE and fire.done and Kitchens.is_nearly_full(kitchens[0]):
					sim.apply_command({"type": "dismantle", "id": fire.id})
					break
	if _options.get("smoke", "") == "first" and Construction.waits_for(sim, Defs.SMOKEHOUSE) == Defs.Unlock.NONE and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.SMOKEHOUSE):
		if not _build(sim, Defs.SMOKEHOUSE):  # Nothing else is begun until there is the lumber for it.
			_staff_everything(sim)
			return
	if _options.get("smoke", "") == "yes" and Construction.waits_for(sim, Defs.SMOKEHOUSE) == Defs.Unlock.NONE:
		if not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.SMOKEHOUSE):
			_build(sim, Defs.SMOKEHOUSE)
	if _options.has("clapboard"):  # From that day on, by whoever is idle, for as long as London would have it.
		var yards := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.CLAPBOARD_YARD)
		if yards.is_empty() and sim.day() >= int(_options["clapboard"]) and sim.idle_count() >= 6:
			_build(sim, Defs.CLAPBOARD_YARD)
		elif not yards.is_empty() and _has_boards(sim) and not sim.workers_at(yards[0].id).is_empty():
			sim.apply_command({"type": "free_people", "people": sim.workers_at(yards[0].id)})
	if _options.get("cooper", "") == "yes" and Construction.waits_for(sim, Defs.COOPERAGE) == Defs.Unlock.NONE:
		if not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.COOPERAGE):
			_build(sim, Defs.COOPERAGE)
	if _options.get("geese", "") == "yes" and Calendar.is_in_season(sim.day(), GEESE_FROM, B.FOWL_LEAVE):
		if not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.HUNTING_CAMP and each.wet >= B.WETTEST * 7 / 10):
			_build(sim, Defs.HUNTING_CAMP)
	var is_time: bool = sim.day() >= int(_options.get("start", str(HOUSES_FROM)))
	var can_house := is_time and _count(sim, Defs.STOREHOUSE) > 0
	var only_houses: bool = _options.get("houses", "") in ["all", "given"] and can_house
	if only_houses:
		for i in 30 if _options["houses"] == "given" else 1:
			_house_everyone(sim)
	elif _options.has("houses") and can_house:
		if sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.HOUSE).size() < int(_options["houses"]):
			_build(sim, Defs.HOUSE)
	if _options.get("react", "") == "yes" and left < REACTS_AT and sim.idle_count() >= 12 and (_count(sim, Defs.WELL) > 0 or _count(sim, Defs.WATER_HOUSE) > 0):
		if _add_food(sim):
			_staff_everything(sim)
			return
	if Winter.is_short(sim) and _options.get("wood", "yes") == "yes":  # Firewood before any more building.
		if sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.LUMBER_CAMP).size() < MOST_CAMPS:
			_build(sim, Defs.LUMBER_CAMP)
		_staff_everything(sim)
		return
	if _options.get("well", "") == "hollow" and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WELL):
		if _count(sim, Defs.STOREHOUSE) > 0 and _build(sim, Defs.WELL):
			_staff_everything(sim)
			return
	if sim.picks_work and not _rebuild(sim):
		_staff_everything(sim)
		return
	for wanted: Array in WANTED:
		if _does_without(wanted[0]):
			continue
		if wanted[0] == Defs.BUNKHOUSE and (not is_time or only_houses):
			continue
		if wanted[0] == Defs.COOK_FIRE and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.KITCHEN and each.done):
			continue
		var have := sim.buildings.filter(func(each: Building) -> bool: return each.kind == wanted[0]).size()
		if have < wanted[1]:
			if Construction.waits_for(sim, wanted[0]) == Defs.Unlock.NONE and _build(sim, wanted[0]):
				break
			if Construction.lumber_problem(sim, wanted[0]) != "" and Construction.waits_for(sim, wanted[0]) == Defs.Unlock.NONE:
				break  # Save up for it.
	_staff_everything(sim)


## Puts up again what has fallen in or burned, one at a time. Returns false while it has to wait for the lumber.
func _rebuild(sim: Colony) -> bool:
	for building in sim.buildings:
		if building.broken and not building.renewing and not Repairs.breaks_down(sim):  # Raiders burned it.
			sim.apply_command({"type": "renew", "id": building.id, "on": true})
		if building.is_ruin() and not building.renewing:
			if building.kind != Defs.PALISADE and Construction.lumber_problem(sim, building.kind) != "":
				return false
			sim.apply_command({"type": "renew", "id": building.id, "on": true})
	return true


## In Survival, whoever offers first stays, and what they know is put to use. `--card=2` takes the third instead.
func _choose_card(sim: Colony) -> void:
	if not sim.hand.is_empty():
		print("  day %d, choosing from %s" % [sim.day(), sim.hand.map(func(each: Dictionary) -> String: return Cards.Card.find_key(int(each["card"])))])
		var brewer := sim.hand.find_custom(func(each: Dictionary) -> bool: return int(each["card"]) == Cards.Card.BREWER)
		sim.apply_command({"type": "choose_card", "place": brewer if brewer >= 0 else mini(int(_options.get("card", "0")), sim.hand.size() - 1)})
	if not sim.picks_work:
		return
	for building in sim.buildings.duplicate():
		if Fittings.may_fit(sim, building) and Fittings.problem(sim, building) == "":
			sim.apply_command({"type": "fit", "id": building.id, "on": true})
	for card in sim.cards:
		if Cards.CARDS.has(card):
			var kind: String = Cards.CARDS[card].get("opens", "")
			if kind != "" and Construction.waits_for(sim, kind) == Defs.Unlock.NONE and not sim.buildings.any(func(each: Building) -> bool: return each.kind == kind):
				_build(sim, kind)
	if Construction.waits_for(sim, Defs.SICK_TENT) == Defs.Unlock.NONE and not sim.buildings.any(func(each: Building) -> bool: return each.kind in Defs.WARDS):
		_build(sim, Defs.SICK_TENT)
	for tent: Building in sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.SICK_TENT):
		sim.apply_command({"type": "upgrade", "id": tent.id, "on": true})  # Refused until there is a surgeon, and the lumber.
	for well in Water.wells(sim):  # One that has gone bad makes way for another.
		if Fittings.has_gone_bad(sim, well):
			sim.apply_command({"type": "dismantle", "id": well.id})


## Takes people off their work until so many who are well are idle, for something that can't wait.
func _free_some(sim: Colony, wanted := 4) -> void:
	for kind: String in [Defs.LUMBER_CAMP, Defs.FISHING_STAGE, Defs.BUNKHOUSE]:
		for place in sim.buildings:
			var short := wanted - sim.settlers.filter(func(each: Settler) -> bool: return each.is_idle() and each.sick == 0).size()
			if short <= 0:
				return
			if place.kind == kind:
				var well := sim.workers_at(place.id).filter(func(id: int) -> bool: return sim.settler_by_id(id).sick == 0)
				if not well.is_empty():
					sim.apply_command({"type": "free_people", "people": well.slice(0, short)})


func _has_boards(sim: Colony) -> bool:
	return sim.clapboard >= (B.BONUS_CLAPBOARD if sim.ship.landings.is_empty() else B.ORDER_CLAPBOARD)


func _staff_everything(sim: Colony) -> void:
	# The graveyard first: the dead do harm.
	var order := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.GRAVEYARD)
	order.append_array(sim.buildings.filter(func(each: Building) -> bool: return each.kind != Defs.GRAVEYARD))
	for building: Building in order:
		if building.kind == Defs.CLAPBOARD_YARD and building.done and _has_boards(sim):
			continue
		if building.done and building.kind in [Defs.WATER_HOUSE, Defs.WATCHTOWER]:
			continue  # See _see_to_water().
		if Crews.needs_people(sim, building):
			var crew := Crews.suggest_workers(sim, building)
			if building.done and building.crew_varies():
				crew = crew.slice(0, 10)
			if not crew.is_empty():
				sim.apply_command({"type": "send_workers", "id": building.id, "workers": crew})


const REACTS_AT := 60.0  ## Days of food.
const MOST_STAGES := 8


## Another fishing stage, or else a hunter's camp, if one isn't being built already.
func _add_food(sim: Colony) -> bool:
	var fishes := not Calendar.is_in_season(sim.day(), Vector2i(10, 1), Vector2i(2, 1))
	for kind: String in [Defs.FISHING_STAGE, Defs.HUNTING_CAMP] if fishes else [Defs.HUNTING_CAMP]:
		var have := sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind)
		if have.any(func(each: Building) -> bool: return not each.done):
			return false
		if have.size() < (MOST_STAGES if kind == Defs.FISHING_STAGE else 4) and Construction.waits_for(sim, kind) == Defs.Unlock.NONE and _build(sim, kind):
			return true
	return false


const MOST_CAMPS := 4  ## Of lumber camps, when there is too little wood for the winter.
const GEESE_FROM := Vector2i(10, 1)
const OUTPOST_FROM_HOME := 18.0  ## Any closer, and it would show nothing new.


func _send_out(sim: Colony) -> void:
	var kind := Defs.HUNTING_CAMP
	var near := sim.map.landing
	var posts := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.OUTPOST)
	if posts.is_empty():
		if not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE):
			return
		kind = Defs.OUTPOST
	else:
		near = posts[0].cell
		if _options["outpost"] == "well" and Water.wells(sim).all(func(each: Building) -> bool: return Outposts.near(sim, each) == null):
			kind = Defs.WELL
		if not posts[0].done or sim.buildings.any(func(each: Building) -> bool: return each.kind == kind and Outposts.near(sim, each) != null):
			return
	if Construction.lumber_problem(sim, kind) != "":
		return
	var cells := WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(30))
	cells = cells.filter(func(cell: Vector2i) -> bool: return sim.map.in_bounds(cell) and sim.map.is_explored(cell))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - near).length_squared() < (b - near).length_squared())
	for cell in cells:
		if Construction.placement_problem(sim, kind, cell) == "":
			var plan := Construction.plan_building(sim, kind, cell)
			if not plan.boggy and (kind != Defs.OUTPOST or (cell - near).length() >= OUTPOST_FROM_HOME):
				sim.apply_command({"type": "place_building", "kind": kind, "cell": cell, "workers": Crews.suggest_workers(sim, plan), "trees": Array([], TYPE_VECTOR2I, "", null)})
				return


func _explore(sim: Colony) -> void:
	for goal: Expedition.Goal in [Expedition.Goal.LEFT, Expedition.Goal.TOWN, Expedition.Goal.RIGHT]:
		if sim.idle_count() < B.MANY_GO or sim.day() > 187 or Exploring.trips_done(sim, goal) > 0 or Exploring.party_to(sim, goal) != null:
			continue
		if goal == Expedition.Goal.TOWN and sim.neighbors.bargains_hard:
			continue
		sim.apply_command({"type": "explore", "goal": goal})
	_fetch_corn(sim)


## Where they have corn to sell only from their harvest on, a party goes for it then.
func _fetch_corn(sim: Colony) -> void:
	if not sim.neighbors.bargains_hard or _options.get("boat", "") == "no" or not Calendar.is_in_season(sim.day(), Vector2i(9, 20), Vector2i(12, 1)):
		return
	if sim.copper < 10:
		return
	if _options.get("far", "") == "yes":
		_go_round(sim)
		return
	if _last_fetched >= 0 and sim.day() - _last_fetched < 25:
		return
	_free_some(sim, B.TRADERS_GO)
	if sim.apply_command({"type": "explore", "goal": Expedition.Goal.TOWN}) == "":
		_last_fetched = sim.day()


## To whichever people have been left alone the longest.
func _go_round(sim: Colony) -> void:
	if Boats.problem(sim) != "":
		return
	var best := -1
	for goal: int in [Expedition.Goal.TOWN] + sim.others.keys():
		if sim.day() - _gone_to.get(goal, -100) >= 25 and not Exploring.offer(sim, goal as Expedition.Goal).is_empty():
			if best < 0 or _gone_to.get(goal, -100) < _gone_to.get(best, -100):
				best = goal
	if best < 0:
		return
	_free_some(sim, Exploring.offer(sim, best as Expedition.Goal)["people"])
	if sim.apply_command({"type": "explore", "goal": best}) == "":
		_gone_to[best] = sim.day()


func _trade_in_town(sim: Colony, party: Expedition) -> void:
	for barrels in range(30, 0, -1):
		for axes: int in [2, 0]:
			if Trading.trade_problem(sim, party, 0, barrels, axes, false) == "":
				sim.apply_command({"type": "trade", "seeds": 0, "barrels": barrels, "axes": axes, "gift": false})
				return
	sim.apply_command({"type": "end_visit"})


func _trade(sim: Colony) -> void:
	var party := Trading.party_in_town(sim)
	if party != null:
		_trade_in_town(sim, party)
		return
	if sim.neighbors.visit != 2:
		return
	if _options.get("trade", "") == "no":
		sim.apply_command({"type": "end_visit"})
		return
	var first: Array = [Gifts.Gift.SMOKING] if _options.get("racks", "") == "yes" else []
	for gift: int in first + [Gifts.Gift.SEED, Gifts.Gift.BEANS, Gifts.Gift.CORN, Gifts.Gift.WEIRS, Gifts.Gift.DEER, Gifts.Gift.GIRDLING, Gifts.Gift.GUIDE, Gifts.Gift.SMOKING]:
		if sim.neighbors.gifts.has(gift):
			sim.apply_command({"type": "choose_gift", "gift": gift})
			break
	var wants_seed := Trading.sells_seed(sim) and (sim.day() < 42 or sim.day() > 287)
	if sim.neighbors.bargains_hard and _options.get("boat", "") != "no" and Calendar.is_in_season(sim.day(), Vector2i(9, 1), Vector2i(11, 1)):
		sim.apply_command({"type": "end_visit"})  # It costs less in their town.
		return
	if not Trading.sells_seed(sim) and sim.neighbors.is_lean(sim.day()):  # The copper buys food in the autumn, when there is some.
		if sim.neighbors.gifts_had > 0 or sim.apply_command({"type": "trade", "seeds": 0, "barrels": 0, "axes": 0, "gift": true}) != "":
			sim.apply_command({"type": "end_visit"})
		return
	for deal: Array in [[3, 0, 1], [3, 0, 0], [2, 0, 1], [2, 0, 0], [1, 0, 1], [1, 0, 0]] if wants_seed else [[0, 4, 3], [0, 0, 3], [0, 4, 2], [0, 0, 2], [0, 4, 1], [0, 0, 1], [0, 16, 0], [0, 12, 0], [0, 9, 0], [0, 6, 0], [0, 3, 0], [0, 1, 0]]:
		for gift: bool in [true, false]:  # They bring one back.
			if Trading.trade_problem(sim, null, deal[0], deal[1], deal[2], gift) == "":
				sim.apply_command({"type": "trade", "seeds": deal[0], "barrels": deal[1], "axes": deal[2], "gift": gift})
				return
	sim.apply_command({"type": "end_visit"})


func _mark_trees(sim: Colony, camp: Building) -> void:
	for reach: int in [5, 9, 14, 20]:
		if sim.apply_command({"type": "mark_trees", "camp": camp.id, "rect": Rect2i(camp.cell, Vector2i.ONE).grow(reach), "marked": true}) == "":
			return


func _put_to_study(sim: Colony) -> void:
	for kind in Research.KINDS:
		if _options.get("plans", "") == "all":
			sim.studied[kind] = int(Defs.DEFS[kind]["study"])
		elif _options.get("plans", "") != "none" and sim.studying == "" and Research.can_study(sim, kind):
			sim.apply_command({"type": "study", "kind": kind})


## Finds a spring, and has water carried from it, with watchtowers along the way.
func _see_to_water(sim: Colony) -> void:
	if not Exploring.offer(sim, Expedition.Goal.SPRING).is_empty() and sim.day() >= int(_options.get("spring", "6")) and Exploring.party_to(sim, Expedition.Goal.SPRING) == null:
		_free_some(sim, B.FEW_GO)
		sim.apply_command({"type": "explore", "goal": Expedition.Goal.SPRING})
	var fires := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE)
	if fires.is_empty():
		return
	var houses := sim.buildings.filter(WaterHouse.is_one)
	if houses.size() < int(_options.get("houses-of-water", "1")) and houses.all(func(each: Building) -> bool: return each.done):
		_free_some(sim, 4)
		_place_near(sim, Defs.WATER_HOUSE, fires[-1 - houses.size() % fires.size()].cell, 12)
	if houses.is_empty():
		return
	var house: Building = houses[0]
	if not house.done:
		return
	var is_wanted := not Calendar.is_in_season(sim.day(), Vector2i(9, 1), Vector2i(4, 1))
	for each: Building in houses:
		if each.done:
			_keep_at(sim, each, int(_options["water"]) if is_wanted else 0)
	var towers := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.WATCHTOWER)
	for tower: Building in towers:
		if tower.done:
			_keep_at(sim, tower, mini(2, Militia.arms_free(sim, tower)) if is_wanted else 0)
	if not War.has_begun(sim) or towers.size() >= int(_options.get("towers", "0")) or towers.any(func(each: Building) -> bool: return not each.done) or not is_wanted:
		return
	var open := Ambush.open_part(sim, WaterHouse.route(sim, house))
	if open.size() >= 4:  # In the middle of what one can cover.
		_place_near(sim, Defs.WATCHTOWER, open[mini(open.size() - 1, 10)], 5)


## Sets how many are at a place, out of those who are well and idle.
func _keep_at(sim: Colony, place: Building, wanted: int) -> void:
	var there := sim.workers_at(place.id)
	if there.size() == wanted:
		return
	if there.size() > wanted:
		sim.apply_command({"type": "free_people", "people": there.slice(wanted)})
		return
	_free_some(sim, wanted - there.size())
	for id in Crews.suggest_workers(sim, place):
		if there.size() < wanted and not there.has(id) and sim.settler_by_id(id).sick == 0:
			there.append(id)
	if not there.is_empty():
		sim.apply_command({"type": "send_workers", "id": place.id, "workers": there})


func _place_near(sim: Colony, kind: String, near: Vector2i, within: int) -> bool:
	if Construction.waits_for(sim, kind) != Defs.Unlock.NONE or Construction.lumber_problem(sim, kind) != "":
		return false
	var cells := WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(within)).filter(sim.map.in_bounds)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - near).length_squared() < (b - near).length_squared())
	for cell: Vector2i in cells:
		if Construction.placement_problem(sim, kind, cell) == "" and not (_wall != null and _wall.posts.any(Rect2i(cell, Defs.size_of(kind, 0)).grow(1).has_point)):
			var crew := Crews.suggest_workers(sim, Construction.plan_building(sim, kind, cell)).slice(0, 4)
			return sim.apply_command({"type": "place_building", "kind": kind, "cell": cell, "workers": crew, "trees": Array([], TYPE_VECTOR2I, "", null)}) == ""
	return false


## What to tell the neighbors, when they come with a demand.
func _answer(sim: Colony) -> void:
	if sim.war.demand.is_empty():
		return
	var said: Patience.Answer = {"pay": Patience.Answer.PAY, "refuse": Patience.Answer.REFUSE}.get(_options.get("answer", "agree"), Patience.Answer.AGREE)
	if _options.get("burn", "") == "yes":
		said = Patience.Answer.REFUSE
	if Patience.answer_problem(sim, said) != "":
		said = Patience.Answer.AGREE
	if said == Patience.Answer.AGREE and sim.war.demand["asks"] == Patience.Asks.LEAVE:
		sim.apply_command({"type": "dismantle", "id": sim.war.demand["id"]})
	sim.apply_command({"type": "answer", "answer": said})


func _drilled(sim: Colony) -> int:
	var guards := Militia.guards(sim)
	var skill := 0
	for guard in guards:
		skill += sim.war.skill.get(guard.id, 0)
	return skill / maxi(1, guards.size())


## Marches on their town, as soon as there are enough men for it who have drilled.
func _burn(sim: Colony) -> void:
	if not sim.war.drills and Militia.guards(sim).size() >= W.MARCHERS[0]:
		sim.apply_command({"type": "drill", "on": true})
	if War.has_begun(sim) and _drilled(sim) >= DRILLED and Food.days_of_food(sim) > BURN_FOOD:
		sim.apply_command({"type": "march", "aim": Expedition.Aim.BURN, "count": MARCH_WITH})


## Once there has been trouble, a palisade round the camp, and two men at each bulwark.
func _defend(sim: Colony) -> void:
	if not War.has_begun(sim):
		return
	var bulwarks := Militia.bulwarks(sim)
	var wanted := W.MEN_TO_COVER
	if _options.get("burn", "") == "yes" and Town.stands(sim) and not bulwarks.is_empty():
		wanted = maxi(wanted, ceili(float(BURNS_WITH) / bulwarks.size()))
	if Town.is_gone(sim) and sim.war.friends_on < 0:  # Nobody is left to come, so they go back to other work.
		for bulwark in bulwarks:
			if not sim.workers_at(bulwark.id).is_empty():
				sim.apply_command({"type": "free_people", "people": sim.workers_at(bulwark.id)})
		return
	for bulwark in bulwarks:
		var there := sim.workers_at(bulwark.id)
		if there.size() >= wanted or Militia.arms_free(sim, bulwark) <= there.size():
			continue
		for settler in sim.settlers:
			if there.size() < wanted and settler.site == 0 and Militia.can_fight(settler):
				there.append(settler.id)
		if not there.is_empty():
			sim.apply_command({"type": "send_workers", "id": bulwark.id, "workers": there})
	if _wall != null and Palisade.standing(sim).is_empty() and sim.idle_count() >= 6:
		var why := sim.apply_command({
			"type": "raise_palisade", "corners": _wall.corners, "gates": _wall.gates, "bulwarks": _wall.bulwarks, "workers": Crews.suggest_workers(sim, _wall),
		})
		if why != "":
			print("  no wall on day %d: %s" % [sim.day(), why])
			_wall = null


func _build(sim: Colony, kind: String) -> bool:
	if _options.get("war", "") == "wall" and War.has_begun(sim) and kind not in [Defs.LUMBER_CAMP, Defs.GRAVEYARD] and Palisade.standing(sim).is_empty():
		return false  # The wall comes first, as it did.
	if sim.picks_work and sim.day() >= 60 and kind not in [Defs.BUNKHOUSE, Defs.WELL, Defs.GRAVEYARD, Defs.WORKSHOP, Defs.PUBLIC_HOUSE] and Housing.homes(sim) < sim.settlers.size() and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.BUNKHOUSE and not each.done):
		_build(sim, Defs.BUNKHOUSE)
		return false  # Saving up for roofs before the winter.
	if _does_without(kind) or Construction.waits_for(sim, kind) != Defs.Unlock.NONE or Construction.lumber_problem(sim, kind) != "":
		return false
	var places := _places_to_try(sim, kind)
	if kind == Defs.WELL and _options.get("well", "") == "hollow":  # Nearest first.
		places = _in_hollows(sim, places)
	var wells := Water.wells(sim)
	if kind == Defs.COOK_FIRE and _options.get("well", "") == "hollow" and not wells.is_empty():
		places.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return WorldMap.distance(a, wells[0].cell) < WorldMap.distance(b, wells[0].cell))
	if kind == Defs.FISHING_STAGE and _options.get("react", "") == "yes":  # By any fish that have been found.
		for spot in sim.map.known_fish:
			places.append_array(WorldMap.cells_in(Rect2i(spot, Vector2i.ONE).grow(5)))
		places.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return WorldMap.distance(a, sim.map.landing) < WorldMap.distance(b, sim.map.landing))
	if kind == Defs.HUNTING_CAMP:  # Out where the deer are, as the window shows.
		places = _among_deer(sim, places)
	if kind == Defs.COOK_FIRE and _options.get("hunters", "") == "fire":
		places = _by_far_hunters(sim, places)
	for cell in places:
		if Construction.placement_problem(sim, kind, cell) != "" or Patience.breaks_word(sim, kind, cell):
			continue
		if _wall != null and _wall.posts.any(Rect2i(cell, Defs.size_of(kind, 0)).grow(1).has_point):
			continue
		var plan := Construction.plan_building(sim, kind, cell)
		if kind == Defs.COOPERAGE and not Coopering.stores_near(sim, plan.rect()).any(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE):
			continue
		if plan.is_boggy_home() or (plan.is_field() and plan.crop.soil < 60):
			continue
		var trees: Array[Vector2i] = []
		if kind == Defs.LUMBER_CAMP:
			trees = Woodcutting.trees_for(sim, plan, plan.rect().grow(6))
			if trees.size() < 8:
				continue
		return sim.apply_command({
			"type": "place_building", "kind": kind, "cell": cell, "workers": Crews.suggest_workers(sim, plan), "trees": trees,
			"crop": Crops.suggest(sim, plan) if plan.is_field() and sim.picks_work else -1,
		}) == ""
	return false


## Puts a house by the work of the most people who have no house near it, as long as there
## are too few for everyone, and then takes down the bunkhouses, one at a time.
func _house_everyone(sim: Colony) -> void:
	var houses := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.HOUSE)
	if houses.any(func(each: Building) -> bool: return not each.done):
		return
	if houses.size() * 6 >= sim.settlers.size():
		for bunkhouse in sim.buildings:
			if bunkhouse.kind == Defs.BUNKHOUSE and bunkhouse.done:
				sim.apply_command({"type": "dismantle", "id": bunkhouse.id})
				return
		return
	var is_given: bool = _options["houses"] == "given"
	if Construction.lumber_problem(sim, Defs.HOUSE) != "" and not is_given:
		return
	var crews: Dictionary[int, int] = {}
	for settler in sim.settlers:
		var work := Housing.work_of(sim, settler)
		var home := Households.house_of(sim, settler)
		if work != null and (home == null or not Housing.work_near(sim, settler, home)):
			crews[work.id] = crews.get(work.id, 0) + 1
	var near := sim.map.landing
	var most := 0
	for id in crews:
		if crews[id] > most:
			most = crews[id]
			near = sim.building_by_id(id).cell
	var cells := WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(30)).filter(sim.map.in_bounds)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - near).length_squared() < (b - near).length_squared())
	for cell: Vector2i in cells:
		if Construction.placement_problem(sim, Defs.HOUSE, cell) == "":
			var plan := Construction.plan_building(sim, Defs.HOUSE, cell)
			if not plan.is_boggy_home():
				if is_given:
					sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": int(Defs.DEFS[Defs.HOUSE]["timber"])})
				var problem := sim.apply_command({"type": "place_building", "kind": Defs.HOUSE, "cell": cell, "workers": Crews.suggest_workers(sim, plan), "trees": Array([], TYPE_VECTOR2I, "", null)})
				if is_given and problem != "":  # Nobody is idle. The lumber goes back.
					sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": -int(Defs.DEFS[Defs.HOUSE]["timber"])})
				elif is_given:
					sim.apply_command({"type": "dev_finish", "id": sim.buildings[-1].id})
					Housing.house_people(sim)
				return


## The places where a well would be sweet all year, if any of these are, nearest first.
func _in_hollows(sim: Colony, places: Array[Vector2i]) -> Array[Vector2i]:
	var sweet: Array[Vector2i] = []
	for cell in places:
		if sim.map.hollows.has(cell) and Construction.placement_problem(sim, Defs.WELL, cell) == "" and Construction.plan_building(sim, Defs.WELL, cell).sweet:
			sweet.append(cell)
	sweet.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return WorldMap.distance(a, sim.map.landing) < WorldMap.distance(b, sim.map.landing))
	return sweet if not sweet.is_empty() else places


## Nearest first to a hunter's camp that no fire is close enough to, if there is one.
func _by_far_hunters(sim: Colony, places: Array[Vector2i]) -> Array[Vector2i]:
	for camp in sim.buildings:
		if camp.kind == Defs.HUNTING_CAMP and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE and WorldMap.distance(each.cell, camp.cell) <= B.EATS_WITHIN):
			places.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return WorldMap.distance(a, camp.cell) < WorldMap.distance(b, camp.cell))
	return places


## Of the first places a camp could go, the one with the most deer about it.
func _among_deer(sim: Colony, places: Array[Vector2i]) -> Array[Vector2i]:
	var best := Vector2i(-1, -1)
	var most := 0
	var tried := 0
	for cell in places:
		if tried >= 300:
			break
		if Construction.placement_problem(sim, Defs.HUNTING_CAMP, cell) != "":
			continue
		if _options.get("hunters", "near") == "near" and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE and WorldMap.distance(each.cell, cell) <= B.EATS_WITHIN - 2):
			continue
		tried += 1
		var plan := Construction.plan_building(sim, Defs.HUNTING_CAMP, cell)
		var deer := Hunting.deer_near(sim, plan)
		if _options.get("geese", "") == "yes" and Calendar.is_in_season(sim.day(), GEESE_FROM, B.FOWL_LEAVE):
			deer = plan.wet
		if deer > most:
			best = cell
			most = deer
	var found: Array[Vector2i] = []
	if best.x >= 0:
		found.append(best)
	return found


## Inland of the landing place and along the shore, which is a straight one on made-up
## land. On the scenario's it isn't, so there it is all round, nearest first.
func _places_to_try(sim: Colony, kind: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if _options.has("james"):
		var reach := 33
		cells = WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(reach)).filter(func(cell: Vector2i) -> bool:
			return sim.map.in_bounds(cell) and WorldMap.distance(cell, sim.map.landing) >= (1.0 if kind == Defs.FISHING_STAGE else 3.0)
		)
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (a - sim.map.landing).length_squared() < (b - sim.map.landing).length_squared())
		return cells
	for away in range(1 if kind == Defs.FISHING_STAGE else 4, 34):
		for along in range(-away, away + 1):
			cells.append(sim.map.landing + sim.map.inland() * (away if kind != Defs.FISHING_STAGE else away % 8) + sim.map.leftward() * along)
	return cells
