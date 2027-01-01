extends Node3D
## Everyone in the colony, and any visitors, each with a skeleton. Settlers share one
## body, visitors another, and all of them one set of movements. What they wear and
## carry is put on it.

const Needs := preload("res://scripts/sim/needs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Children := preload("res://scripts/sim/children.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")
const NinePinsView := preload("res://scripts/view/map/nine_pins_view.gd")
const BoatsView := preload("res://scripts/view/map/boats_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const HiddenLook := preload("res://scripts/view/map/hidden_look.gd")
const Households := preload("res://scripts/sim/households.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const MessView := preload("res://scripts/view/map/mess_view.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Pace := preload("res://scripts/view/pace.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WarModels := preload("res://scripts/view/map/war_models.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const HIDDEN := Color(0.98, 0.90, 0.62, 0.9)  ## The line round anyone behind a tree or a building.
const HIDES := 5.0  ## Cells behind something that it can hide someone.
const TALL := 0.74  ## In tiles. The body below is made one unit tall.
const BLEND := 0.18  ## Seconds to go from one movement to another.
const TURNS := 9.0  ## How quickly they face a new way.
const AT_THE_WALL := 0.3  ## How near builders stand to what they are building, from the middle of their cell.
const DIAGONAL: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
const MARGIN := 3.0  ## Cells past the edge of the screen, for shadows and those who stand tall.
const SHOVED := Vector2(0.5, 4.0)  ## Cells in one tick, from and to, that are somebody made to step out of the way of a new post.
const STEPS_ASIDE := 5.0  ## How quickly someone moves within their cell,
const STEPS_UP := 2.0  ## and up onto the ledge of a wall.
const STROLL := 0.8  ## Tiles a second, for people in the neighbors' town.
const TOWNSPEOPLE := 16
const SICK_RATE := 0.4  ## How fast the sick go about their work.
const STRIDES := 1.55  ## Steps of the walk for each tile, so feet don't slide.

const SKIN := Color(0.62, 0.37, 0.235)
const LINEN := Color(0.74, 0.69, 0.58)
const BREECHES := Color(0.125, 0.10, 0.078)
const HOSE := Color(0.34, 0.31, 0.255)
const LEATHER := Color(0.055, 0.038, 0.026)
const FELT := Color(0.040, 0.033, 0.030)
const IRON := Color(0.30, 0.31, 0.33)
const IDLE := [
	Color(0.225, 0.155, 0.085), Color(0.160, 0.115, 0.075), Color(0.255, 0.205, 0.135), Color(0.150, 0.130, 0.110),
	Color(0.195, 0.095, 0.050), Color(0.300, 0.250, 0.175), Color(0.095, 0.105, 0.115),
]
## What people wear for each kind of work.
const CLOTHES := {
	Defs.Job.NONE: Color(0.46, 0.265, 0.060), Defs.Job.MOVE: Color(0.46, 0.265, 0.060),
	Defs.Job.FELL: Color(0.33, 0.062, 0.040), Defs.Job.COOK: Color(0.70, 0.67, 0.60),
	Defs.Job.FISH: Color(0.060, 0.165, 0.250), Defs.Job.FARM: Color(0.215, 0.110, 0.200),
	Defs.Job.BURY: Color(0.035, 0.032, 0.03),  # Mourning black.
	Defs.Job.HUNT: Color(0.085, 0.12, 0.035),  # Green, for the woods.
	Defs.Job.SMOKE: Color(0.21, 0.175, 0.145),  # Sooty.
	Defs.Job.TAR: Color(0.10, 0.085, 0.075),  # Black with it.
	Defs.Job.COOPER: Color(0.29, 0.155, 0.070),  # A leather apron.
	Defs.Job.DIG: Color(0.33, 0.23, 0.10),  # Mud.
	Defs.Job.SPLIT: Color(0.40, 0.30, 0.16), Defs.Job.BOARD: Color(0.46, 0.265, 0.060),
	Defs.Job.PATROL: Color(0.30, 0.035, 0.025),  # A soldier's red.
	Defs.Job.SERVE: Color(0.055, 0.050, 0.055),  # A black gown.
	Defs.Job.BREW: Color(0.52, 0.44, 0.30),  # An apron.
	Defs.Job.MEND: Color(0.36, 0.215, 0.095),
	Defs.Job.NURSE: Color(0.62, 0.60, 0.55),  # White linen.
	Defs.Job.HERD: Color(0.27, 0.19, 0.12), Defs.Job.TEND: Color(0.20, 0.24, 0.12),
	Defs.Job.GUARD: Color(0.10, 0.135, 0.21), Defs.Job.PINS: Color(0.30, 0.19, 0.08),
	Defs.Job.WATER: Color(0.13, 0.20, 0.24),
}
const SICK := Color(0.55, 0.55, 0.42)
const BANDIT := Color(0.02, 0.02, 0.025)  ## Black, as a thief in a story.
const VISITOR_SKIN := Color(0.40, 0.205, 0.110)
const DEERSKIN := Color(0.42, 0.275, 0.150)
const WAR_PAINT := Color(0.36, 0.045, 0.025)
const HAIR := Color(0.018, 0.014, 0.012)
## Where a thief is held at a watch house, from its middle, and on which side: on the
## bench with their feet in the stocks, or tied to the whipping post. See _watch_house().
const STOCKS := Vector2(-0.05, 0.66)
const POST := Vector2(0.62, 0.64)
const RETCHES_EVERY := 200  ## Ticks from one time that someone sick is sick to the next,
const TODDLES := 40  ## Days old, before a child is seen out of doors.
const PLAYS := 6.0  ## Seconds that one goes from one end of the garden to the other, with a rest,
const RUNS := 0.55  ## and the part of that spent running.
const RETCHES_FOR := 24  ## and how long it takes.
const PARTY: Array[Vector2] = [Vector2(0, 0), Vector2(-0.62, 0.30), Vector2(0.35, 0.62)]  ## How visitors stand.
## What people do with their hands at each task, and what they hold.
const WORK := {
	Settler.Task.CHOP: ["chop", "axe"], Settler.Task.BUILD: ["hammer", "hammer"], Settler.Task.COOK: ["stir", ""],
	Settler.Task.FISH: ["fish", "rod"], Settler.Task.FARM: ["hoe", "hoe"], Settler.Task.BURY: ["hoe", "hoe"],
	Settler.Task.HUNT: ["stand", "musket"], Settler.Task.PATROL: ["stand", "musket"], Settler.Task.HERD: ["stand", ""], Settler.Task.TEND: ["hoe", "hoe"],
	Settler.Task.SMOKE: ["stir", ""], Settler.Task.BREW: ["stir", ""], Settler.Task.TAR: ["stir", ""], Settler.Task.GRUB: ["hoe", "hoe"], Settler.Task.ROAD: ["hoe", "hoe"], Settler.Task.COOPER: ["hammer", "hammer"], Settler.Task.DIG: ["hoe", "hoe"],
	Settler.Task.SPLIT: ["hammer", "hammer"], Settler.Task.GUARD: ["stand", "musket"], Settler.Task.DRILL: ["stand", "musket"], Settler.Task.MEND: ["hammer", "hammer"],
}

## Each bone, what it hangs from and where it is when standing. Left is +X, and
## they face +Z.
const BONES := {
	"Hips": ["", Vector3(0, 0.50, 0)],
	"Spine": ["Hips", Vector3(0, 0.56, 0)],
	"Head": ["Spine", Vector3(0, 0.815, 0)],
	"ArmL": ["Spine", Vector3(0.140, 0.765, 0)],
	"ForeL": ["ArmL", Vector3(0.160, 0.620, 0)],
	"ArmR": ["Spine", Vector3(-0.140, 0.765, 0)],
	"ForeR": ["ArmR", Vector3(-0.160, 0.620, 0)],
	"LegL": ["Hips", Vector3(0.062, 0.49, 0)],
	"ShinL": ["LegL", Vector3(0.066, 0.265, 0)],
	"LegR": ["Hips", Vector3(-0.062, 0.49, 0)],
	"ShinR": ["LegR", Vector3(-0.066, 0.265, 0)],
}


## One person as drawn.
class Figure:
	var root := Node3D.new()
	var skeleton := Skeleton3D.new()
	var body := MeshInstance3D.new()
	var player := AnimationPlayer.new()
	var tools: Dictionary[String, Node3D] = {}
	var worn: Dictionary[String, Node3D] = {}  ## Armor, and shields. See give().
	var lift := 0.0  ## How far off the ground they stand.
	var load: MeshInstance3D
	var cart: MeshInstance3D  ## Behind those from a camp that has them, and what is in it. Only made when it is wanted.
	var cartload: MeshInstance3D
	var pack: MeshInstance3D  ## On the backs of explorers.
	var muffler: MeshInstance3D  ## Over the faces of those who bury the dead.
	var mask: MeshInstance3D  ## Over the eyes of a thief, for a while.
	var cloth := StandardMaterial3D.new()
	var before := Vector2.ZERO
	var good := -1
	var aside := Vector2.ZERO  ## How far from the middle of their cell they are drawn.
	var looked_from := Vector2i.MAX  ## Where they were when it was last worked out what hides them.


## Someone in the neighbors' town. They are only for show, and the sim knows nothing of
## them.
class Townsperson:
	var figure: Figure
	var at := Vector2.ZERO
	var to := Vector2.ZERO
	var wait := 0.0  ## Seconds of standing about left.
	var is_loaded := false


var tents: Dictionary[Vector2i, Array] = {}  ## Who sleeps in each, by its cell.
var boats: BoatsView  ## For those who are out in one.
var battles: Object  ## How those who fight or stand guard are drawn: battle_view.gd.
var mess := MessView.new()  ## What the sick bring up.
var _retched: Dictionary[int, int] = {}  ## Which time it last was, by who.
var _land: LandView
var _builders: Dictionary[Vector2i, Array] = {}  ## Those at work on a building, by the cell they stand in.
var _keepers: Dictionary[int, int] = {}  ## Who keeps house. See Households.keepers().
var settler_body := ArrayMesh.new()
var _loads: Dictionary[int, ArrayMesh] = {}
var _cart := ArrayMesh.new()
var _cartload := ArrayMesh.new()
var _pack := ArrayMesh.new()
var _muffler := ArrayMesh.new()
var _mask := ArrayMesh.new()
var _woman_body := ArrayMesh.new()
var _visitor_body := ArrayMesh.new()
var armed_body := ArrayMesh.new()  ## The same, for those who come armed. See band_view.gd.
var _tools: Dictionary[String, ArrayMesh] = {}
var _gear: Dictionary[String, ArrayMesh] = {}  ## The same for war, which few people need.
var _moves := AnimationLibrary.new()
var _children: Dictionary[int, Figure] = {}  ## By their own ids. See children.gd.
var _play_time := 0.0
var _figures: Dictionary[int, Figure] = {}
var _eye := Transform3D()  ## From the world to the camera, and how much of it can be seen, from the middle.
var _in_view := Vector2.INF
var cheers_until := 0  ## In milliseconds, when there is something to cheer.
var is_quiet := false  ## Whether to leave out the lines round those behind trees.
var _hidden := HiddenLook.over(HiddenLook.PERSON, HIDDEN)
var _in_the_open := HiddenLook.mask(HiddenLook.PERSON)
var _hiders: Array[Dictionary] = []  ## By cell: what can stand in front of someone.
var _toward := Vector2.ZERO  ## The way along the ground to the camera.
var visitors: Array[Figure] = []
var others: Array[Figure] = []  ## Whoever else came with them, which band_view.gd sees to.
var show_visitors := false  ## Whether anyone can see them.
var show_town := false  ## The same of the people in the neighbors' town.
var townspeople: Array[Townsperson] = []
var _town_spots: Array[Vector2] = []  ## Doorways, and places round the fire.


func setup(land: LandView) -> void:
	_land = land
	mess.setup(land)
	add_child(mess)
	_make_body(settler_body, false)
	_make_body(_woman_body, true)
	_make_visitor_body(_visitor_body, false)
	_make_visitor_body(armed_body, true)
	_make_tools()
	_gear = WarModels.gear(painted())
	_make_moves()


func remember_positions(sim: Colony) -> void:
	for settler in sim.settlers:
		if _figures.has(settler.id):
			_figures[settler.id].before = settler.pos
	for figure in visitors:
		figure.before = sim.neighbors.pos


## Call when trees or buildings have changed, or the camera has turned.
func set_hiders(trees: Dictionary, built_on: Dictionary, toward: Vector2) -> void:
	_hiders = [trees, built_on]
	_toward = toward
	var everyone: Array[Figure] = _figures.values() + visitors + others
	for person in townspeople:
		everyone.append(person.figure)
	for figure in everyone:
		figure.looked_from = Vector2i.MAX


## Gives someone an outline if there may be something in front of them. It only shows
## where there is.
func look_for_hiders(figure: Figure) -> void:
	var at := Vector2(figure.root.position.x, figure.root.position.z)
	var spot := Vector2i((at * 2.0).round())
	if spot == figure.looked_from:
		return
	figure.looked_from = spot
	figure.body.material_overlay = _hidden if not is_quiet and _may_be_hidden(at) else _in_the_open


func _may_be_hidden(at: Vector2) -> bool:
	var far := 0.5
	while far <= HIDES:
		for aside: float in [-0.8, 0.0, 0.8]:
			var cell := Vector2i((at + _toward * far + _toward.orthogonal() * aside).round())
			for hiders in _hiders:
				if hiders.has(cell):
					return true
		far += 0.7
	return false


## Nobody has to be posed whom the camera can't see.
func look_from(eye: Camera3D) -> void:
	var screen := eye.get_viewport().get_visible_rect().size
	_eye = eye.global_transform.affine_inverse()
	_in_view = Vector2(eye.size * screen.x / maxf(1.0, screen.y), eye.size) / 2.0 + Vector2.ONE * MARGIN


func _is_seen(at: Vector3) -> bool:
	var there := _eye * at
	return absf(there.x) <= _in_view.x and absf(there.y) <= _in_view.y


## `between` is how far it is from the last tick to the next. `speed` is that of the
## game.
func show_state(sim: Colony, between: float, delta: float, speed: float) -> void:
	struck.clear()
	var there: Dictionary[int, bool] = {}
	_find_builders(sim)
	mess.show_state(sim.tick_count)
	_keepers = Households.keepers(sim)
	for settler in sim.settlers:
		there[settler.id] = true
		if not _figures.has(settler.id):
			_figures[settler.id] = new_figure(settler.id, _woman_body if settler.is_woman else settler_body)
			_figures[settler.id].before = settler.pos
		_show(sim, settler, _figures[settler.id], between, delta, speed)
		look_for_hiders(_figures[settler.id])
	for id: int in _figures.keys():
		if not there.has(id):
			_figures[id].root.queue_free()
			_figures.erase(id)
	_show_children(sim, delta, speed)
	_show_visitors(sim.neighbors, between, delta, speed)
	_show_town(delta, speed)


## Where someone is on the map, as drawn.
func place_of(settler: Settler) -> Vector2:
	if not _figures.has(settler.id):
		return settler.pos
	var at := _figures[settler.id].root.position
	return Vector2(at.x, at.z)


func count() -> int:
	return _figures.size()


func is_drawn(id: int) -> bool:
	return _figures.has(id)


func figure_of(id: int) -> Figure:
	return _figures[id]


## Something for war, which is only made for those who need it.
func give(figure: Figure, thing: String) -> Node3D:
	var place: Array = {"morion": ["Head", Vector3.ZERO], "corselet": ["Spine", Vector3.ZERO], "shield": ["ArmL", Vector3(0.075, -0.10, 0.075)]}.get(thing, [])
	if place.is_empty():
		if not figure.tools.has(thing):
			figure.tools[thing] = _hold(figure.skeleton, _gear[thing], "ForeR", Vector3(-0.005, -0.155, 0.02))
		return figure.tools[thing]
	if not figure.worn.has(thing):
		figure.worn[thing] = _hold(figure.skeleton, _gear[thing], place[0], place[1])
	return figure.worn[thing]


## Puts one thing in someone's hand, or nothing if it is "".
func hold(figure: Figure, tool: String) -> void:
	if tool != "" and not figure.tools.has(tool):
		give(figure, tool)
	for each in figure.tools:
		figure.tools[each].visible = each == tool


## The cart that someone pulls, or has beside them at a tree.
func _draw_cart(figure: Figure, is_there: bool, is_full: bool) -> void:
	if figure.cart == null:
		if not is_there:
			return
		figure.cart = MeshInstance3D.new()
		figure.cart.mesh = _cart
		figure.root.add_child(figure.cart)
		figure.cartload = MeshInstance3D.new()
		figure.cartload.mesh = _cartload
		figure.cart.add_child(figure.cartload)
	figure.cart.visible = is_there
	figure.cartload.visible = is_full
	if is_there and is_full:
		figure.load.visible = false
	elif not is_there:
		figure.load.visible = figure.good > B.Good.NONE


## What someone has in their arms.
func burden(figure: Figure, good: int) -> void:
	if figure.good != good:
		figure.good = good
		figure.load.visible = good != B.Good.NONE
		if good != B.Good.NONE:
			figure.load.mesh = _loads[good]


## Whoever is closest to a place on the screen, or null.
func near(sim: Colony, camera: Camera3D, at: Vector2, reach: float) -> Settler:
	var best: Settler = null
	for settler in sim.settlers:
		if not _figures.has(settler.id) or not _figures[settler.id].root.visible:
			continue
		var gap := at.distance_to(camera.unproject_position(middle_of(settler.id)))
		if gap < reach:
			best = settler
			reach = gap
	return best


func middle_of(id: int) -> Vector3:
	return _figures[id].root.position + Vector3.UP * TALL * 0.55 if _figures.has(id) else Vector3.ZERO


## Whether the visitors are at this point on the screen.
func are_visitors_near(camera: Camera3D, at: Vector2, reach: float) -> bool:
	return (visitors + others).any(func(figure: Figure) -> bool:
		var middle := figure.root.position + Vector3.UP * TALL * 0.55
		return figure.root.visible and at.distance_to(camera.unproject_position(middle)) < reach
	)


func _show(sim: Colony, settler: Settler, figure: Figure, between: float, delta: float, speed: float) -> void:
	# The idle are in their tent or bunkhouse, but for a few whose trouble should be seen.
	var in_despair := settler.morale < B.DESERTS_BELOW and settler.sick == 0
	figure.root.visible = in_despair or sim.tick_count < settler.bandit_until or _keepers.has(settler.id) or not Camp.is_inside(sim, settler, tents)
	if Needs.is_indoors(sim, settler) or Needs.works_inside(sim, settler) or BoatsView.is_out_of_sight(sim, settler) or battles != null and battles.is_hidden(sim, settler):
		figure.root.visible = false
	var is_retching := retches(sim, settler) and figure.root.visible
	if retches(sim, settler) and not is_retching and settler.path.is_empty() and settler.meal == 0 and not Needs.is_indoors(sim, settler) and not Needs.works_inside(sim, settler) and (battles == null or not battles.is_hidden(sim, settler)) and not BoatsView.is_out_of_sight(sim, settler):
		is_retching = true  # They come out of their tent or bunkhouse for it.
		figure.root.visible = true
	var shoved := settler.pos - figure.before
	if shoved.length() > SHOVED.x and shoved.length() < SHOVED.y:  # They step there, and aren't there at once.
		figure.aside -= shoved
		figure.before = settler.pos
	var at := figure.before.lerp(settler.pos, between)
	var line := _builders.get(settler.cell(), []) as Array
	var aside := Vector2(settler.id * 7 % 15 - 7, settler.id * 5 % 13 - 6) * 0.018  # So that a crowd doesn't stack up.
	var way := settler.pos - figure.before
	var is_walking := way.length() > 0.001 and speed > 0.0
	var stance: Dictionary = battles.stance(sim, settler, is_walking) if battles != null else {}
	var site_ahead := Vector2.ZERO
	if line.has(settler.id):
		site_ahead = _toward_site(sim, settler)
		var along := (line.find(settler.id) + 0.5) / line.size() - 0.5
		aside = site_ahead * AT_THE_WALL + site_ahead.orthogonal() * along
	elif (in_despair or is_retching) and tents.has(settler.cell()):
		aside += Vector2(0.55, 0.45)  # In front of their tent, not in it.
	aside = stance.get("aside", aside)
	figure.aside = figure.aside.lerp(aside, clampf(delta * maxf(speed, 1.0) * STEPS_ASIDE, 0.0, 1.0))
	at += figure.aside
	figure.lift = move_toward(figure.lift, stance.get("lift", 0.0), delta * maxf(speed, 1.0) * STEPS_UP)
	figure.root.position = _land.place(at) + Vector3.UP * figure.lift
	var facing := figure.root.rotation.y
	if is_walking:
		facing = atan2(way.x, way.y)
	elif stance.get("face", Vector2.ZERO) != Vector2.ZERO:
		facing = atan2(stance["face"].x, stance["face"].y)
	elif settler.is_working() or settler.meal > 0:
		var place := sim.building_by_id(settler.to_id)
		var middle := Vector2(settler.target)
		if settler.task not in [Settler.Task.CHOP, Settler.Task.GRUB] and place != null:
			middle = place.middle()
		facing = atan2(middle.x - at.x, middle.y - at.y)
		if site_ahead != Vector2.ZERO:
			facing = atan2(site_ahead.x, site_ahead.y)
	figure.root.rotation.y = lerp_angle(figure.root.rotation.y, facing, clampf(delta * TURNS * maxf(speed, 1.0), 0.0, 1.0))

	var seat: Variant = boats.seat_of(sim, settler) if boats != null else null
	if seat != null:
		figure.root.position = seat
		figure.root.rotation.y = boats.facing()
		is_walking = false
	var is_shown := figure.root.visible and _is_seen(figure.root.position)
	if figure.player.active != is_shown:
		figure.player.active = is_shown
	if not is_shown:
		return

	var is_loaded := settler.carrying != B.Good.NONE
	var has_cart := settler.task in [Settler.Task.CHOP, Settler.Task.HAUL, Settler.Task.GRUB] and Carts.has_one(sim, settler)
	var move := "stand"
	var tool := ""
	var rate := 0.8 + settler.id % 7 * 0.07
	if seat != null:
		move = "sit"
	elif is_retching and not is_walking and settler.meal == 0:
		move = "retch"
		rate = 1.0
		_leave_mess(sim, settler, figure)
	elif settler.sick > 0 and not is_walking and settler.meal == 0 and not settler.is_working():
		move = "lie"
	elif is_walking:
		move = "carry" if is_loaded and not has_cart else "walk"
		rate = way.length() * Pace.ticks_per_second() * STRIDES * speed
	elif settler.meal > 0:
		move = "eat"
	elif settler.is_working():
		move = WORK[settler.task][0]
		tool = WORK[settler.task][1]
		if settler.sick > 0:
			rate *= SICK_RATE
	elif settler.task == Settler.Task.VISIT:  # On the logs under the sail, or outside a public house.
		var place := sim.building_by_id(settler.to_id)
		var is_drinking := place != null and place.kind == Defs.PUBLIC_HOUSE and settler.id % 3 != 0
		move = "eat" if is_drinking else "sit"
		if NinePins.is_one(place):
			var court := place.turned_round(Vector2.RIGHT)  # Along the alley.
			var across := place.turned_round(Vector2.DOWN)
			var row := (Vector2(settler.cell()) - place.middle()).dot(across)
			var look := court * 1.2 - across * signf(row)
			if NinePinsView.bowler(sim, place) == settler:
				figure.root.position = _land.place(place.middle() + place.turned_round(NinePins.BOWLER))
				look = court
				move = "bowl"
			elif row < 0.0:
				figure.root.position += Vector3(-across.x, 0.0, -across.y) * 0.12 + Vector3.UP * 0.22  # Up on the benches.
			else:
				move = "cheer" if NinePins.is_match(sim) and settler.id % 3 == 0 else "stand"
			figure.root.rotation.y = atan2(look.x, look.y)
	elif Discipline.in_stocks(settler):
		var house := sim.building_by_id(settler.to_id)
		var at_post := settler.id % 2 == 1
		figure.root.position = _land.place(house.middle() + house.turned_round(POST if at_post else STOCKS))
		figure.root.rotation.y = house.facing * PI / 2.0  # Facing out from the house, as they are.
		move = "post" if at_post else "stocks"
	elif settler.task in [Settler.Task.NONE, Settler.Task.WANDER] and (settler.site == 0 or settler.refuses) and not sim.map.is_water(settler.cell()):
		# The idle sit about, all but a few; those in despair sit with their heads in their hands.
		if settler.refuses or settler.morale < B.DESERTS_BELOW:
			move = "slump"
		elif _keepers.has(settler.id):
			move = "sweep"
			tool = "broom"
		elif settler.id % 4 != 0:
			move = "sit"
	var site := sim.building_by_id(settler.site)
	var job := site.job() if site != null else Defs.Job.NONE
	if tool == "" and site != null and settler.tool in [B.Good.AXE, B.Good.MUSKET] and not is_loaded:  # They keep it by them.
		tool = "axe" if settler.tool == B.Good.AXE else "musket"
	if settler.site < 0 and Exploring.holds_the_flag(sim, settler):
		tool = "flag"
	if stance.has("move") and seat == null:
		move = stance["move"]
		tool = stance["tool"]
		rate = stance["rate"] if stance["rate"] > 0.0 else -stance["rate"] * way.length() * Pace.ticks_per_second() * STRIDES * speed
	for armor: String in ["morion", "corselet"]:
		if stance.get("armed", false) or figure.worn.has(armor):
			give(figure, armor).visible = stance.get("armed", false)
	if move in ["stand", "sit", "build"] and Time.get_ticks_msec() < cheers_until and settler.sick == 0 and seat == null:
		move = "cheer"
		tool = ""
	move(figure, move, rate if speed > 0.0 else 0.0)
	if move == "chop" and settler.task == Settler.Task.CHOP and settler.path.is_empty() and figure.player.current_animation == "chop":
		var since := fposmod(figure.player.current_animation_position - STRIKES_AT, figure.player.current_animation_length)
		struck[settler.target] = struck.get(settler.target, 0.0) + LEANS * exp(-since * 7.0) * sin(since * 34.0)

	var color: Color = IDLE[settler.id % IDLE.size()]
	if sim.tick_count < settler.bandit_until:
		color = BANDIT
	elif settler.sick > 0:
		color = SICK
	elif site != null:
		color = CLOTHES[job]
	figure.cloth.albedo_color = color.linear_to_srgb()  # Unlike those in the body, which are linear.
	hold(figure, tool)
	figure.pack.visible = settler.site < 0 and seat == null  # Stowed under the benches.
	if move == "bowl" and speed > 0.0:
		figure.player.seek(NinePinsView.clock, true)
	figure.muffler.visible = job == Defs.Job.BURY
	figure.mask.visible = sim.tick_count < settler.bandit_until
	burden(figure, settler.carrying)
	_draw_cart(figure, has_cart, settler.carrying in [B.Good.TIMBER, B.Good.STUMP])


## Whether someone who is sick is bent over just now.
static func retches(sim: Colony, settler: Settler) -> bool:
	return settler.sick > 0 and settler.sick_of != Settler.Cause.WOUND and (sim.tick_count + settler.id * 37) % RETCHES_EVERY < RETCHES_FOR


## What they bring up lies in front of them for some days. Only for show: it makes nobody ill.
func _leave_mess(sim: Colony, settler: Settler, figure: Figure) -> void:
	var into := (sim.tick_count + settler.id * 37) % RETCHES_EVERY
	var turn := (sim.tick_count + settler.id * 37) / RETCHES_EVERY
	if into < RETCHES_FOR / 3 or _retched.get(settler.id, -1) == turn or sim.map.is_water(settler.cell()):
		return
	_retched[settler.id] = turn
	var front := Vector2(sin(figure.root.rotation.y), cos(figure.root.rotation.y)) * 0.42
	mess.leave(Vector2(figure.root.position.x, figure.root.position.z) + front, sim.tick_count)


## Finds who is at work on a building, so that those who share a cell can stand in line.
func _find_builders(sim: Colony) -> void:
	_builders.clear()
	for settler in sim.settlers:
		if settler.task != Settler.Task.BUILD or not settler.path.is_empty() or sim.building_by_id(settler.to_id).is_field():
			continue
		if not _builders.has(settler.cell()):
			_builders[settler.cell()] = []
		_builders[settler.cell()].append(settler.id)


## Which way the wall is from a builder: straight along x or y.
func _toward_site(sim: Colony, settler: Settler) -> Vector2:
	var site := sim.building_by_id(settler.to_id)
	if site.kind == Defs.PALISADE:  # The part of it beside them, and not the middle of it all.
		for those: Array[Vector2i] in [site.falling, site.rising, site.posts]:
			for step: Vector2i in WorldMap.ORTHOGONAL + DIAGONAL:
				if those.has(settler.cell() + step):
					return Vector2(step)
		return Vector2.ZERO
	var rect := site.rect()
	return Vector2(settler.cell().clamp(rect.position, rect.end - Vector2i.ONE) - settler.cell())


## How far a tree leans from a blow, for each unit of its height, and when in the swing the axe lands.
const LEANS := 0.045
const STRIKES_AT := 1.08
var struck: Dictionary[Vector2i, float] = {}  ## The trees that are being cut, and how far each leans just now.


func move(figure: Figure, move: String, rate: float) -> void:
	figure.player.speed_scale = rate
	if figure.player.assigned_animation != move:
		figure.player.play(move, BLEND)


## One leads and the others keep a little behind. What they have to trade is carried
## between them.
func _show_visitors(neighbors: Neighbors, between: float, delta: float, speed: float) -> void:
	while visitors.size() < PARTY.size():
		var figure := new_figure(1000 + visitors.size(), _visitor_body)
		figure.load.mesh = _loads[B.Good.CORN]
		visitors.append(figure)
	for i in visitors.size():
		var figure := visitors[i]
		figure.root.visible = show_visitors
		if not figure.root.visible:
			continue
		# Arriving out of the woods is a jump, not a walk across the map.
		var from := figure.before if figure.before.distance_to(neighbors.pos) < 2.0 else neighbors.pos
		var way := neighbors.pos - from
		var is_walking := way.length() > 0.001 and speed > 0.0
		figure.root.position = _land.place(from.lerp(neighbors.pos, between) + PARTY[i])
		look_for_hiders(figure)
		if is_walking:
			var facing := atan2(way.x, way.y)
			figure.root.rotation.y = lerp_angle(figure.root.rotation.y, facing, clampf(delta * TURNS * maxf(speed, 1.0), 0.0, 1.0))
		figure.load.visible = neighbors.food + neighbors.seed > i * 4
		var rate := way.length() * Pace.ticks_per_second() * STRIDES * speed if is_walking else 0.9
		move(figure, ("carry" if figure.load.visible else "walk") if is_walking else "stand", rate if speed > 0.0 else 0.0)


## Gives the town its people. Call once.
func settle_town(map: WorldMap) -> void:
	var middle := Vector2(map.town)
	for house in map.houses:
		var door := Vector2(house.position) + Vector2(house.size - Vector2i.ONE) / 2.0
		_town_spots.append(door.move_toward(middle, 2.0))
	for i in 7:
		_town_spots.append(middle + Vector2.from_angle(TAU * i / 7.0) * (1.5 + i % 3 * 0.5))
	for i in TOWNSPEOPLE:
		var person := Townsperson.new()
		person.figure = new_figure(2000 + i, _visitor_body)
		person.figure.load.mesh = _loads[B.Good.CORN]
		if i % 4 == 3:  # Children.
			person.figure.root.scale *= 0.68
		person.at = _town_spots[i % _town_spots.size()]
		person.to = person.at
		person.wait = i * 0.7
		townspeople.append(person)


## They go from house to house and to the fire. All of that is open ground.
## The children of the homesteads, who run about the garden from spring to autumn, bigger as they get older.
func _show_children(sim: Colony, delta: float, speed: float) -> void:
	var month := int(Calendar.date(sim.day())["month"])
	var is_winter := month >= 11 or month <= 2
	_play_time += delta * minf(speed, 2.0)
	var there: Dictionary[int, bool] = {}
	for child: Dictionary in sim.children:
		var place := sim.building_by_id(child["place"])
		var age := sim.day() - int(child["born"])
		if place == null or not place.done or age < TODDLES:
			continue
		var id: int = child["id"]
		there[id] = true
		if not _children.has(id):
			_children[id] = new_figure(id + 5000, _woman_body if child["is_girl"] else settler_body)
			_children[id].cloth.albedo_color = Color(IDLE[id % IDLE.size()]).lightened(0.12).linear_to_srgb()
			_children[id].pack.visible = false
			hold(_children[id], "")
		var figure := _children[id]
		figure.root.visible = not is_winter
		figure.root.scale = Vector3.ONE * TALL * lerpf(0.45, 0.82, clampf(age / float(Children.GROWN), 0.0, 1.0))
		var turn := _play_time / PLAYS + id * 0.37  # Along the front of the garden and back, with a rest at each end.
		var part := fposmod(turn, 1.0)
		var goes := smoothstep(0.0, 1.0, clampf(part / RUNS, 0.0, 1.0))
		var is_back := int(floorf(turn)) % 2 != 0
		var along := lerpf(-1.5, 1.5, 1.0 - goes if is_back else goes)
		var at := place.middle() + place.turned_round(Vector2(along, 1.35 + id % 3 * 0.12))
		figure.root.position = _land.place(at)
		var way := place.turned_round(Vector2.LEFT if is_back else Vector2.RIGHT) if part < RUNS else place.turned_round(Vector2.DOWN)
		figure.root.rotation.y = lerp_angle(figure.root.rotation.y, atan2(way.x, way.y), clampf(delta * TURNS * maxf(speed, 1.0), 0.0, 1.0))
		move(figure, "walk" if part < RUNS else "cheer" if id % 2 == 0 else "sit", (1.7 if part < RUNS else 0.8) * minf(speed, 2.0))
	for id: int in _children.keys():
		if not there.has(id):
			_children[id].root.queue_free()
			_children.erase(id)


func _show_town(delta: float, speed: float) -> void:
	for person in townspeople:
		var figure := person.figure
		figure.root.visible = show_town
		if not show_town:
			continue
		var time := delta * minf(speed, 3.0)
		var is_walking := person.at.distance_to(person.to) > 0.05
		if is_walking:
			var way := person.to - person.at
			person.at = person.at.move_toward(person.to, STROLL * time)
			figure.root.rotation.y = lerp_angle(figure.root.rotation.y, atan2(way.x, way.y), clampf(delta * TURNS, 0.0, 1.0))
		else:
			person.wait -= time
			if person.wait <= 0.0:
				person.wait = randf_range(3.0, 12.0)
				person.to = _town_spots.pick_random() + Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
				person.is_loaded = randf() < 0.3
		figure.root.position = _land.place(person.at)
		look_for_hiders(figure)
		figure.load.visible = person.is_loaded and is_walking
		var move := ("carry" if figure.load.visible else "walk") if is_walking else "stand"
		move(figure, move, 0.0 if speed <= 0.0 else (STROLL * STRIDES * minf(speed, 3.0) if is_walking else 0.9))


func new_figure(id: int, body: ArrayMesh) -> Figure:
	var figure := Figure.new()
	var dice := absi(hash(id * 31 + 5))
	figure.root.scale = Vector3.ONE * TALL * (0.94 + dice % 100 * 0.0012)
	figure.root.rotation.y = dice % 628 * 0.01
	var skeleton := figure.skeleton
	skeleton.name = "Skeleton"
	for bone: String in BONES:
		var index := skeleton.add_bone(bone)
		var parent: String = BONES[bone][0]
		var rest: Vector3 = BONES[bone][1]
		if parent != "":
			skeleton.set_bone_parent(index, skeleton.find_bone(parent))
			rest -= BONES[parent][1]
		skeleton.set_bone_rest(index, Transform3D(Basis(), rest))
	skeleton.reset_bone_poses()
	figure.root.add_child(skeleton)
	figure.body.mesh = body
	figure.body.skin = skeleton.create_skin_from_rest_transforms()
	figure.cloth.roughness = 1.0
	if body in [settler_body, _woman_body]:
		figure.body.set_surface_override_material(0, figure.cloth)
	skeleton.add_child(figure.body)
	figure.body.skeleton = NodePath("..")

	for tool in _tools:
		figure.tools[tool] = _hold(skeleton, _tools[tool], "ForeR", Vector3(-0.005, -0.155, 0.02))
	figure.load = _hold(skeleton, null, "Spine", Vector3(0, 0.20, 0.0))
	figure.pack = _hold(skeleton, _pack, "Spine", Vector3.ZERO)
	figure.muffler = _hold(skeleton, _muffler, "Head", Vector3.ZERO)
	figure.muffler.visible = false
	figure.mask = _hold(skeleton, _mask, "Head", Vector3.ZERO)
	figure.mask.visible = false
	figure.root.add_child(figure.player)
	figure.player.add_animation_library("", _moves)
	add_child(figure.root)
	figure.player.play("stand")
	figure.player.seek(dice % 200 * 0.01)
	return figure


func _hold(skeleton: Skeleton3D, mesh: Mesh, bone: String, at: Vector3) -> MeshInstance3D:
	var hand := BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name = bone
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	thing.position = at
	thing.visible = false
	hand.add_child(thing)
	return thing


# --- The body ----------------------------------------------------------------


func _make_body(body: ArrayMesh, is_woman: bool) -> void:
	var names := BONES.keys()
	var cloth := Maker.new()
	var rest := Maker.new()
	var on := func(maker: Maker, bone: String) -> Maker:
		maker.bone = names.find(bone)
		return maker

	on.call(cloth, "Spine").tube([
		[0.50, 0.098, 0.075], [0.57, 0.100, 0.078], [0.67, 0.122, 0.088], [0.755, 0.128, 0.082], [0.80, 0.085, 0.062], [0.815, 0.045, 0.045],
	], 10, Color.WHITE)
	on.call(cloth, "Hips").tube([[0.425, 0.135, 0.108], [0.50, 0.112, 0.090], [0.56, 0.100, 0.078]], 10, Color.WHITE)
	on.call(rest, "Hips").tube([[0.535, 0.106, 0.084], [0.565, 0.106, 0.084]], 10, LEATHER)
	on.call(rest, "Spine").tube([[0.785, 0.088, 0.076], [0.808, 0.100, 0.088], [0.822, 0.058, 0.056]], 10, LINEN)
	for side: String in ["L", "R"]:
		var x := 1.0 if side == "L" else -1.0
		on.call(cloth, "Arm" + side).tube([
			[0.60, 0.036, 0.038, 0.160 * x], [0.68, 0.043, 0.046, 0.153 * x], [0.765, 0.044, 0.046, 0.138 * x], [0.795, 0.020, 0.024, 0.118 * x],
		], 7, Color.WHITE)
		on.call(cloth, "Fore" + side).tube([[0.495, 0.031, 0.033, 0.166 * x, 0.008], [0.635, 0.037, 0.039, 0.160 * x]], 7, Color.WHITE)
		on.call(rest, "Fore" + side).tube([[0.483, 0.037, 0.039, 0.166 * x, 0.008], [0.505, 0.034, 0.036, 0.166 * x, 0.008]], 7, LINEN)
		rest.tube([[0.430, 0.018, 0.022, 0.166 * x, 0.012], [0.455, 0.028, 0.033, 0.166 * x, 0.012], [0.487, 0.026, 0.028, 0.166 * x, 0.010]], 6, SKIN)
		on.call(rest, "Leg" + side).tube([
			[0.245, 0.046, 0.050, 0.066 * x], [0.33, 0.066, 0.070, 0.066 * x], [0.43, 0.070, 0.078, 0.060 * x], [0.50, 0.050, 0.060, 0.055 * x],
		], 8, BREECHES)
		on.call(rest, "Shin" + side).tube([[0.04, 0.028, 0.030, 0.068 * x], [0.17, 0.040, 0.043, 0.067 * x, -0.006], [0.27, 0.038, 0.040, 0.066 * x]], 7, HOSE)
		rest.box(Vector3(0.069 * x, 0.024, 0.026), Vector3(0.066, 0.048, 0.138), LEATHER)
	if is_woman:  # A gown to the ankles, in a piece for each part of the leg so that it moves, and an apron.
		for side: String in ["L", "R"]:
			var x := 0.045 if side == "L" else -0.045
			on.call(cloth, "Leg" + side).tube([[0.24, 0.112, 0.128, x], [0.36, 0.102, 0.115, x], [0.50, 0.075, 0.088, x]], 10, Color.WHITE)
			on.call(cloth, "Shin" + side).tube([[0.045, 0.125, 0.145, x], [0.15, 0.118, 0.135, x], [0.28, 0.108, 0.122, x]], 10, Color.WHITE)
		on.call(rest, "Hips").tube([[0.40, 0.085, 0.030, 0, 0.098], [0.55, 0.070, 0.024, 0, 0.066]], 8, LINEN)
	on.call(rest, "Head").tube([
		[0.80, 0.036, 0.036], [0.835, 0.044, 0.050, 0, 0.004], [0.875, 0.058, 0.064, 0, 0.004], [0.925, 0.060, 0.066], [0.965, 0.040, 0.045],
	], 9, SKIN)
	rest.tube([[0.835, 0.052, 0.040, 0, -0.026], [0.90, 0.066, 0.056, 0, -0.018], [0.95, 0.064, 0.064, 0, -0.008]], 9, Color(0.10, 0.058, 0.030))
	rest.box(Vector3(0, 0.880, 0.070), Vector3(0.016, 0.026, 0.022), SKIN * 0.95)
	if is_woman:  # A linen coif.
		rest.tube([[0.838, 0.050, 0.036, 0, -0.030], [0.88, 0.070, 0.058, 0, -0.022], [0.94, 0.071, 0.070, 0, -0.012], [0.985, 0.045, 0.046, 0, -0.014]], 11, LINEN)
	else:
		rest.tube([[0.838, 0.030, 0.022, 0, 0.046], [0.862, 0.040, 0.028, 0, 0.046]], 7, Color(0.13, 0.075, 0.038))  # A beard.
		rest.tube([[0.932, 0.122, 0.130], [0.945, 0.126, 0.134]], 14, FELT)
		rest.tube([[0.944, 0.074, 0.080], [1.045, 0.056, 0.060], [1.055, 0.040, 0.044]], 11, FELT)
		rest.tube([[0.946, 0.077, 0.083], [0.966, 0.074, 0.079]], 11, Color(0.17, 0.115, 0.06))

	cloth.finish(body, StandardMaterial3D.new())
	rest.finish(body, painted())


func painted() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	return material


## Someone from the neighbors' town: a deerskin mantle over one shoulder, leggings, and
## hair worn long on one side with a feather in it. Those who come armed have no mantle, but
## red paint on their shoulders and a quiver.
func _make_visitor_body(body: ArrayMesh, is_armed: bool) -> void:
	var names := BONES.keys()
	var maker := Maker.new()
	maker.bone = names.find("Spine")
	maker.tube([[0.50, 0.090, 0.068], [0.60, 0.096, 0.072], [0.72, 0.124, 0.080], [0.775, 0.122, 0.074], [0.815, 0.042, 0.042]], 10, VISITOR_SKIN)
	if is_armed:
		maker.tube([[0.715, 0.127, 0.084], [0.778, 0.125, 0.078], [0.812, 0.050, 0.050]], 10, WAR_PAINT)
		maker.box(Vector3(-0.045, 0.70, -0.105), Vector3(0.060, 0.30, 0.050), DEERSKIN * 0.6, Basis(Vector3.BACK, 0.35))
		maker.box(Vector3(-0.107, 0.87, -0.105), Vector3(0.050, 0.06, 0.040), Color(0.72, 0.70, 0.66), Basis(Vector3.BACK, 0.35))
	else:
		maker.tube([[0.50, 0.112, 0.090, 0.004], [0.62, 0.114, 0.090, 0.010], [0.74, 0.118, 0.094, 0.026], [0.80, 0.072, 0.068, 0.050]], 10, DEERSKIN)
	maker.tube([[0.782, 0.074, 0.066], [0.800, 0.076, 0.068]], 10, Color(0.42, 0.17, 0.055))  # Copper beads.
	maker.bone = names.find("Hips")
	maker.tube([[0.33, 0.138, 0.112], [0.42, 0.130, 0.104], [0.51, 0.104, 0.082]], 10, DEERSKIN * 0.88)
	for side: String in ["L", "R"]:
		var x := 1.0 if side == "L" else -1.0
		maker.bone = names.find("Arm" + side)
		maker.tube([[0.60, 0.031, 0.033, 0.160 * x], [0.69, 0.038, 0.040, 0.152 * x], [0.77, 0.040, 0.042, 0.136 * x], [0.795, 0.018, 0.020, 0.118 * x]], 7, VISITOR_SKIN)
		maker.bone = names.find("Fore" + side)
		maker.tube([[0.435, 0.020, 0.024, 0.166 * x, 0.012], [0.47, 0.027, 0.029, 0.166 * x, 0.010], [0.635, 0.032, 0.034, 0.160 * x]], 7, VISITOR_SKIN)
		maker.bone = names.find("Leg" + side)
		maker.tube([[0.245, 0.043, 0.047, 0.066 * x], [0.36, 0.055, 0.060, 0.064 * x], [0.50, 0.052, 0.060, 0.056 * x]], 8, DEERSKIN * 0.72)
		maker.bone = names.find("Shin" + side)
		maker.tube([[0.04, 0.032, 0.034, 0.068 * x], [0.17, 0.043, 0.046, 0.067 * x, -0.006], [0.27, 0.042, 0.045, 0.066 * x]], 7, DEERSKIN * 0.72)
		maker.box(Vector3(0.069 * x, 0.022, 0.024), Vector3(0.062, 0.044, 0.130), DEERSKIN * 0.6)
	maker.bone = names.find("Head")
	maker.tube([
		[0.80, 0.036, 0.036], [0.835, 0.044, 0.050, 0, 0.004], [0.875, 0.058, 0.064, 0, 0.004], [0.925, 0.060, 0.066], [0.965, 0.040, 0.045],
	], 9, VISITOR_SKIN)
	maker.box(Vector3(0, 0.880, 0.070), Vector3(0.016, 0.026, 0.022), VISITOR_SKIN * 0.95)
	maker.tube([[0.86, 0.058, 0.044, 0.006, -0.026], [0.93, 0.067, 0.064, 0.004, -0.010], [0.975, 0.046, 0.050, 0, -0.006], [0.99, 0.012, 0.030, 0, -0.006]], 9, HAIR)
	maker.tube([[0.74, 0.012, 0.012, 0.070, -0.030], [0.80, 0.026, 0.024, 0.066, -0.026], [0.90, 0.022, 0.024, 0.052, -0.020]], 6, HAIR)
	maker.box(Vector3(-0.01, 1.045, -0.045), Vector3(0.008, 0.15, 0.030), Color(0.72, 0.70, 0.66), Basis(Vector3.RIGHT, -0.35))
	maker.finish(body, painted())


func _make_tools() -> void:
	# Held across the hand, so each points forward when the arm hangs down.
	var maker := Maker.new()
	var shaft := BuildingModels.CUT_WOOD * 0.7
	maker.box(Vector3(0, 0, 0.17), Vector3(0.022, 0.026, 0.46), shaft)
	maker.box(Vector3(0, -0.045, 0.375), Vector3(0.018, 0.12, 0.075), IRON)
	_keep_tool("axe", maker)
	maker.box(Vector3(0, 0, 0.07), Vector3(0.02, 0.022, 0.24), shaft)
	maker.box(Vector3(0, -0.012, 0.18), Vector3(0.045, 0.10, 0.045), IRON * 0.7)
	_keep_tool("hammer", maker)
	maker.box(Vector3(0, 0, 0.16), Vector3(0.022, 0.024, 0.82), shaft)
	maker.box(Vector3(0, -0.06, 0.56), Vector3(0.12, 0.12, 0.018), IRON)
	_keep_tool("hoe", maker)
	# The broom points at the ground when the arms are held out before her.
	var down := Basis(Vector3.RIGHT, 1.95)
	maker.box(down * Vector3(0, 0, 0.10), Vector3(0.020, 0.020, 0.72), shaft, down)
	maker.box(down * Vector3(0, 0, 0.43), Vector3(0.050, 0.050, 0.03), LEATHER, down)
	maker.box(down * Vector3(0, 0, 0.53), Vector3(0.105, 0.045, 0.19), BuildingModels.CUT_WOOD * 0.95, down)
	_keep_tool("broom", maker)
	maker.box(Vector3(0, 0, 0.62), Vector3(0.014, 0.014, 1.35), shaft)
	maker.box(Vector3(0, -0.42, 1.29), Vector3(0.004, 0.84, 0.004), LINEN)
	_keep_tool("rod", maker)
	# A musket: the stock, the barrel and its iron lock.
	maker.box(Vector3(0, -0.02, -0.06), Vector3(0.03, 0.06, 0.24), shaft)
	maker.box(Vector3(0, 0, 0.36), Vector3(0.02, 0.025, 0.62), BuildingModels.CUT_WOOD * 0.55)
	maker.box(Vector3(0, 0.012, 0.42), Vector3(0.014, 0.014, 0.82), IRON * 0.6)
	maker.box(Vector3(0.016, 0.01, 0.06), Vector3(0.012, 0.03, 0.07), IRON)
	_keep_tool("musket", maker)
	# A white cloth on a staff, for those who go to ask for peace.
	maker.box(Vector3(0, 0.42, 0), Vector3(0.024, 1.30, 0.024), shaft)
	for i in 4:
		maker.box(Vector3(0.012 * (i % 2), 0.86 - 0.012 * i, -0.06 - 0.10 * i), Vector3(0.012, 0.34, 0.11), Color(0.92, 0.91, 0.86))
	_keep_tool("flag", maker)
	# A bow nearly as long as a man, bent by its string.
	for i in 8:
		var low := Vector2(sin(PI * i / 8.0) * 0.11, i / 8.0 * 0.98 - 0.40)
		var high := Vector2(sin(PI * (i + 1) / 8.0) * 0.11, (i + 1) / 8.0 * 0.98 - 0.40)
		var middle := (low + high) / 2.0
		maker.box(Vector3(0, middle.y, middle.x - 0.07), Vector3(0.020, low.distance_to(high) + 0.01, 0.022), shaft * 0.8, Basis(Vector3.RIGHT, atan2(high.x - low.x, high.y - low.y)))
	maker.box(Vector3(0, 0.09, -0.07), Vector3(0.005, 0.98, 0.005), LINEN)
	_keep_tool("bow", maker)
	var log := ArrayMesh.new()
	BuildingModels.trunk(maker, Vector3(0.0, 0.10, 0.0), 1.15, 0.065)
	for i in maker.points.size():  # On the shoulder, pointing the way they go.
		var point := maker.points[i]
		maker.points[i] = Vector3(0.125 + point.z, point.y + 0.03, point.x)
		maker.normals[i] = Vector3(maker.normals[i].z, maker.normals[i].y, maker.normals[i].x)
	for i in range(0, maker.points.size(), 3):  # That turned every face inside out.
		var kept := maker.points[i]
		maker.points[i] = maker.points[i + 1]
		maker.points[i + 1] = kept
		var normal := maker.normals[i]
		maker.normals[i] = maker.normals[i + 1]
		maker.normals[i + 1] = normal
	maker.finish(log, painted())
	_loads[B.Good.TIMBER] = log
	_loads[B.Good.STUMP] = log
	# A handcart: two wheels, a bed with a rail each side, and shafts forward to the hands.
	var plank := BuildingModels.CUT_WOOD * 0.75
	maker.box(Vector3(0, 0.36, -0.78), Vector3(0.44, 0.04, 0.80), plank)
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.21, 0.45, -0.78), Vector3(0.03, 0.05, 0.80), plank)
		for along: float in [-1.12, -0.78, -0.44]:
			maker.box(Vector3(side * 0.21, 0.41, along), Vector3(0.03, 0.10, 0.03), plank * 0.8)
		maker.box(Vector3(side * 0.19, 0.39, -0.15), Vector3(0.035, 0.035, 0.56), plank * 0.8)
		maker.tube([[-0.025, 0.27, 0.27], [0.025, 0.27, 0.27]], 14, plank * 0.55, Basis(Vector3.BACK, PI / 2.0), Vector3(side * 0.28, 0.27, -0.78))
		maker.tube([[-0.04, 0.05, 0.05], [0.04, 0.05, 0.05]], 8, IRON, Basis(Vector3.BACK, PI / 2.0), Vector3(side * 0.28, 0.27, -0.78))
	maker.finish(_cart, painted())
	for spot: Vector2 in [Vector2(-0.12, 0.45), Vector2(0.01, 0.45), Vector2(0.13, 0.45), Vector2(-0.06, 0.55), Vector2(0.07, 0.55)]:
		BuildingModels.trunk(maker, Vector3(spot.x, spot.y, -0.78), 1.05, 0.06, Basis(Vector3.UP, PI / 2.0))
	maker.finish(_cartload, painted())
	var pail := ArrayMesh.new()
	for side: float in [-1.0, 1.0]:
		maker.tube([[-0.13, 0.05, 0.05], [0.0, 0.065, 0.065]], 8, BuildingModels.CUT_WOOD * 0.6, Basis(), Vector3(side * 0.20, -0.10, 0.12))
	maker.finish(pail, painted())
	_loads[B.Good.WATER] = pail
	var basket := ArrayMesh.new()
	maker.tube([[-0.16, 0.085, 0.085], [0.02, 0.12, 0.12]], 9, BuildingModels.BASKET, Basis(), Vector3(0, 0, 0.21))
	maker.tube([[0.01, 0.105, 0.105], [0.05, 0.04, 0.04]], 8, BuildingModels.CORN, Basis(), Vector3(0, 0, 0.21))
	maker.finish(basket, painted())
	_loads[B.Good.CORN] = basket
	_loads[B.Good.SEED] = basket
	_loads[B.Good.VEGETABLES] = basket
	_loads[B.Good.WHEAT] = basket
	var barrel := ArrayMesh.new()
	BuildingModels.barrel(maker, Vector3(0, -0.17, 0.22))
	maker.finish(barrel, painted())
	_loads[B.Good.FOOD] = barrel
	for bad: B.Good in B.ROTTEN.values():
		_loads[bad] = barrel
	_loads[B.Good.CATCH] = barrel
	var shroud := ArrayMesh.new()
	BuildingModels.shroud_shape(maker, true)
	maker.finish(shroud, painted())
	_loads[B.Good.BODY] = shroud
	# A canvas pack, with a rolled blanket on top and straps over the shoulders.
	const CANVAS := Color(0.36, 0.285, 0.165)
	const BLANKET := Color(0.27, 0.080, 0.055)
	maker.box(Vector3(0, 0.155, -0.150), Vector3(0.215, 0.255, 0.115), CANVAS)
	maker.box(Vector3(0, 0.120, -0.218), Vector3(0.150, 0.125, 0.040), CANVAS * 0.82)
	maker.box(Vector3(0, 0.262, -0.158), Vector3(0.225, 0.045, 0.135), CANVAS * 0.72)
	maker.tube([[-0.165, 0.052, 0.052], [0.165, 0.052, 0.052]], 9, BLANKET, Basis(Vector3.FORWARD, PI / 2.0), Vector3(0, 0.325, -0.145))
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(0.082 * side, 0.170, 0.082), Vector3(0.026, 0.225, 0.014), LEATHER * 2.4)
		maker.box(Vector3(0.082 * side, 0.283, -0.010), Vector3(0.026, 0.014, 0.190), LEATHER * 2.4)
	maker.finish(_pack, painted())
	# A linen cloth tied over the nose and mouth.
	maker.tube([[0.022, 0.061, 0.07, 0, 0.008], [0.05, 0.067, 0.08, 0, 0.01], [0.078, 0.064, 0.074, 0, 0.006]], 11, Color(0.58, 0.55, 0.48))
	maker.finish(_muffler, painted())
	# A bandit's black mask, over the eyes.
	maker.tube([[0.085, 0.062, 0.071, 0, 0.006], [0.11, 0.063, 0.072, 0, 0.006]], 11, Color(0.01, 0.01, 0.01))
	maker.finish(_mask, painted())
	var bundle := ArrayMesh.new()
	for i in 3:  # Axes, tied together.
		maker.box(Vector3((i - 1) * 0.05, -0.10, 0.20), Vector3(0.022, 0.024, 0.46), BuildingModels.CUT_WOOD * 0.7)
		maker.box(Vector3((i - 1) * 0.05, -0.14, 0.40), Vector3(0.018, 0.11, 0.07), IRON)
	maker.finish(bundle, painted())
	_loads[B.Good.AXE] = bundle
	var box := ArrayMesh.new()
	maker.box(Vector3(0, -0.10, 0.20), Vector3(0.22, 0.12, 0.16), BuildingModels.BOARDS)
	maker.finish(box, painted())
	_loads[B.Good.HOOKS] = box
	var muskets := ArrayMesh.new()
	for i in 2:  # Two, on the shoulder.
		maker.box(Vector3((i - 0.5) * 0.06, -0.08, 0.26), Vector3(0.024, 0.03, 0.9), BuildingModels.CUT_WOOD * 0.55)
		maker.box(Vector3((i - 0.5) * 0.06, -0.065, 0.32), Vector3(0.012, 0.012, 0.92), IRON * 0.6)
	maker.finish(muskets, painted())
	_loads[B.Good.MUSKET] = muskets


