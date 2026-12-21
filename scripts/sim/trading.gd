extends RefCounted
## The neighbors' visits to the trading post, and the bargains struck there.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")


## The finished trading post, or null.
static func trading_post(sim: Colony) -> Building:
	for building in sim.buildings:
		if building.job() == Defs.Job.TRADE:
			return building
	return null


## Why a bargain can't be struck, or "" if it can: copper for so many barrels of
## seed corn and of food, so many axes for more food, and perhaps a gift of copper.
static func trade_problem(sim: Colony, seeds: int, barrels: int, for_axes: int, gift: bool) -> String:
	if sim.neighbors.visit != Neighbors.Visit.HERE:
		return "Nobody is here to trade."
	if seeds == 0 and barrels == 0 and for_axes == 0 and not gift:
		return "Choose something to trade."
	var bargain := sim.neighbors.quote(sim.day(), seeds, barrels, for_axes)
	if sim.copper < bargain["copper"] + (B.GIFT if gift else 0):
		return "You don't have enough copper."
	if for_axes > Tools.to_give(sim, B.Good.AXE):
		return "Every other axe is in use."
	if seeds > sim.neighbors.seed:
		return "They don't have that much seed corn."
	# The last axe may buy less than it is worth, but it has to buy something.
	var without_last: int = sim.neighbors.quote(sim.day(), 0, barrels, maxi(0, for_axes - 1))["food"]
	if barrels > sim.neighbors.food or (for_axes > 0 and barrels + without_last >= sim.neighbors.food):
		return "They don't have that much food."
	return ""


static func update_neighbors(sim: Colony) -> void:
	var post := trading_post(sim)
	if post == null:
		return
	if not sim.neighbors.path.is_empty():
		sim.neighbors.pos = sim.map.walk(sim.neighbors.pos, sim.neighbors.path)
		return
	match sim.neighbors.visit:
		Neighbors.Visit.AWAY:
			sim.neighbors.ticks_left -= 1
			if sim.neighbors.ticks_left <= 0:
				invite(sim, post)
		Neighbors.Visit.COMING:
			sim.neighbors.arrive(sim.day())
		Neighbors.Visit.HERE:
			sim.neighbors.ticks_left -= 1
			if sim.neighbors.ticks_left <= 0:
				end_visit(sim)
		Neighbors.Visit.GOING:
			if not sim.neighbors.go_home(sim.rng):
				sim.tell({"kind": "trader_away", "name": sim.neighbors.trader})


## The trading party comes out of the woods, somewhere inland.
static func invite(sim: Colony, post: Building) -> void:
	var to := _counter(sim, post)
	for attempt in 60:
		var from := post.cell + sim.map.inland() * sim.rng.randi_range(B.COMES_FROM.x, B.COMES_FROM.y)
		from -= sim.map.leftward() * sim.rng.randi_range(-10, 10)
		if sim.map.is_walkable(from) and sim.map.reachable(from, to):
			sim.neighbors.set_out(sim.day(), from, sim.rng)
			send_party(sim, to)
			return


## Where visitors stand: in front of the counter if they can, and clear of trees.
static func _counter(sim: Colony, post: Building) -> Vector2i:
	var best := Colony.NOWHERE
	var best_score := -100
	for cell in sim.map.cells_beside(post.rect()):
		var score := 3 if cell.y == post.rect().end.y else (1 if cell.x == post.rect().end.x else 0)
		score -= Woodcutting.trees_for(sim, null, Rect2i(cell, Vector2i(2, 2))).size()
		if score > best_score:
			best = cell
			best_score = score
	return best


static func send_party(sim: Colony, to: Vector2i) -> void:
	sim.neighbors.path = sim.map.find_path(Vector2i(sim.neighbors.pos.round()), to)


## Strikes a bargain with the visitors, who then set off home.
static func trade(sim: Colony, seeds: int, barrels: int, for_axes: int, gift: bool) -> String:
	var problem := trade_problem(sim, seeds, barrels, for_axes, gift)
	if problem != "":
		return problem
	var bargain := sim.neighbors.quote(sim.day(), seeds, barrels, for_axes)
	var paid: int = bargain["copper"] + (B.GIFT if gift else 0)
	var bought: int = barrels + bargain["food"]
	sim.copper -= paid
	Tools.hand_over(sim, B.Good.AXE, for_axes)
	sim.neighbors.copper_had += paid * 100
	sim.neighbors.axes_had += for_axes * 100
	if gift:
		sim.neighbors.regard = mini(100, sim.neighbors.regard + B.REGARD_GIFT)
	sim.neighbors.pleased = true
	if seeds > 0:
		if sim.seed_bought == 0 and not sim.unlock_all:
			sim.tell({"kind": "unlocked", "by": Defs.Unlock.SEED})
		trading_post(sim).add(B.Good.SEED, seeds)
		sim.seed_bought += seeds
	if bought > 0:
		trading_post(sim).add(B.Good.FOOD, bought)
		sim.food_bought += bought
	if seeds + bought > 0:
		sim.tell({"kind": "traded", "food": bought, "seed": seeds})
	return end_visit(sim)


static func end_visit(sim: Colony) -> String:
	if sim.neighbors.visit != Neighbors.Visit.HERE:
		return "Nobody is here to trade."
	sim.neighbors.leave()
	send_party(sim, sim.neighbors.home)
	return ""


## Those at the trading post carry what was bought to a storehouse, or to the
## landing place if there is no room in one.
static func find_trading_work(sim: Colony, settler: Settler, claims: Claims, post: Building) -> bool:
	for good: B.Good in [B.Good.SEED, B.Good.FOOD]:
		var count := post.amount(good)
		count -= claims.stock.get(Vector2i(post.id, good), 0)
		if count <= 0:
			continue
		var room := mini(count, B.LOAD[good]) if B.FOODS.has(good) else 0
		var store := Hauling.closest_storehouse(sim, post, claims, room)
		if store == null:
			store = sim.buildings[0]
		return Hauling.start_haul(sim, settler, good, count, post.cell, post.id, store.id)
	return false
