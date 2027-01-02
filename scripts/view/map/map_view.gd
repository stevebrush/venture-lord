extends Node3D
## The map in 3D and everything on it. The rest of the game draws it, moves the camera
## and asks what is under the mouse only through this. Places are given as points on the
## screen, or as cells.

const Asks := preload("res://scripts/view/asks.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Building := preload("res://scripts/sim/building.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const BuildingsView := preload("res://scripts/view/map/buildings_view.gd")
const BattleView := preload("res://scripts/view/map/battle_view.gd")
const BoatsView := preload("res://scripts/view/map/boats_view.gd")
const HogsView := preload("res://scripts/view/map/hogs_view.gd")
const RatsView := preload("res://scripts/view/map/rats_view.gd")
const CrittersView := preload("res://scripts/view/map/critters_view.gd")
const BirdsView := preload("res://scripts/view/map/birds_view.gd")
const WildfowlView := preload("res://scripts/view/map/wildfowl_view.gd")
const CampView := preload("res://scripts/view/map/camp_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const DustView := preload("res://scripts/view/map/dust_view.gd")
const PEGS_HANG := Vector2(0.9, 0.12)  ## How high new pegs hang to begin with, and for how many seconds,
const PEGS_LIFT := Vector2(2.1, 0.22)  ## how high they are then lifted, and how long that takes,
const PEGS_FALL := 0.16  ## how long they take to come down,
const PEGS_STAY := 0.75  ## and how long they show after that.
const Eye := preload("res://scripts/view/map/eye.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const BarsView := preload("res://scripts/view/map/bars_view.gd")
const NinePinsView := preload("res://scripts/view/map/nine_pins_view.gd")
const TracksView := preload("res://scripts/view/map/tracks_view.gd")
const GrumblesView := preload("res://scripts/view/map/grumbles_view.gd")
const HeartsView := preload("res://scripts/view/map/hearts_view.gd")
const FogView := preload("res://scripts/view/map/fog_view.gd")
const ForestView := preload("res://scripts/view/map/forest_view.gd")
const JourneysView := preload("res://scripts/view/map/journeys_view.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Outline := preload("res://scripts/view/map/outline.gd")
const ReachView := preload("res://scripts/view/map/reach_view.gd")
const SpringView := preload("res://scripts/view/map/spring_view.gd")
const CellsView := preload("res://scripts/view/map/cells_view.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const IconsView := preload("res://scripts/view/map/icons_view.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const ArcsView := preload("res://scripts/view/map/arcs_view.gd")
const Tubes := preload("res://scripts/view/map/tubes.gd")
const BandsView := preload("res://scripts/view/map/bands_view.gd")
const RouteView := preload("res://scripts/view/map/route_view.gd")
const BandView := preload("res://scripts/view/map/band_view.gd")
const PalisadeView := preload("res://scripts/view/map/palisade_view.gd")
const TripPictures := preload("res://scripts/view/map/trip_pictures.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const PeopleView := preload("res://scripts/view/map/people_view.gd")
const SeaView := preload("res://scripts/view/map/sea_view.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const SeasonView := preload("res://scripts/view/map/season_view.gd")
const SignsView := preload("res://scripts/view/map/signs_view.gd")
const Town := preload("res://scripts/sim/town.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const YardsView := preload("res://scripts/view/map/yards_view.gd")

const PULSE := 1.6  ## Seconds for a planned building to fade and come back.
const ASKS_EVERY := 200  ## Milliseconds between finding out what the buildings ask for.
const SALUTE := 3  ## Guns.
const ANSWERS_AFTER := 6.0  ## Seconds, once the camera has come to them.
const CHEERS_FOR := 7000  ## Milliseconds.
const WALL_SIGN := 2.1  ## How high over the ground those hang.
const PLAN_TINT := Palette.GOOD_GHOST
const POOR_PLAN_TINT := Palette.POOR_GHOST
const PERSON_REACH := 0.35  ## How close to someone the mouse has to be, in cells.
const LINE := 0.0045  ## How thick outlines are, as a part of the height of the screen.
const PICTURE := Vector2i(256, 192)
const HEART := 0.5  ## Cells over the ground that arrows and bands take hold of a building.
const GRID := 0.65
const FAINT_GRID := 0.6  ## While there is a lot else to see.

var eye := Eye.new()
var land := LandView.new()
var forest := ForestView.new()
var buildings := BuildingsView.new()
var grumbles := GrumblesView.new()  ## Over those who have something to complain of.
var is_still := false  ## Whether the clock stands still.
var hearts := HeartsView.new()  ## Over the chapel when there is a wedding, and a homestead when there is a birth.
var nine_pins := NinePinsView.new()
var tracks := TracksView.new()  ## Where people walk, while a building is being placed.
var bars := BarsView.new()  ## How far along work on a building is, and what state it is in.
var people := PeopleView.new()
var band: BandView  ## The armed men who come with the neighbors the first time.
var hogs := HogsView.new()
var rats := RatsView.new()  ## About the stores.
var critters := CrittersView.new()  ## Crows, deer and dogs at the fields.
var birds := BirdsView.new()  ## Vultures over the dead.
var season := SeasonView.new()
var wildfowl := WildfowlView.new()  ## Geese, in winter.
var camp := CampView.new()
var yards := YardsView.new()  ## Paths, and what lies about by buildings.
var journeys := JourneysView.new()
var sea := SeaView.new()
var boats := BoatsView.new()
var fog := FogView.new()
var palisade := PalisadeView.new()
var battles := BattleView.new()  ## Those who come to fight, and the shooting.
var signs := SignsView.new()
var cursor := Outline.new()  ## What is under the mouse.
var selection := Outline.new()  ## The building the player has chosen.
var reach := ReachView.new()  ## How far the chosen building, or one being placed, reaches.
var other_reaches: Array[ReachView] = []  ## The same for others of its kind.
var well_reaches: Array[ReachView] = []
var food_reaches: Array[ReachView] = []
var spring := SpringView.new()
var lit := CellsView.new()  ## The cells that it reaches,
var reached := CellsView.new()  ## and those that others like it reach.
var arcs := ArcsView.new()  ## On trial: to those that it helps or harms.
var bands := BandsView.new()  ## On trial: from a place of work being placed to what it needs.
var icons := IconsView.new()
var field := CellsView.new()  ## The squares of a farm being placed.
var picked := CellsView.new()  ## What a building would use up, each on its own.
var worth := CellsView.new()  ## How good each cell is.
var water := CellsView.new()  ## What water lies under it.
var shore := CellsView.new()  ## Where nothing can go, as it is too close to the water.
var gaps: Array[int] = []  ## Places that have none of `gap_part`, by their ids.
var sick_from: Array[Dictionary] = []  ## What makes people sick, as Health.sources() has it.
var gap_part := JobRating.Part.BED
var route := RouteView.new()  ## The way that water carriers go.
var pointed_at := -1  ## The id of someone to point out, or -1.
var _before_it: Array[int] = []  ## What stands in front of the building that is chosen.
const SPREADS := 6.0  ## How fast signs fan out, a second.
var hovered := 0  ## The building under the mouse, whose signs fan out.
var _spread: Dictionary[int, float] = {}
var _chosen_as := []  ## What that was worked out for.
var on_rounds: Array[int] = []  ## Those who go their rounds from the building that is chosen, to point out.
var show_fishing := false  ## Whether to point out the fishing spots, for placing a stage.
var show_earth := false  ## The same of dark earth, for placing a field, and
var show_greens := false  ## of green hollows, for placing a well.
var show_spring := false  ## of the spring, for placing a water house.
var _saluted := -1  ## As Colony.saluted_on was when last seen.
var wall_sides: Array[Dictionary] = []  ## The stretches of a palisade to say of whether anyone could climb them. See Palisade.stretches().
var guarded: Array[int] = []  ## Stores to show as guarded, by their ids.
var watered: Array[int] = []  ## Places to show as getting their water from the chosen well.
var _asked: Array[Array] = []  ## See _find_asked(), and when it was and for what.
var _asked_as_of := -Vector2i.ONE
var _asked_at := -ASKS_EVERY
var _asked_watered: Array[int] = []
var is_quiet := false  ## Whether to keep the grid faint, and leave out the signs and lines that have nothing to do with what the map shows.
var show_grid := false

var _sun := DirectionalLight3D.new()
var _ghost := MeshInstance3D.new()
var _tint := StandardMaterial3D.new()
var dust := DustView.new()
var _pegs := MeshInstance3D.new()  ## Round a site that is only marked out.
var _pulse := 0.0
var _seen_revision := -1
var _seen_dark := -1
var _seen_camp := 0
var _seen_choosing := false
var _seen_side := Vector2.ZERO
var _built_on: Dictionary[Vector2i, bool] = {}
var _pictures: Dictionary[String, SubViewport] = {}
var _trips: TripPictures
var _country: WorldMap
var _neighbors_met: Callable


func setup(sim: Colony) -> void:
	var noise := _noise_picture()
	var models := BuildingModels.new(noise)
	land.setup(sim.map, noise)
	forest.setup(land)
	buildings.setup(land, models, noise)
	people.setup(land)
	band = BandView.new(people, land)
	people.boats = boats
	palisade.setup(land, models)
	battles.setup(people, land, buildings, sea)
	birds.setup(land)
	critters.setup(land)
	hogs.setup(land, buildings)
	rats.setup(land)
	wildfowl.setup(sim.map)
	camp.setup(land, models)
	yards.setup(land, models)
	people.settle_town(sim.map)
	journeys.setup(sim.map, land, buildings, models.wood)
	spring.setup(sim.map, land, noise, models.wood)
	sea.setup(models.wood)
	boats.setup(models.wood)
	eye.setup(land)
	fog.setup(eye, noise)
	forest.hide_unexplored(fog.explored)
	cursor.setup(land)
	selection.setup(land)
	reach.setup(land)
	route.setup(land)
	route.material_override = reach.material_override
	for each: Node3D in [worth, water, shore, reached, lit, picked, field]:
		each.setup(land)
	nine_pins.setup()
	tracks.setup(land, reach.material_override)
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.material_overlay = buildings.hidden
	_ghost.hide()
	_pegs.hide()
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_light()
	for part: Node in [land, forest, buildings, camp, yards, people, palisade, battles, hogs, rats, birds, critters, wildfowl, journeys, spring, sea, boats, nine_pins, _ghost, _pegs, dust, tracks, selection, cursor, reach, route, worth, water, shore, reached, lit, picked, field, eye, fog, bands, arcs, grumbles, bars, hearts, icons, signs]:
		add_child(part)
	for kind in Defs.CAN_BUILD + Defs.FOR_WAR + Defs.FOR_NEEDS:
		_pictures[kind] = _take_picture(kind)
	_country = sim.map
	_neighbors_met = func() -> bool: return sim.neighbors.is_met
	_trips = TripPictures.new(models.wood, noise, _sun)
	get_viewport().msaa_3d = Viewport.MSAA_4X


## Call just before the last tick of a frame, so movement can be smoothed.
func remember_positions(sim: Colony) -> void:
	people.remember_positions(sim)
	boats.remember_positions(sim)
	battles.remember_positions(sim)


## `between` is how far the clock is from the last tick to the next, 0 to 1, and `speed`
## how fast things should seem to move.
## Trees are marked for the camp `camp_id` and no other, or for none if it is 0.
## With `is_choosing`, those that other camps have are marked too, but more faintly.
func show_state(sim: Colony, between: float, delta: float, speed: float, camp_id: int, is_choosing: bool) -> void:
	if sim.revision != _seen_revision or camp_id != _seen_camp or is_choosing != _seen_choosing:
		_seen_revision = sim.revision
		_seen_camp = camp_id
		_seen_choosing = is_choosing
		_seen_side = Vector2.ZERO
		_built_on = {}
		for building in sim.buildings:
			for cell in WorldMap.cells_in(building.rect()):
				_built_on[cell] = true
			for cell in building.land:
				if Farms.is_dug(building, cell):
					_built_on[cell] = true
			for cell: Vector2i in building.posts + building.gates + building.bulwarks + building.up.keys():
				_built_on[cell] = true
		if sim.map.dark.size() != _seen_dark:  # The neighbors have left their clearing, or hogs have rooted it up.
			_seen_dark = sim.map.dark.size()
			land.show_dark()
		var bare := _built_on.duplicate()
		bare.merge(sim.map.roads)
		forest.refresh(bare)
		land.show_roads()
		_mark_trees(sim, camp_id, is_choosing)
		buildings.show_piles(sim)
		buildings.show_dead(sim)
		buildings.show_wrecks(sim)
		buildings.show_ashes(sim)
	if not eye.is_turning() and eye.toward().distance_to(_seen_side) > 0.1:
		_seen_side = eye.toward()
		people.set_hiders(sim.map.trees, _built_on, _seen_side)
	season.show_state(sim, delta)
	_light_season()
	buildings.show_state(sim)
	yards.show_state(sim)
	journeys.show_state(sim)
	# Visitors come out of the mist only when someone is there to see them.
	people.show_visitors = sim.neighbors.is_about() and Sight.can_see(sim, Vector2i(sim.neighbors.pos.round()))
	people.show_town = Town.stands(sim) and Sight.can_see(sim, sim.map.town)
	boats.show_state(sim, between, delta, speed)  # Before those who sit in it.
	camp.show_state(sim)
	people.tents = camp.tents
	palisade.show_state(sim, delta)
	if _saluted != sim.saluted_on and sim.saluted_on >= 0 and sim.saluted_on == sim.day() and is_node_ready():  # Not for a game that is loaded later on.
		for i in SALUTE if sea.ship.visible else 0:
			battles.salute(0.3 + i * 0.9)
		if sim.ending == Standing.Ending.WON:
			battles.answer(sim, ANSWERS_AFTER)
		people.cheers_until = Time.get_ticks_msec() + CHEERS_FOR
	_saluted = sim.saluted_on
	battles.show_state(sim, between, delta, speed)
	people.is_quiet = is_quiet
	people.look_from(eye)
	people.show_state(sim, between, delta, speed)
	forest.shake(people.struck)
	band.show_state(sim, camp.tents, between, delta, speed)
	is_still = speed == 0.0
	hogs.show_state(sim, delta, speed)
	nine_pins.show_state(sim, buildings, delta, speed)
	rats.show_state(sim, delta, speed)
	birds.show_state(sim, delta, speed)
	critters.show_state(sim, delta, speed)
	wildfowl.show_state(sim, delta, speed)
	sea.show_state(sim)
	var at_sea: Variant = Vector2(sea.ship.position.x, sea.ship.position.z) if sea.ship.visible else null
	fog.show_state(sim, people, at_sea)
	signs.is_quiet = is_quiet
	_hang_signs(sim, camp_id)
	land.ground.set_shader_parameter("grid", (FAINT_GRID if is_quiet else GRID) if show_grid else 0.0)
	_sun.directional_shadow_max_distance = eye.far


## Shows a building as it would stand where the player is pointing, or null for none.
func show_ghost(building: Building, has_drawback := false, is_refused := false) -> void:
	_ghost.visible = building != null
	_pegs.hide()
	if building == null:
		return
	_ghost.mesh = buildings.field_at(building.rect(), 16, building.crop.on_hill) if building.kind == Defs.FIELD else buildings.finished(building.kind)
	_ghost.position = buildings.middle_of(building.rect())
	_ghost.rotation.y = buildings.facing(building)
	_tint.albedo_color = Palette.BAD_GHOST if is_refused else POOR_PLAN_TINT if has_drawback else PLAN_TINT
	for i in _ghost.mesh.get_surface_count():
		_ghost.set_surface_override_material(i, _tint)
	if _ghost.mesh.get_surface_count() > 1:  # Leave out the ground under it. The outline shows that.
		var nothing := _tint.duplicate()
		nothing.albedo_color.a = 0.0
		_ghost.set_surface_override_material(0, nothing)


## A building that is marked out with pegs and waiting for the player's word: what it would
## look like comes and goes. Call each frame.
func show_marked_out(plan: Building, has_drawback: bool, delta: float) -> void:
	if not _pegs.visible:
		show_ghost(plan, has_drawback)
		_pegs.mesh = buildings.pegs(plan.rect())
		_pegs.position = buildings.middle_of(plan.rect())
		_pegs.show()
		_pulse = 0.0
	_pulse += delta
	_tint.albedo_color.a = PLAN_TINT.a * (0.55 + 0.45 * cos(_pulse * TAU / PULSE))


## Once a site is started, and not while it is only marked out, its pegs hang in the air for a moment, are lifted, and are thrown
## at the ground, with dust all round it and a jolt. Then they give way to what is drawn there, which isn't seen until they hit.
func drive_pegs(rect: Rect2i) -> void:
	var driven := MeshInstance3D.new()
	driven.mesh = buildings.pegs(rect)
	add_child(driven)
	buildings.unseen.append(rect)
	var down := buildings.middle_of(rect)
	driven.position = down + Vector3.UP * PEGS_HANG.x
	var fall := driven.create_tween()
	fall.tween_property(driven, "position", down + Vector3.UP * PEGS_LIFT.x, PEGS_LIFT.y).set_delay(PEGS_HANG.y).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	fall.tween_property(driven, "position", down, PEGS_FALL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fall.tween_callback(func() -> void:
		buildings.unseen.erase(rect)
		eye.shake()
		dust.rise(rect, land)
	)
	fall.tween_callback(driven.queue_free).set_delay(PEGS_STAY)


## A picture of a kind of building, for the list of what can be built.
func picture_of(kind: String) -> Texture2D:
	return _pictures[kind].get_texture()


## The same of the sort of place that an expedition goes to.
func picture_of_trip(goal: Expedition.Goal) -> Texture2D:
	return _trips.of(_country, goal, _neighbors_met.call(), self)


# --- What is where -----------------------------------------------------------


## The cell at a point on the screen. It may be off the map.
func cell_at(screen: Vector2) -> Vector2i:
	var from := eye.project_ray_origin(screen)
	var along := eye.project_ray_normal(screen)
	var hit: Variant = land.under(from, along)
	var at: Vector3 = hit if hit != null else from + along * (-from.y / along.y)
	return Vector2i(roundi(at.x), roundi(at.z))


func screen_at(cell: Vector2) -> Vector2:
	return eye.unproject_position(land.place(cell))


func settler_at(sim: Colony, screen: Vector2) -> Settler:
	return people.near(sim, eye, screen, _points(PERSON_REACH))


func are_visitors_at(screen: Vector2) -> bool:
	return people.are_visitors_near(eye, screen, _points(PERSON_REACH * 1.4))


func is_ship_at(screen: Vector2) -> bool:
	var turned := sea.ship.global_transform.affine_inverse()
	var hit: Variant = sea.ship.get_aabb().intersects_ray(
		turned * eye.project_ray_origin(screen), turned.basis * eye.project_ray_normal(screen)
	) if sea.ship.visible else null
	return hit != null


## The building someone means by pointing here, whatever trees are in front of it: the
## one they would see, or else the one whose ground this is.
func building_at(sim: Colony, screen: Vector2) -> Building:
	var found := buildings_at(sim, screen)
	return null if found.is_empty() else found[0]


## All of those there, one behind another, the nearest first.
func buildings_at(sim: Colony, screen: Vector2) -> Array[Building]:
	var from := eye.project_ray_origin(screen)
	var along := eye.project_ray_normal(screen)
	var hits := buildings.hit_by(sim.buildings, from, along)
	var ground: Variant = land.under(from, along)
	var found: Array[Building] = []
	if ground != null:  # Nobody sees what is under the ground.
		hits = hits.filter(func(hit: Dictionary) -> bool: return hit["far"] < from.distance_to(ground))
	for wall in Palisade.standing(sim) if ground != null else []:
		var seen := PalisadeView.seen_at(wall, Vector2(ground.x, ground.z), eye.toward())
		if seen.is_empty():
			continue
		var far: float = from.distance_to(ground) - seen["near"] / cos(deg_to_rad(Eye.PITCH))
		var bulwark := Palisade.bulwark_at(sim, seen["cell"])
		hits.append({"building": bulwark if bulwark != null else wall, "far": far})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["far"] < b["far"])
	for hit in hits:
		found.append(hit["building"])
	var there := sim.building_at(cell_at(screen)) if ground != null else null
	if there != null and there not in found:
		found.append(there)
	return found


## Lays a thick line round the building that is chosen, and has what stands before it fade, trees too.
func choose(sim: Colony, building: Building) -> void:
	var now := [building.id, eye.global_transform, eye.size, sim.revision] if building != null else []
	if now != _chosen_as:
		_chosen_as = now
		_before_it.clear()
		if building != null:
			_before_it = buildings.in_front_of(sim, building, eye)
		forest.part_for(building.rect() if building != null and building.kind not in BuildingsView.FLAT else Rect2i(), eye.toward())
	buildings.choose(building.id if building != null else 0, _before_it)


## The ground that someone may mean by pointing here if they see a palisade there, which stands up
## from it: what they point at, and then what is nearer to them.
func cells_at(screen: Vector2) -> Array[Vector2i]:
	var ground: Variant = land.under(eye.project_ray_origin(screen), eye.project_ray_normal(screen))
	var found: Array[Vector2i] = []
	if ground == null:
		return found
	for i in PalisadeView.STEPS_NEARER + 1:
		var cell := Vector2i((Vector2(ground.x, ground.z) + eye.toward() * i * 0.5).round())
		if not found.has(cell):
			found.append(cell)
	return found


## How many cells there are to so many points on the screen.
func cells_in_points(points: float) -> float:
	return points * eye.size / get_viewport().get_visible_rect().size.y


## A ring round a building, as far as it reaches. Thicker from further off.
func show_reach(middle: Vector2, radius: float) -> void:
	reach.show_ring(middle, radius, maxf(ReachView.WIDE, eye.size * LINE * 1.5))


## Fainter rings, as big, round others of the same kind.
func show_other_reaches(middles: Array[Vector2], radius: float) -> void:
	_show_rings(other_reaches, middles, radius, ReachView.OTHERS)


## The ways to the water, and the cells of them where nobody is on guard.
func show_ways(ways: Array, open: Dictionary) -> void:
	route.show_ways(ways, open, maxf(RouteView.WIDE, eye.size * LINE * 1.5))


## A line round what one building reaches, for good or ill.
func show_reach_of(cells: Dictionary[Vector2i, int], is_harm: bool) -> void:
	lit.show_edge(cells, Palette.BAD if is_harm else Palette.CHOSEN, maxf(0.04, eye.size * LINE * 0.8))


## The squares of a farm that is being placed, over any trees, as dark earth lies under the biggest: green on dark earth, yellow on ordinary ground, and red where nothing grows or something is in the way.
## The shed has the color of the spot.
func show_field(farm: Building, sim: Colony, spot := Palette.GOOD) -> void:
	if farm == null:
		field.visible = false
		return
	var colors: Dictionary[Vector2i, Color] = {}
	var squares := Farms.squares(sim, farm)
	for cell in squares:
		var color: Color = {Farms.Square.NOTHING: Palette.BAD_GROUND, Farms.Square.ORDINARY: Palette.POOR_GROUND, Farms.Square.DARK: Palette.GOOD_GROUND}[squares[cell]]
		colors[cell] = Color(color, 0.4)
	for cell in WorldMap.cells_in(farm.rect()):
		colors[cell] = Color(spot, 0.6)
	field.show_colors(colors, hash(colors), true)


## A square round each thing that a building uses up, such as stumps.
func show_picked(cells: Array[Vector2i]) -> void:
	var there: Dictionary[Vector2i, int] = {}
	for cell in cells:
		there[cell] = 1
	picked.show_edge(there, Outline.GOOD, maxf(0.03, eye.size * LINE * 0.5))


## And round what others like it reach already.
func show_reached(cells: Dictionary[Vector2i, int]) -> void:
	reached.show_edge(cells, Palette.NEWS, maxf(0.04, eye.size * LINE * 0.8))


## Arcs from a building of some kind, or a place for one, to those that it helps, and harms, in red, and to it from those that harm it, by
## what they do. `helped` has how much of its reach the way to each is. The red ones keep to one side of the green.
func show_arcs(rect: Rect2i, kind: String, what: int, helped: Dictionary[int, float], harmed: Array[int], harmed_by: Dictionary[int, Nuisance.Kind]) -> void:
	var here := _heart(rect)
	var good := helped.keys().filter(func(id: int) -> bool: return buildings.drawn.has(id) and id not in harmed)
	var bad := harmed.filter(func(id: int) -> bool: return buildings.drawn.has(id))
	var aside := Vector3.ZERO if good.is_empty() or bad.is_empty() and harmed_by.is_empty() else eye.global_basis.x * ArcsView.APART * Tubes.point(eye)
	var made: Array[Array] = []
	var sources: Dictionary[Vector3, Texture2D] = {}
	for id: int in good:
		made.append([here - aside, _heart_of(id), Palette.within_reach(helped[id])])
		sources[here - aside] = Signs.giving(kind)
	for id: int in bad:
		made.append([here + aside, _heart_of(id), ArcsView.HARMS])
		sources[here + aside] = Signs.harming(Nuisance.FROM[kind])
	for id in harmed_by:
		if buildings.drawn.has(id):
			made.append([_heart_of(id), here + aside, ArcsView.HARMS])
			sources[_heart_of(id)] = Signs.harming(harmed_by[id])
	arcs.show_arcs(made, sources, what, eye, get_process_delta_time())


## Arcs for what one of the buttons shows. Each of `pairs` has the building that gives it, the one that has it, and how much of its reach
## the way is.
func show_arcs_between(pairs: Array, part: int, what: int) -> void:
	var made: Array[Array] = []
	var sources: Dictionary[Vector3, Texture2D] = {}
	for pair: Array in pairs:
		if buildings.drawn.has(pair[0]) and buildings.drawn.has(pair[1]):
			made.append([_heart_of(pair[0]), _heart_of(pair[1]), Palette.within_reach(pair[2])])
			sources[_heart_of(pair[0])] = Signs.giving_part(part as JobRating.Part)
	arcs.show_arcs(made, sources, what, eye, get_process_delta_time())


## Bands from a place to the closest of each of the three, by Part: the building's id, and how much of its reach the way there is.
## The id is 0 if there is none.
func show_bands(rect: Rect2i, to: Dictionary[int, Array]) -> void:
	var wanted: Dictionary[int, Dictionary] = {}
	for part in to:
		if not buildings.drawn.has(to[part][0]):  # There is none, so its stub only points up.
			wanted[part] = {"from": _heart(rect), "to": _heart(rect) + Vector3.UP * 20.0, "pull": 2.0}
		else:
			wanted[part] = {"from": _heart(rect), "to": _heart_of(to[part][0]), "pull": to[part][1]}
	bands.show_bands(wanted, eye, get_process_delta_time())


## The middle of a building, where arrows and bands take hold of it.
func _heart(rect: Rect2i) -> Vector3:
	return buildings.middle_of(rect) + Vector3.UP * HEART


func _heart_of(id: int) -> Vector3:
	return buildings.drawn[id].root.position + Vector3.UP * HEART


## The pictures over a building, or none if `of` is empty. They keep clear of a sign over it.
func show_icons(rect: Rect2i, has: Array[JobRating.Part], of: Array[JobRating.Part], is_under_sign: bool) -> void:
	icons.show_icons(eye, buildings.middle_of(rect) + Vector3.UP * (2.3 if is_under_sign else 1.7), has, of)


## Rings round the wells, for what has to stand near one.
func show_wells(middles: Array[Vector2], radius: float) -> void:
	_show_rings(well_reaches, middles, radius, ReachView.OTHERS)


## Rings round where there are cooks, for choosing a place for anything else.
func show_food(middles: Array[Vector2], radius: float) -> void:
	_show_rings(food_reaches, middles, radius, ReachView.OTHERS)


func _show_rings(rings: Array[ReachView], middles: Array[Vector2], radius: float, color: Color) -> void:
	while rings.size() < middles.size():
		var ring := ReachView.new()
		add_child(ring)
		ring.setup(land)
		ring.color = color
		rings.append(ring)
	for i in rings.size():
		if i < middles.size():
			rings[i].show_ring(middles[i], radius, maxf(ReachView.WIDE, eye.size * LINE))
		else:
			rings[i].hide_ring()


func outline(which: Outline, rect: Rect2i, color: Color) -> void:
	which.show_area(rect, color, maxf(0.012, eye.size * LINE))


func outline_cells(which: Outline, cells: Array[Vector2i], color: Color) -> void:
	which.show_cells(cells, color, maxf(0.012, eye.size * LINE))


## A distance in cells as points on the screen.
func _points(cells: float) -> float:
	return cells * get_viewport().get_visible_rect().size.y / eye.size


# --- Showing it --------------------------------------------------------------


func _mark_trees(sim: Colony, camp_id: int, is_choosing: bool) -> void:
	var marked: Dictionary[Vector2i, float] = {}
	var others := ForestView.CLAIMED if camp_id == 0 else ForestView.TAKEN
	if sim.picks_work and camp_id > 0:  # Those that its people are cutting now, or are on their way to.
		for settler in sim.settlers:
			if settler.site == camp_id and settler.task == Settler.Task.CHOP:
				marked[settler.target] = 1.0
	for cell in sim.map.marked:
		if is_choosing or sim.map.marked[cell] == camp_id:
			marked[cell] = 1.0 if sim.map.marked[cell] == camp_id else others
	forest.mark(marked)


## The building whose sign, at the edge of the screen, is here, or 0.
func sign_clicked(screen: Vector2) -> int:
	return signs.clicked(screen).get_slice(" ", 1).to_int()


## What the buildings ask for. See Asks.all(). Working it out takes long in a big
## town, so while time passes it is only done a few times a second.
func _find_asked(sim: Colony) -> void:
	var now := Vector2i(sim.tick_count, sim.revision)
	var is_same_tick := now.x == _asked_as_of.x and now.y != _asked_as_of.y
	if not is_same_tick and Time.get_ticks_msec() - _asked_at < ASKS_EVERY and watered == _asked_watered:
		return
	_asked_as_of = now
	_asked_at = Time.get_ticks_msec()
	_asked_watered = watered.duplicate()
	_asked = Asks.all(sim, watered)


## Red ones first, then yellow, and then what is only an offer.
static func _matters(kind: Signs.Kind) -> int:
	return 2 if kind == Signs.Kind.UPGRADE else 1 if kind in Signs.WASTEFUL else 0


func _hang_signs(sim: Colony, camp_id: int) -> void:
	sim.at_a_glance(func() -> void: _find_asked(sim))
	var hands: Dictionary[int, Array] = {}  # Those of each building, the red ones on top.
	for each: Array in _asked:
		hands.get_or_add(each[1].id, []).append(each)
	for id in hands:
		var hand: Array = hands[id]
		hand.sort_custom(func(a: Array, b: Array) -> bool: return [_matters(a[0]), a[0]] < [_matters(b[0]), b[0]])
		var spread := move_toward(_spread.get(id, 0.0), float(id == hovered), get_process_delta_time() * SPREADS)
		_spread[id] = spread
	for each: Array in _asked:
		var building: Building = each[1]
		var over := buildings.middle_of(building.rect()) + Vector3.UP * 1.35
		if each[0] == Signs.Kind.NEEDS_MENDING and building.kind == Defs.PALISADE and not building.up.is_empty():
			over = land.place(Vector2(building.up.keys()[building.up.size() / 2])) + Vector3.UP * WALL_SIGN
		var hand: Array = hands[building.id]
		signs.hang("%s %d" % [Asks.NAMES[each[0]], building.id], each[0], eye, over, 1.0, each[0] != Signs.Kind.UPGRADE, each[2], hand.find(each), hand.size(), ease(_spread[building.id], 0.4))  # Those that can wait don't crowd the edge of the screen.
	for cell in forest.marked:
		signs.hang("mark %d %d" % [cell.x, cell.y], Signs.Kind.MARK, eye, forest.top_of(cell), forest.marked[cell])
	for spot in sim.map.fields:
		if sim.map.told.has(spot) or (show_earth and sim.map.dark.has(spot) and sim.map.is_explored(spot)):
			signs.hang("earth %d %d" % [spot.x, spot.y], Signs.Kind.DARK_EARTH, eye, land.place(Vector2(spot)) + Vector3.UP * 0.9)
	if show_spring and sim.map.is_explored(sim.map.spring):
		signs.hang("spring", Signs.Kind.SPRING, eye, land.place(Vector2(sim.map.spring)) + Vector3.UP * 0.9)
	for spot in sim.map.greens:
		if sim.map.told.has(spot) or (show_greens and sim.map.is_explored(spot)):
			signs.hang("green %d %d" % [spot.x, spot.y], Signs.Kind.SPRING, eye, land.place(Vector2(spot)) + Vector3.UP * 0.9)
	for i in wall_sides.size():
		var kind := Signs.Kind.PROTECTED if wall_sides[i]["covered"] else Signs.Kind.UNPROTECTED
		var over: Vector3 = land.place(wall_sides[i]["middle"]) + Vector3.UP * WALL_SIGN
		signs.hang("wall_%s %d" % ["safe" if wall_sides[i]["covered"] else "bare", i], kind, eye, over)
	for id in guarded if not sim.picks_work else []:
		var store := sim.building_by_id(id)
		if store != null:
			signs.hang("guarded %d" % id, Signs.Kind.GUARDED, eye, buildings.middle_of(store.rect()) + Vector3.UP * 1.6)
	for id in gaps:
		var place := sim.building_by_id(id)
		if place != null:
			signs.hang("gap %d %d" % [gap_part, id], Signs.LACKS[gap_part], eye, buildings.middle_of(place.rect()) + Vector3.UP * 1.6)
	var above: Dictionary[int, int] = {}  # More than one of them over the same place.
	for source in sick_from:
		var id: int = source["place"]
		var at: Array[Vector3] = []
		if id != 0:
			at.append(buildings.middle_of(sim.building_by_id(id).rect()))
		elif source["of"] == Settler.Cause.BODIES:
			for body in sim.bodies:
				at.append(land.place(Vector2(Burial.where(sim, body))))
		elif not camp.tents.is_empty():
			at.append(land.place(Vector2(camp.tents.keys()[0])))
		for i in at.size():
			signs.hang("sick %d %d %d" % [id, source["of"], i], Signs.SICKENS[source["group"]], eye, at[i] + Vector3.UP * (1.6 + 1.5 * above.get(id, 0)), 1.0, false, source["count"])
		above[id] = above.get(id, 0) + 1
	for id in watered if not sim.picks_work else []:
		var place := sim.building_by_id(id)
		if place != null:
			signs.hang("watered %d" % id, Signs.Kind.WATERED, eye, buildings.middle_of(place.rect()) + Vector3.UP * 1.6)
	if show_fishing:
		for cell in sim.map.fish:
			if Fishing.knows_fish(sim, cell):
				signs.hang("fish %d %d" % [cell.x, cell.y], Signs.Kind.FISH, eye, sea.shoals[cell].position + Vector3.UP * 0.7)
	for party in sim.parties:
		var group := sim.workers_at(party.site())
		if party.is_out() and not group.is_empty():
			signs.hang("party %d" % party.goal, Signs.Kind.PARTY, eye, people.middle_of(group[0]) + Vector3.UP * 0.5)
	if people.show_visitors and sim.neighbors.visit in [Neighbors.Visit.COMING, Neighbors.Visit.HERE]:
		signs.hang("trade", Signs.Kind.TRADE, eye, people.visitors[0].root.position + Vector3.UP * 1.2)
	if sim.settler_by_id(pointed_at) != null:
		signs.hang("pointer", Signs.Kind.POINTER, eye, people.middle_of(pointed_at) + Vector3.UP * 0.5)
	for id in on_rounds:
		if sim.settler_by_id(id) != null and people.middle_of(id) != Vector3.ZERO:
			signs.hang("rounds %d" % id, Signs.Kind.POINTER, eye, people.middle_of(id) + Vector3.UP * 0.5, 1.0, true)
	signs.finish()
	hearts.show_state(sim, eye, buildings, get_process_delta_time())
	grumbles.show_state(sim, eye, people, get_process_delta_time(), is_quiet, is_still)
	bars.show_state(sim, eye, func(building: Building) -> Vector3: return buildings.middle_of(building.rect()) + Vector3.UP * 1.35, is_quiet)


func _light() -> void:
	_sun.rotation_degrees = Vector3(-38, -72, 0)
	_sun.light_color = Color(1.0, 0.93, 0.80)
	_sun.light_energy = 1.85
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.2
	_sun.shadow_opacity = 0.80
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 0.5
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)
	var around := WorldEnvironment.new()
	around.environment = _air(Color(0.035, 0.05, 0.06))
	add_child(around)


## The sun is paler and weaker in winter. Snow throws so much of it back that it needs less.
func _light_season() -> void:
	_sun.light_color = Color(1.0, 0.93, 0.80).lerp(Color(0.96, 0.95, 0.93), season.faded * 0.7)
	_sun.light_energy = 1.85 - 0.20 * season.faded - 0.25 * season.snow


func _air(background: Color) -> Environment:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = background
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.66, 0.74, 0.84)
	air.ambient_light_energy = 0.60
	air.adjustment_enabled = true
	air.adjustment_contrast = 1.10
	air.adjustment_saturation = 1.12
	return air


## Each has a small world of its own, drawn once.
func _take_picture(kind: String) -> SubViewport:
	var studio := SubViewport.new()
	studio.size = PICTURE
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(studio)
	var model := MeshInstance3D.new()
	model.mesh = buildings.finished(kind)
	studio.add_child(model)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = _sun.rotation_degrees
	lamp.light_color = _sun.light_color
	lamp.light_energy = _sun.light_energy
	studio.add_child(lamp)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = _air(Color.BLACK)
	var box := model.get_aabb()
	camera.size = maxf(box.size.length() * 0.80, 2.2)
	camera.basis = Basis.from_euler(Vector3(deg_to_rad(-Eye.PITCH), deg_to_rad(45.0), 0.0))
	camera.position = box.get_center() + camera.basis.z * 20.0
	studio.add_child(camera)
	return studio


func _noise_picture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	var picture := noise.get_seamless_image(512, 512)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)