func _keep_tool(tool: String, maker: Maker) -> void:
	_tools[tool] = ArrayMesh.new()
	maker.finish(_tools[tool], painted())


# --- Movements ---------------------------------------------------------------


func _make_moves() -> void:
	var legs := {
		"LegL": [0.55, 0.0, -0.55, 0.0, 0.55], "LegR": [-0.55, 0.0, 0.55, 0.0, -0.55],
		"ShinL": [0.15, 0.95, 0.10, 0.10, 0.15], "ShinR": [0.10, 0.10, 0.15, 0.95, 0.10],
	}
	var walk := legs.duplicate()
	walk.merge({
		"ArmL": [-0.45, 0.0, 0.45, 0.0, -0.45], "ArmR": [0.45, 0.0, -0.45, 0.0, 0.45],
		"ForeL": [-0.45, -0.25, -0.15, -0.25, -0.45], "ForeR": [-0.15, -0.25, -0.45, -0.25, -0.15],
		"Spine": [0.06, 0.04, 0.06, 0.04, 0.06],
	})
	add_move("walk", 1.0, walk, [0.0, 0.022, 0.0, 0.022, 0.0])
	var carry := legs.duplicate()
	carry.merge({
		"ArmL": [-1.15, -1.10, -1.15, -1.10, -1.15], "ArmR": [-0.95, -0.90, -0.95, -0.90, -0.95],
		"ForeL": [-1.25, -1.25, -1.25, -1.25, -1.25], "ForeR": [-1.0, -1.0, -1.0, -1.0, -1.0],
		"Spine": [0.12, 0.10, 0.12, 0.10, 0.12],
	})
	add_move("carry", 1.0, carry, [0.0, 0.016, 0.0, 0.016, 0.0])
	add_move("stand", 4.0, {
		"Spine": [0.0, 0.025, 0.0], "Head": [0.0, -0.05, 0.0], "ArmL": [0.04, 0.09, 0.04], "ArmR": [0.05, 0.01, 0.05],
		"ForeL": [-0.18, -0.24, -0.18], "ForeR": [-0.24, -0.18, -0.24], "LegL": [0.05, 0.05, 0.05], "LegR": [-0.05, -0.05, -0.05],
		"ShinL": [0.0, 0.0, 0.0], "ShinR": [0.05, 0.05, 0.05],
	}, [0.0, -0.004, 0.0])
	# Up slowly over the shoulder, and down fast.
	add_move("chop", 1.5, {
		"ArmL": [-0.9, -2.2, -2.7, -0.75, -0.9], "ArmR": [-0.9, -2.2, -2.7, -0.75, -0.9],
		"ForeL": [-0.35, -0.9, -1.1, -0.15, -0.35], "ForeR": [-0.35, -0.9, -1.1, -0.15, -0.35],
		"Spine": [0.35, -0.05, -0.15, 0.50, 0.35], "Head": [-0.1, 0.05, 0.1, -0.2, -0.1],
		"LegL": [-0.30, -0.18, -0.15, -0.35, -0.30], "LegR": [0.32, 0.25, 0.22, 0.36, 0.32],
		"ShinL": [0.32, 0.16, 0.12, 0.42, 0.32], "ShinR": [0.10, 0.05, 0.05, 0.12, 0.10],
	}, [-0.02, 0.0, 0.0, -0.035, -0.02], [0.0, 0.55, 0.95, 1.10, 1.5])
	add_move("hammer", 0.8, {
		"ArmR": [-1.0, -1.9, -0.95, -1.0], "ForeR": [-0.5, -1.35, -0.3, -0.5], "ArmL": [-1.0, -1.0, -1.05, -1.0],
		"ForeL": [-0.7, -0.7, -0.65, -0.7], "Spine": [0.16, 0.08, 0.22, 0.16], "Head": [0.1, 0.1, 0.1, 0.1],
		"LegL": [-0.15, -0.15, -0.15, -0.15], "LegR": [0.18, 0.18, 0.18, 0.18], "ShinL": [0.15, 0.15, 0.15, 0.15], "ShinR": [0.05, 0.05, 0.05, 0.05],
	}, [0.0, 0.0, -0.01, 0.0], [0.0, 0.45, 0.58, 0.8])
	add_move("hoe", 1.3, {
		"ArmL": [-0.75, -1.55, -0.60, -0.75], "ArmR": [-0.75, -1.55, -0.60, -0.75], "ForeL": [-0.55, -0.80, -0.35, -0.55],
		"ForeR": [-0.55, -0.80, -0.35, -0.55], "Spine": [0.42, 0.22, 0.52, 0.42], "Head": [-0.1, 0.0, -0.15, -0.1],
		"LegL": [-0.25, -0.20, -0.28, -0.25], "LegR": [0.28, 0.24, 0.30, 0.28], "ShinL": [0.25, 0.18, 0.30, 0.25], "ShinR": [0.08, 0.05, 0.08, 0.08],
	}, [-0.01, 0.0, -0.02, -0.01], [0.0, 0.55, 0.85, 1.3])
	add_move("sweep", 1.5, {
		"ArmL": [-0.55, -0.80, -0.55], "ArmR": [-0.60, -0.90, -0.60], "ForeL": [-0.75, -0.50, -0.75],
		"ForeR": [-0.35, -0.20, -0.35], "Spine": [0.18, 0.28, 0.18], "Head": [0.10, 0.05, 0.10],
	}, [0.0, -0.005, 0.0])
	# Bent double, hands on the knees, heaving.
	# The arm back, a step, and the ball away along the ground. As long as NinePinsView.TURN.
	add_move("bowl", 5.0, {
		"ArmR": [-0.4, 1.0, -1.1, -0.3, 0.0, -0.4], "ForeR": [-0.4, -0.05, -0.1, -0.2, -0.2, -0.4], "ArmL": [0.0, -0.4, 0.4, 0.1, 0.0, 0.0],
		"Spine": [0.1, 0.45, 0.65, 0.15, 0.0, 0.1], "Head": [0.0, -0.35, -0.45, 0.0, 0.0, 0.0],
		"LegL": [0.0, -0.45, -0.75, -0.1, 0.0, 0.0], "LegR": [0.0, 0.35, 0.60, 0.05, 0.0, 0.0],
		"ShinL": [0.0, 0.3, 0.75, 0.1, 0.0, 0.0], "ShinR": [0.0, 0.2, 0.45, 0.05, 0.0, 0.0],
	}, [0.0, -0.03, -0.10, -0.01, 0.0, 0.0], [0.0, 0.45, 0.75, 1.4, 4.2, 5.0])
	add_move("cheer", 1.1, {
		"ArmL": [-2.7, -2.3, -2.7], "ArmR": [-2.4, -2.8, -2.4], "ForeL": [-0.2, -0.6, -0.2], "ForeR": [-0.6, -0.2, -0.6],
		"Head": [-0.15, -0.05, -0.15],
	}, [0.0, 0.03, 0.0])
	add_move("retch", 1.2, {
		"Spine": [0.95, 1.20, 0.90, 1.22, 0.95], "Head": [0.35, 0.10, 0.40, 0.05, 0.35], "ArmL": [-0.75, -0.85, -0.75, -0.85, -0.75],
		"ArmR": [-0.75, -0.85, -0.75, -0.85, -0.75], "ForeL": [-0.25, -0.35, -0.25, -0.35, -0.25], "ForeR": [-0.25, -0.35, -0.25, -0.35, -0.25],
		"LegL": [-0.30, -0.36, -0.30, -0.36, -0.30], "LegR": [-0.12, -0.18, -0.12, -0.18, -0.12], "ShinL": [0.42, 0.52, 0.42, 0.52, 0.42], "ShinR": [0.40, 0.50, 0.40, 0.50, 0.40],
	}, [-0.03, -0.05, -0.03, -0.05, -0.03])
	add_move("stir", 1.8, {
		"ArmR": [-0.95, -1.15, -0.95, -0.80, -0.95], "ForeR": [-0.55, -0.35, -0.55, -0.70, -0.55], "ArmL": [-0.35, -0.35, -0.35, -0.35, -0.35],
		"ForeL": [-0.9, -0.9, -0.9, -0.9, -0.9], "Spine": [0.24, 0.28, 0.24, 0.20, 0.24], "Head": [0.15, 0.15, 0.15, 0.15, 0.15],
	}, [0.0, 0.0, 0.0, 0.0, 0.0])
	add_move("fish", 3.6, {
		"ArmR": [-0.95, -1.05, -0.92, -0.95], "ForeR": [-0.75, -0.85, -0.72, -0.75], "ArmL": [-0.85, -0.95, -0.82, -0.85],
		"ForeL": [-0.95, -1.0, -0.92, -0.95], "Spine": [0.05, 0.02, 0.06, 0.05],
	}, [0.0, 0.0, 0.0, 0.0])
	add_move("eat", 2.2, {
		"ArmR": [-0.55, -0.95, -0.95, -0.55], "ForeR": [-1.1, -1.95, -1.95, -1.1], "ArmL": [-0.55, -0.55, -0.55, -0.55],
		"ForeL": [-1.25, -1.25, -1.25, -1.25], "Head": [0.15, 0.02, 0.02, 0.15], "Spine": [0.06, 0.06, 0.06, 0.06],
	}, [0.0, 0.0, 0.0, 0.0])
	# On the ground, knees up.
	var sitting := {
		"LegL": [-2.0, -2.0, -2.0], "LegR": [-1.85, -1.85, -1.85], "ShinL": [2.0, 2.0, 2.0], "ShinR": [1.95, 1.95, 1.95],
	}
	var sit := sitting.duplicate()
	sit.merge({
		"Spine": [0.22, 0.26, 0.22], "Head": [0.05, 0.12, 0.05], "ArmL": [-0.75, -0.75, -0.75], "ArmR": [-0.65, -0.65, -0.65],
		"ForeL": [-0.55, -0.55, -0.55], "ForeR": [-0.70, -0.70, -0.70],
	})
	add_move("sit", 5.0, sit, [-0.40, -0.40, -0.40])
	var slump := sitting.duplicate()  # The head in the hands.
	slump.merge({
		"Spine": [0.62, 0.66, 0.62], "Head": [0.40, 0.45, 0.40], "ArmL": [-1.05, -1.05, -1.05], "ArmR": [-1.0, -1.0, -1.0],
		"ForeL": [-1.75, -1.75, -1.75], "ForeR": [-1.8, -1.8, -1.8],
	})
	add_move("slump", 6.0, slump, [-0.40, -0.40, -0.40])
	# On the bench, the feet held in the stocks before them, the head hung.
	add_move("stocks", 6.0, {
		"LegL": [-1.45, -1.45, -1.45], "LegR": [-1.45, -1.45, -1.45], "ShinL": [0.05, 0.05, 0.05], "ShinR": [0.05, 0.05, 0.05],
		"Spine": [-0.06, -0.02, -0.06], "Head": [0.35, 0.45, 0.35], "ArmL": [-0.15, -0.15, -0.15], "ArmR": [-0.15, -0.15, -0.15],
		"ForeL": [-0.5, -0.5, -0.5], "ForeR": [-0.5, -0.5, -0.5],
	}, [-0.31, -0.31, -0.31])
	# Arms round the post, flinching now and then.
	add_move("post", 2.4, {
		"ArmL": [-2.35, -2.35, -2.45, -2.35], "ArmR": [-2.35, -2.35, -2.45, -2.35], "ForeL": [-0.35, -0.35, -0.2, -0.35],
		"ForeR": [-0.35, -0.35, -0.2, -0.35], "Spine": [0.12, 0.12, -0.12, 0.12], "Head": [0.25, 0.25, -0.1, 0.25],
		"LegL": [0.05, 0.05, -0.1, 0.05], "LegR": [-0.05, -0.05, 0.1, -0.05], "ShinL": [0.05, 0.05, 0.1, 0.05], "ShinR": [0.05, 0.05, 0.0, 0.05],
	}, [0.0, 0.0, 0.02, 0.0], [0.0, 1.9, 2.05, 2.4])
	add_move("lie", 4.0, {"Hips": [-1.5, -1.5], "ArmL": [0.0, 0.0], "ArmR": [-0.6, -0.6], "ForeR": [-1.4, -1.4]}, [-0.42, -0.42])


