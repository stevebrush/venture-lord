extends Node2D
## Draws everything that stands on the ground: trees, goods, buildings and
## settlers. Sorted by how near the front each one is.

const Art := preload("res://scripts/view/placeholder_art.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const FieldArt := preload("res://scripts/view/field_art.gd")
const Iso := preload("res://scripts/view/iso.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Plan := preload("res://scripts/view/plan.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")

const TIMBER_PER_LOG := 4.0  ## How much each log drawn at a lumber camp stands for.
const BADGE_HEIGHT := 46.0
const SAILS_FROM := Vector2i(14, 16)  ## From where it lies, in tiles out to sea and to the left.
const RIPPLE_SPEED := 4.0  ## Pictures a second.
const FISH_SHOWN := 6.0  ## Drawn at a spot that is full.
const MARKED_TINT := Color(1.0, 0.86, 0.66)
## How a house looks until this much of it is built.
const GOING_UP := {
	Art.Step.FRAME_FLAT: 0.2, Art.Step.FRAME_LOW: 0.3, Art.Step.FRAME_HIGH: 0.4, Art.Step.FRAME: 0.7,
}
const ROLES := {
	Defs.Job.NONE: Art.Role.BUILDER, Defs.Job.FELL: Art.Role.WOODCUTTER,
	Defs.Job.COOK: Art.Role.COOK, Defs.Job.FISH: Art.Role.FISHER,
	Defs.Job.MOVE: Art.Role.BUILDER, Defs.Job.TRADE: Art.Role.IDLE,
	Defs.Job.FARM: Art.Role.FARMER,
}
const CORN_VARIANTS := 5
const PARCHED := Color(1.0, 0.92, 0.66)  ## Corn that has had too little rain.
const DRY_ENOUGH_TO_SHOW := 60  ## Percent of the rain it needs.
const PARTY: Array[Vector2] = [Vector2(0, 0), Vector2(-17, -7), Vector2(14, -10)]
const PLAN_TINT := Color(0.85, 1.0, 0.75, 0.55)
const POOR_PLAN_TINT := Color(1.0, 0.88, 0.45, 0.6)

var _iso: Iso
var _art: Art
var _field_art: FieldArt
var _seen_revision := -1
var _time := 0.0

var _trees: Dictionary[Vector2i, Sprite2D] = {}
var _marks: Dictionary[Vector2i, Sprite2D] = {}
var _stumps: Dictionary[Vector2i, Sprite2D] = {}
var _ferns: Dictionary[Vector2i, Sprite2D] = {}  ## In the green hollows.
var _piles: Dictionary[Vector3i, Sprite2D] = {}
var _buildings: Dictionary[int, Sprite2D] = {}
var _plots: Dictionary[int, Sprite2D] = {}
var _corn: Dictionary[int, Array] = {}  ## A sprite for each tile of a field.
var _site_timber: Dictionary[int, Sprite2D] = {}  ## Waiting to be built in.
var _settlers: Dictionary[int, Sprite2D] = {}
var _badges: Dictionary[int, Sprite2D] = {}  ## Over sites that need people.
var _seed_badges: Dictionary[int, Sprite2D] = {}  ## Over fields with a choice to make.
var _tree_badges: Dictionary[int, Sprite2D] = {}  ## Over camps that need trees.
## Whether to point out the fishing spots, for placing a stage.
var show_fishing := false
var _ripples: Dictionary[Vector2i, Sprite2D] = {}
var _fish_signs: Dictionary[Vector2i, Sprite2D] = {}
var pointed_at := -1  ## The id of someone to point out, or -1.
var _pointer: Sprite2D
var _ghost: Sprite2D  ## The building being planned.
var _plan: Plan
var _seen_camp := 0
var _seen_choosing := false
var _visitors: Array[Sprite2D] = []  ## The neighbors' trading party.
var _visitors_before := Vector2.ZERO
var _trade_sign: Sprite2D
var _ship: Sprite2D
var _before: Dictionary[int, Vector2] = {}  ## Settler positions one tick ago.


func setup(iso: Iso) -> void:
	_iso = iso
	_art = Art.new(iso)
	_field_art = FieldArt.new(iso)
	y_sort_enabled = true


## Shows a building that is being planned, and the trees chosen for it. Call it
## again whenever the plan changes, or with null when there is none.
func show_plan(plan: Plan, has_drawback := false) -> void:
	_plan = plan
	_seen_revision = -1
	if _ghost == null:
		_ghost = _add_sprite({}, Vector2.ZERO)
	_ghost.visible = plan != null
	if plan != null:
		_ghost.modulate = POOR_PLAN_TINT if has_drawback else PLAN_TINT
		_ghost.position = _iso.front_corner(plan.building.rect())
		_ghost.z_index = -1 if plan.building.is_field() else 0
		Art.apply(_ghost, finished_art(plan.building.kind))


## A picture of one, for the list of what can be built.
func picture_of(kind: String) -> Texture2D:
	if kind == Defs.LUMBER_CAMP:  # There is little to see of it without the logs.
		return _art.lumber_camp(Defs.DEFS[kind]["size"], true, 12)["texture"]
	return finished_art(kind)["texture"]


## How a kind of building looks when it is done.
func finished_art(kind: String) -> Dictionary:
	var size: Vector2i = Defs.DEFS[kind]["size"]
	match kind:
		Defs.LUMBER_CAMP:
			return _art.lumber_camp(size, true, 0)
		Defs.COOK_FIRE:
			return _art.cook_fire(size, true, true, 0)
		Defs.FIELD:
			return _field_art.ground(size, 1.0)
		Defs.TRADING_POST:
			return _art.trading_post(size, 1.0, 0)
		Defs.FISHING_STAGE:
			return _art.fishing_stage(size, 1.0, 0)
		Defs.WELL:
			return _art.well(size, 1.0)
	return _art.house(kind, size, Art.Step.DONE)


## Call just before the last tick of a frame, so movement can be smoothed.
func remember_positions(sim: Colony) -> void:
	for settler in sim.settlers:
		_before[settler.id] = settler.pos
	_visitors_before = sim.neighbors.pos


## `between` is how far the clock is from the last tick to the next, 0 to 1.
## Trees are marked for the camp `camp_id` and no other, or for none if it is 0.
## With `is_choosing`, those that other camps have are marked too, but faded.
func show_state(
	sim: Colony, between: float, animation_delta: float, camp_id: int, is_choosing: bool
) -> void:
	_time += animation_delta
	if sim.revision != _seen_revision or camp_id != _seen_camp or is_choosing != _seen_choosing:
		_seen_choosing = is_choosing
		_seen_revision = sim.revision
		_seen_camp = camp_id
		_show_trees(sim, camp_id, is_choosing)
		_show_piles(sim)
	_show_fish(sim)
	_show_buildings(sim)
	_show_settlers(sim, between)
	_show_visitors(sim, between)
	_show_ship(sim)


## The settler drawn nearest to a point, or null.
func settler_near(sim: Colony, world: Vector2) -> Settler:
	var best: Settler = null
	var best_gap := 14.0
	for settler in sim.settlers:
		var gap := (_settlers[settler.id].position - Vector2(0, 10)).distance_to(world)
		if gap < best_gap:
			best = settler
			best_gap = gap
	return best


## The building whose picture covers this point, front-most first, or null.
func building_near(sim: Colony, world: Vector2) -> Building:
	var best: Building = null
	for building in sim.buildings:
		if not _buildings.has(building.id):
			continue
		var sprite := _buildings[building.id]
		if not sprite.is_pixel_opaque(sprite.to_local(world)):
			continue
		if best == null or sprite.position.y > _buildings[best.id].position.y:
			best = building
	return best


func _show_trees(sim: Colony, camp_id: int, is_choosing: bool) -> void:
	var marked: Dictionary[Vector2i, int] = {}
	for cell in sim.map.marked:
		if is_choosing or sim.map.marked[cell] == camp_id:
			marked[cell] = sim.map.marked[cell]
	if _plan != null:
		for cell in _plan.trees:
			marked[cell] = Building.PLANNED
	_drop_missing(_trees, sim.map.trees)
	_drop_missing(_marks, marked)
	_drop_missing(_stumps, sim.map.stumps)
	for cell in sim.map.trees:
		if not _trees.has(cell):
			var sprite := _add_sprite(_art.tree(sim.map.trees[cell]), _iso.to_world(cell))
			# Nudge and resize each tree so the woods don't look planted in rows.
			var chance := absi(hash(cell))
			sprite.position += Vector2(chance % 17 - 8, (chance / 17) % 9 - 4)
			sprite.scale *= 0.85 + (chance / 153 % 30) * 0.01
			_trees[cell] = sprite
		_trees[cell].modulate = MARKED_TINT if marked.has(cell) else Color.WHITE
	for cell: Vector2i in marked:
		if not _marks.has(cell):
			var sprite := Sprite2D.new()
			Art.apply(sprite, _art.mark())
			sprite.position = _trees[cell].position - Vector2(0, 30)
			sprite.z_index = 1
			add_child(sprite)
			_marks[cell] = sprite
		_marks[cell].modulate.a = 1.0 if marked[cell] == camp_id else 0.35
	var ferns: Dictionary[Vector2i, bool] = {}
	for cell in sim.map.hollows:
		if sim.building_at(cell) == null:
			ferns[cell] = true
			if not _ferns.has(cell):
				var chance := absi(hash(cell))
				var nudge := Vector2(chance % 21 - 10, (chance / 21) % 9 - 4)
				_ferns[cell] = _add_sprite(_art.fern(chance / 200 % Art.FERNS), _iso.to_world(cell) + nudge)
	_drop_missing(_ferns, ferns)
	for cell in sim.map.stumps:
		if not _stumps.has(cell):
			_stumps[cell] = _add_sprite(_art.stump(), _iso.to_world(cell))


func _show_piles(sim: Colony) -> void:
	_drop_missing(_piles, sim.piles)
	for key in sim.piles:
		if not _piles.has(key):
			_piles[key] = _add_sprite({}, _iso.to_world(Vector2(key.x, key.y)))
		Art.apply(_piles[key], _art.pile(key.z, sim.piles[key]))


func _show_buildings(sim: Colony) -> void:
	var present: Dictionary[int, bool] = {}
	var with_timber: Dictionary[int, bool] = {}
	var needy: Dictionary[int, bool] = {}
	var out_of_trees: Dictionary[int, bool] = {}
	var choosing: Dictionary[int, bool] = {}
	for building in sim.buildings:
		present[building.id] = true
		if not _buildings.has(building.id):
			var corner := _iso.front_corner(building.rect())
			_buildings[building.id] = _add_sprite({}, corner)
			if building.is_field():  # It lies flat, for people to walk across.
				_buildings[building.id].z_index = -1
			else:
				_plots[building.id] = _add_sprite(_art.plot(building.rect().size), corner)
				_plots[building.id].z_index = -1
		Art.apply(_buildings[building.id], _building_art(sim, building))
		if building.is_field():
			_show_corn(building)
		var lumber := building.timber_unused()
		if building.kind == Defs.LANDING:
			lumber = building.amount(B.Good.TIMBER)
		if lumber > 0:
			with_timber[building.id] = true
			if not _site_timber.has(building.id):
				var front := Vector2(building.rect().end) - Vector2(1.2, 1.2)
				if building.kind == Defs.LANDING:  # Beside the tent, clear of the barrels.
					front = Vector2(building.rect().position.x + 0.3, building.rect().end.y)
				_site_timber[building.id] = _add_sprite({}, _iso.to_world(front))
			Art.apply(_site_timber[building.id], _art.pile(B.Good.TIMBER, lumber))
		if Crews.needs_people(sim, building):
			needy[building.id] = true
			_show_badge(_badges, building, _art.needs_people())
		elif Woodcutting.needs_trees(sim, building):
			out_of_trees[building.id] = true
			_show_badge(_tree_badges, building, _art.needs_trees())
		elif building.choosing_seed:
			choosing[building.id] = true
			_show_badge(_seed_badges, building, _art.choose_seed())
	_drop_missing(_badges, needy)
	_drop_missing(_tree_badges, out_of_trees)
	_drop_missing(_seed_badges, choosing)
	_drop_missing(_site_timber, with_timber)
	_drop_missing(_buildings, present)
	for id: int in _corn.keys():
		if not present.has(id):
			for sprite: Sprite2D in _corn[id]:
				sprite.queue_free()
			_corn.erase(id)
	_drop_missing(_plots, present)


## Each tile of corn is drawn by itself, so people can be seen in among it.
func _show_corn(field: Building) -> void:
	if not field.done:
		return
	var cells := WorldMap.cells_in(field.rect())
	if not _corn.has(field.id):
		_corn[field.id] = cells.map(func(cell: Vector2i) -> Sprite2D:
			return _add_sprite({}, _iso.to_world(cell))
		)
	var looks := FieldArt.looks(field)
	var weedy := FieldArt.is_weedy(field)
	var parched := field.crop.state == Crop.State.GROWING and field.crop.days > 20
	parched = parched and field.crop.rain() < DRY_ENOUGH_TO_SHOW
	for i in cells.size():
		var sprite: Sprite2D = _corn[field.id][i]
		Art.apply(sprite, _field_art.corn(looks[i], weedy, i % CORN_VARIANTS))
		sprite.modulate = PARCHED if parched else Color.WHITE


func _show_fish(sim: Colony) -> void:
	for cell in sim.map.fish:
		if not _ripples.has(cell):
			_ripples[cell] = _add_sprite({}, _iso.to_world(cell))
			_ripples[cell].z_index = -1
			_fish_signs[cell] = _add_sprite(_art.fish_sign(), Vector2.ZERO)
			_fish_signs[cell].z_index = 1
		var phase := int(_time * RIPPLE_SPEED + cell.y * 5) % Art.RIPPLE_PHASES
		var fish := ceili(sim.map.fish[cell] * FISH_SHOWN / float(B.MOST_FISH) - 0.3)
		Art.apply(_ripples[cell], _art.ripples(phase, fish))
		_ripples[cell].modulate.a = 0.3 if fish == 0 else 0.9
		_ripples[cell].visible = Fishing.knows_fish(sim, cell)
		_fish_signs[cell].visible = show_fishing and Fishing.knows_fish(sim, cell)
		var bob := sin(Time.get_ticks_msec() * 0.004) * 3.0
		_fish_signs[cell].position = _iso.to_world(cell) - Vector2(0, 26 + bob)


## Hangs a sign over a building, bobbing to catch the eye.
func _show_badge(badges: Dictionary[int, Sprite2D], building: Building, art: Dictionary) -> void:
	if not badges.has(building.id):
		badges[building.id] = _add_sprite(art, Vector2.ZERO)
		badges[building.id].z_index = 1
	var rect := building.rect()
	var middle := Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) * 0.5
	var bob := sin(Time.get_ticks_msec() * 0.004) * 3.0
	badges[building.id].position = _iso.to_world(middle) - Vector2(0, BADGE_HEIGHT + bob)


func _building_art(sim: Colony, building: Building) -> Dictionary:
	var size := building.rect().size
	if building.kind == Defs.LANDING:
		return _art.landing(size, building.food())
	if building.is_field():
		return _field_art.ground(size, building.progress())
	if building.kind == Defs.TRADING_POST:
		return _art.trading_post(size, building.progress(), building.amount(B.Good.FOOD) + building.amount(B.Good.SEED))
	if building.kind == Defs.LUMBER_CAMP:
		var logs := ceili(building.amount(B.Good.TIMBER) / TIMBER_PER_LOG)
		return _art.lumber_camp(size, building.done, logs)
	if building.kind == Defs.COOK_FIRE:
		var lit := building.cooked > 0 or not sim.workers_at(building.id).is_empty()
		return _art.cook_fire(size, building.done, lit, building.food())
	if building.kind == Defs.FISHING_STAGE:
		return _art.fishing_stage(size, building.progress(), building.amount(B.Good.FOOD))
	if building.kind == Defs.WELL:
		return _art.well(size, building.progress())
	return _art.house(building.kind, size, _step(building))


func _step(building: Building) -> Art.Step:
	if building.done:
		return Art.Step.DONE
	if building.work == 0:
		return Art.Step.STAKES
	var built := building.progress()
	for step: Art.Step in GOING_UP:
		if built < GOING_UP[step]:
			return step
	return Art.Step.WALLS


func _show_settlers(sim: Colony, between: float) -> void:
	var roles: Dictionary[int, Art.Role] = {0: Art.Role.IDLE}
	for building in sim.buildings:
		roles[building.id] = Art.Role.FARMER if building.is_field() else ROLES[building.job()]
	var alive: Dictionary[int, bool] = {}
	for settler in sim.settlers:
		alive[settler.id] = true
		if not _settlers.has(settler.id):
			_settlers[settler.id] = _add_sprite({}, Vector2.ZERO)
		var sprite := _settlers[settler.id]
		var role: Art.Role = roles.get(settler.site, Art.Role.IDLE) if settler.sick == 0 else Art.Role.SICK
		Art.apply(sprite, _art.settler(role, settler.carrying, settler.meal > 0))

		# Each person keeps a little to one side, so a crowd doesn't stack up.
		var aside := Vector2(settler.id * 7 % 15 - 7, settler.id % 3 - 1)
		var from: Vector2 = _before.get(settler.id, settler.pos)
		var to := _iso.to_world(from.lerp(settler.pos, between)) + aside
		if absf(to.x - sprite.position.x) > 0.01:
			sprite.flip_h = to.x < sprite.position.x
		sprite.position = to

		var beat := _time * 9.0 + settler.id
		sprite.rotation = 0.0
		if sprite.flip_h:
			sprite.offset.x = -sprite.texture.get_width() - sprite.offset.x
		if settler.sick > 0 and settler.path.is_empty() and settler.meal == 0:
			sprite.rotation = -1.45 if sprite.flip_h else 1.45  # Lying down.
		elif settler.is_working():
			sprite.rotation = sin(beat) * 0.22
		elif not settler.path.is_empty():
			sprite.offset.y -= absf(sin(beat)) * 2.5
	_drop_missing(_settlers, alive)
	_show_pointer()


func _show_visitors(sim: Colony, between: float) -> void:
	var near := sim.neighbors
	while _visitors.size() < PARTY.size():
		_visitors.append(_add_sprite({}, Vector2.ZERO))
	# Arriving out of the woods is a jump, not a walk across the map.
	var from := _visitors_before if _visitors_before.distance_to(near.pos) < 2.0 else near.pos
	var to := _iso.to_world(from.lerp(near.pos, between))
	for i in PARTY.size():
		var sprite := _visitors[i]
		sprite.visible = near.is_about()
		if not sprite.visible:
			continue
		Art.apply(sprite, _art.visitor(i, near.food + near.seed > i * 4))
		var spot := to + PARTY[i]
		if absf(spot.x - sprite.position.x) > 0.01:
			sprite.flip_h = spot.x < sprite.position.x
		sprite.position = spot
		if sprite.flip_h:
			sprite.offset.x = -sprite.texture.get_width() - sprite.offset.x
		if not near.path.is_empty():
			sprite.offset.y -= absf(sin(_time * 9.0 + i * 1.3)) * 2.5
	if _trade_sign == null:
		_trade_sign = _add_sprite(_art.trade_sign(), Vector2.ZERO)
		_trade_sign.z_index = 1
	_trade_sign.visible = near.visit in [Neighbors.Visit.COMING, Neighbors.Visit.HERE]
	_trade_sign.position = to - Vector2(2, 44 + sin(Time.get_ticks_msec() * 0.004) * 3.0)


## Comes in from the open sea, lies off the landing place, and goes the same way.
func _show_ship(sim: Colony) -> void:
	if _ship == null:
		_ship = _add_sprite(_art.ship(true), Vector2.ZERO)
	_ship.visible = sim.ship.is_about()
	if not _ship.visible:
		return
	var berth := sim.map.landing
	while sim.map.terrain_at(berth) != WorldMap.Terrain.DEEP:
		berth += sim.map.seaward
	var near := sim.ship.how_near()
	var from := berth + sim.map.seaward * SAILS_FROM.x + sim.map.leftward() * SAILS_FROM.y
	var at := Vector2(berth + sim.map.seaward * 2 - sim.map.leftward() * 2).lerp(Vector2(from), pow(1.0 - near, 1.4))
	Art.apply(_ship, _art.ship(sim.ship.at != Ship.At.HERE))
	_ship.flip_h = sim.ship.at == Ship.At.LEAVING
	if _ship.flip_h:
		_ship.offset.x = -_ship.texture.get_width() - _ship.offset.x
	_ship.position = _iso.to_world(at) + Vector2(0, sin(Time.get_ticks_msec() * 0.0016) * 1.5)
	_ship.modulate.a = clampf(near * 5.0, 0.0, 1.0)


## Whether the ship is at this point on the screen.
func is_ship_near(sim: Colony, world: Vector2) -> bool:
	return sim.ship.is_about() and _ship != null and _ship.is_pixel_opaque(_ship.to_local(world))


## Whether a point is on one of the trading party.
func is_visitor_near(sim: Colony, world: Vector2) -> bool:
	return sim.neighbors.is_about() and _visitors.any(func(sprite: Sprite2D) -> bool:
		return (sprite.position - Vector2(0, 10)).distance_to(world) < 14.0
	)


func _show_pointer() -> void:
	if _pointer == null:
		_pointer = _add_sprite(_art.pointer(), Vector2.ZERO)
		_pointer.z_index = 1
	_pointer.visible = _settlers.has(pointed_at)
	if _pointer.visible:
		var bob := sin(Time.get_ticks_msec() * 0.006) * 2.5
		_pointer.position = _settlers[pointed_at].position - Vector2(0, 26 + bob)


func _add_sprite(art: Dictionary, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	if not art.is_empty():
		Art.apply(sprite, art)
	sprite.position = at
	add_child(sprite)
	return sprite


func _drop_missing(sprites: Dictionary, wanted: Dictionary) -> void:
	for key: Variant in sprites.keys():
		if not wanted.has(key):
			sprites[key].queue_free()
			sprites.erase(key)