## `bends` is how far each bone is bent forward or back at each moment, and `lift`
## how much higher the hips are. The moments are evenly spaced unless given.
func add_move(title: String, length: float, bends: Dictionary, lift: Array, moments: Array = [], goes_round := true) -> void:
	var move := Animation.new()
	move.length = length
	move.loop_mode = Animation.LOOP_LINEAR if goes_round else Animation.LOOP_NONE
	for bone: String in bends:
		var track := move.add_track(Animation.TYPE_ROTATION_3D)
		move.track_set_path(track, NodePath("Skeleton:" + bone))
		move.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC if moments.is_empty() else Animation.INTERPOLATION_LINEAR)
		for i in bends[bone].size():
			var when: float = moments[i] if moments else length * i / (bends[bone].size() - 1)
			move.rotation_track_insert_key(track, when, Quaternion(Vector3.RIGHT, bends[bone][i]))
	for bone: String in BONES:  # Or it would stay as the last move left it.
		if not bends.has(bone):
			var still := move.add_track(Animation.TYPE_ROTATION_3D)
			move.track_set_path(still, NodePath("Skeleton:" + bone))
			move.rotation_track_insert_key(still, 0.0, Quaternion.IDENTITY)
	var hips := move.add_track(Animation.TYPE_POSITION_3D)
	move.track_set_path(hips, NodePath("Skeleton:Hips"))
	for i in lift.size():
		var when: float = moments[i] if moments else length * i / (lift.size() - 1)
		move.position_track_insert_key(hips, when, BONES["Hips"][1] + Vector3.UP * lift[i])
	_moves.add_animation(title, move)
