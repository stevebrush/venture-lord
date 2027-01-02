extends Node3D
## Every building, the goods lying about, and the corn in the fields.

const Palette := preload("res://scripts/view/palette.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const CornLook := preload("res://scripts/view/map/corn_look.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const HiddenLook := preload("res://scripts/view/map/hidden_look.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const BARRELS_SHOWN := 8  ## How many barrels each one drawn at the landing place stands for.
const LOADS_PER_LOG := 4.0
const CORN_VARIANTS := 4
const DRY_ENOUGH_TO_SHOW := 60  ## Percent of the rain it needs.
const CHIMNEYS := {Defs.BUNKHOUSE: Vector3(0.75, 2.12, 0), Defs.HUT: Vector3(-0.35, 1.66, 0), Defs.HOUSE: Vector3(-0.93, 2.3, 0), Defs.PUBLIC_HOUSE: Vector3(-0.59, 2.08, 0)}  ## Where smoke leaves a home in winter, or a public house.
const FLAT: Array[String] = [Defs.FIELD, Defs.LUMBER_CAMP]  ## Nothing to click on but the ground.


## One building as drawn.
class Drawn:
	var kind := ""
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var lumber := MeshInstance3D.new()  ## Waiting to be built in, or landed.
	var fire: Node3D
	var blaze: Node3D  ## Its roof burning.
	var bars: Node3D  ## Across the way in, while it is closed.
	var corn: Array[MeshInstance3D] = []  ## One for each tile of a field.
	var flames: Dictionary[Vector2i, Node3D] = {}  ## Those in it that burn.
	var ground: MeshInstance3D  ## The dug soil and the fence of a farm,
	var ground_look := 0  ## and what it was made for.
	var look := ""
	var logs := 0
	var faint := 0.0  ## See choose().
	var worn := 0  ## As it is drawn. See Repairs.


const ALL := 1 << 40
const BARS_OUT := 0.22  ## How far before a building they stand.
const RUIN := 0.7  ## How much of a building is left when it is one.
const POINTED_OUT := Color(Palette.CHOSEN, 0.9)

var unseen: Array[Rect2i] = []  ## New sites whose pegs haven't hit the ground yet.
var drawn: Dictionary[int, Drawn] = {}
var lying_until := ALL  ## The id of the first body not to show yet, as a fight is still going on round it.
const GIVER := Palette.NEWS
const TINT := preload("res://scripts/view/map/tint.gdshader")
const TINTED := 0.3
const HIDES_BEHIND := 7  ## Cells that a tall building could hide.
const SHAPES_KEPT := 400
const FAINT := 0.5  ## How see-through what stands before the chosen building is.
const FADES := 4.0  ## How fast it gets so, a second.

var _harmful := _tint(Palette.BAD)  ## What makes people sick, while it is showing that.
var _givers := _tint(GIVER)  ## What gives the thing that the map is showing.
var _chosen := HiddenLook.round_it(HiddenLook.CHOSEN, Palette.CHOSEN, Palette.RIM)
var _shapes: Dictionary[Mesh, TriangleMesh] = {}
var hidden := HiddenLook.over(HiddenLook.BUILDING, POINTED_OUT)

var _land: LandView
var _models: BuildingModels
var _noise: Texture2D
var _piles: Dictionary[Vector3i, MeshInstance3D] = {}
var _corn: Dictionary[String, ArrayMesh] = {}
var _bulwarks: Dictionary[int, Drawn] = {}  ## Only the boards before those that are shut. palisade_view.gd draws the rest.
var _barred: ArrayMesh  ## See _bar().
var _bodies: Dictionary[String, ArrayMesh] = {}
var _boards := 0  ## Loads of clapboard, the same.
var _staves := 0  ## Made, and waiting for a ship.
var _dead: Dictionary[int, MeshInstance3D] = {}  ## The bodies lying unburied, by their ids.
var _shroud: ArrayMesh
var _wrecks: Dictionary[Vector3i, MeshInstance3D] = {}  ## Broken barrels, by what the sim calls them.
var _wreck: ArrayMesh
var _ashes: Array[MeshInstance3D] = []


func setup(land: LandView, models: BuildingModels, noise: Texture2D) -> void:
	_land = land
	_models = models
	_noise = noise


func show_state(sim: Colony) -> void:
	var there: Dictionary[int, bool] = {}
	for building in sim.buildings:
		if building.kind in [Defs.PALISADE, Defs.BULWARK]:  # See palisade_view.gd.
			if building.kind == Defs.BULWARK:
				_show_bulwark(sim, building)
			continue
		there[building.id] = true
		if drawn.has(building.id) and drawn[building.id].kind != building.kind:  # A cook fire made into a kitchen.
			drawn[building.id].root.queue_free()
			drawn.erase(building.id)
		if not drawn.has(building.id):
			drawn[building.id] = _raise(building)
		_show(sim, building, drawn[building.id])
		drawn[building.id].root.visible = unseen.is_empty() or building.rect() not in unseen
	for id: int in drawn.keys():
		if not there.has(id):
			drawn[id].root.queue_free()
			drawn.erase(id)
	for id: int in _bulwarks.keys():
		if sim.building_by_id(id) == null:
			_bulwarks[id].root.queue_free()
			_bulwarks.erase(id)


func _show_bulwark(sim: Colony, building: Building) -> void:
	var is_shut := sim.picks_work and building.is_shut()
	if not _bulwarks.has(building.id):
		if not is_shut:
			return
		var made := Drawn.new()
		made.root.position = middle_of(building.rect())
		add_child(made.root)
		_bulwarks[building.id] = made
	_bar(building, _bulwarks[building.id], is_shut, Vector2(2, 2))


## The dead lying where they fell. Whoever is carrying one is drawn with it.
func show_dead(sim: Colony) -> void:
	var lying: Dictionary[int, Vector2i] = {}
	for body in sim.bodies:
		if body.id >= lying_until:
			continue
		var carrier := sim.settler_by_id(body.carrier)
		if carrier == null or carrier.carrying != B.Good.BODY:
			lying[body.id] = body.cell
	for id: int in _dead.keys():
		if not lying.has(id):
			_dead[id].queue_free()
			_dead.erase(id)
	if _shroud == null:
		_shroud = _models.shroud(false)
	for id in lying:
		if not _dead.has(id):
			_dead[id] = MeshInstance3D.new()
			_dead[id].mesh = _shroud
			_dead[id].rotation.y = absi(hash(id)) % 6 * 0.5
			add_child(_dead[id])
		_dead[id].position = _land.place(Vector2(lying[id]))


## The barrels thieves broke open, where they ate.
func show_wrecks(sim: Colony) -> void:
	for key: Vector3i in _wrecks.keys():
		if not sim.wrecks.has(key):
			_wrecks[key].queue_free()
			_wrecks.erase(key)
	if _wreck == null:
		_wreck = _models.broken_barrel()
	for key in sim.wrecks:
		if not _wrecks.has(key):
			_wrecks[key] = MeshInstance3D.new()
			_wrecks[key].mesh = _wreck
			_wrecks[key].position = _land.place(Vector2(key.x, key.y)) + Vector3(0.2, 0, -0.15)
			_wrecks[key].rotation.y = absi(hash(key)) % 7 * 0.9
			add_child(_wrecks[key])


## Black ground and charred posts, where a building burned and nothing stands yet.
func show_ashes(sim: Colony) -> void:
	for old in _ashes:
		old.queue_free()
	_ashes.clear()
	for each in sim.ashes:
		var rect := Rect2i(each[0], each[1], each[2], each[3])
		if sim.buildings.any(func(other: Building) -> bool: return other.rect().intersects(rect)):
			continue
		var made := MeshInstance3D.new()
		made.mesh = _models.ashes(Vector2(rect.size))
		made.position = middle_of(rect)
		add_child(made)
		_ashes.append(made)


## Flames all along the ridge, and a great deal of black smoke.
func _set_alight(building: Building) -> Node3D:
	var made := Node3D.new()
	var size := Vector2(building.rect().size)
	var is_long := size.x >= size.y
	var most := maxf(size.x, size.y)
	var count := int(most * 2.0)
	for i in count:
		var along := (i + 0.5) / count * most - most / 2.0
		var aside := (0.35 if i % 2 == 0 else -0.35) * minf(size.x, size.y) * 0.6
		var at := Vector3(along, 0.0, aside) if is_long else Vector3(aside, 0.0, along)
		var flames := fire(at + Vector3.UP * (0.95 + i % 3 * 0.22), 2.2 + i % 3 * 0.5, at + Vector3.UP * 1.7)
		var smoke: CPUParticles3D = flames.get_child(1)
		smoke.color_ramp.set_color(0, Color(0.10, 0.09, 0.09, 0.55))
		smoke.color_ramp.set_color(1, Color(0.25, 0.25, 0.26, 0.0))
		made.add_child(flames)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.50, 0.16)
	glow.light_energy = 3.0
	glow.omni_range = most + 2.0
	glow.position.y = 1.8
	made.add_child(glow)
	return made


func show_piles(sim: Colony) -> void:
	for key: Vector3i in _piles.keys():
		if not sim.piles.has(key):
			_piles[key].queue_free()
			_piles.erase(key)
	for key in sim.piles:
		if not _piles.has(key):
			_piles[key] = MeshInstance3D.new()
			_piles[key].position = _land.place(Vector2(key.x, key.y))
			_piles[key].rotation.y = absi(hash(key)) % 4 * 0.4
			add_child(_piles[key])
		_piles[key].mesh = _pile(key.z, sim.piles[key])


## Where the middle of an area is, on the ground.
func middle_of(rect: Rect2i) -> Vector3:
	return _land.place(Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0)


## The buildings whose walls or roofs this line from the camera meets, as "building" and how "far" along it, the nearest first. The
## flat ones are left out.
func hit_by(among: Array[Building], from: Vector3, along: Vector3) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for building in among:
		if building.kind in FLAT or not drawn.has(building.id) or building.progress() < 0.3 and not building.done:
			continue
		var body := drawn[building.id].body
		var turned := body.global_transform.affine_inverse()
		var start := turned * from
		var way := turned.basis * along
		if body.mesh == null or body.get_aabb().intersects_ray(start, way) == null:
			continue
		var hit := _shape(body.mesh).intersect_ray(start, way)
		if not hit.is_empty():
			found.append({"building": building, "far": start.distance_to(hit["position"])})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["far"] < b["far"])
	return found


## The triangles of a building's model, for finding what is clicked. Worked out once for each.
func _shape(mesh: Mesh) -> TriangleMesh:
	if not _shapes.has(mesh):
		if _shapes.size() > SHAPES_KEPT:
			_shapes.clear()
		_shapes[mesh] = mesh.generate_triangle_mesh()
	return _shapes[mesh]


## The buildings that stand in front of one, and hide some of it.
func in_front_of(sim: Colony, building: Building, camera: Camera3D) -> Array[int]:
	var found: Array[int] = []
	if not drawn.has(building.id) or building.kind in FLAT:
		return found
	var body := drawn[building.id].body
	var box := body.global_transform * body.get_aabb()
	var near := sim.buildings.filter(func(each: Building) -> bool: return each != building and each.rect().grow(HIDES_BEHIND).intersects(building.rect()))
	for x in 5:
		for y in 3:
			for z in 5:
				var at := box.position + box.size * Vector3(x / 4.0, y / 2.0, z / 4.0)
				var from := camera.project_ray_origin(camera.unproject_position(at))
				for hit in hit_by(near, from, -camera.global_basis.z):
					if hit["far"] < from.distance_to(at) - 0.3 and hit["building"].id not in found:
						found.append(hit["building"].id)
	return found


## The one that is chosen has a thick line all round it, over everything, and whatever is before it is faint.
func choose(id: int, before: Array[int]) -> void:
	for each: int in drawn:
		var body := drawn[each].body
		if each == id:
			body.material_overlay = _chosen
		var faint := FAINT if each in before else 0.0
		if drawn[each].faint != faint:
			drawn[each].faint = move_toward(drawn[each].faint, faint, get_process_delta_time() * FADES)
			body.set_instance_shader_parameter("faint", drawn[each].faint)


## Draws a line round these buildings wherever trees hide them, and round no others but those that are tinted: green for the ones that
## the chosen building helps, and red for those that it harms.
func point_out(ids: Array[int], givers: Array[int] = [], harmful: Array[int] = []) -> void:
	for id: int in drawn:
		drawn[id].body.material_overlay = _harmful if id in harmful else _givers if id in givers else hidden if id in ids else null


static func _tint(color: Color) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = TINT
	made.render_priority = -1  # Before the sea and the mist, so that it never changes places with them.
	made.set_shader_parameter("color", Color(color, TINTED))
	made.next_pass = HiddenLook.over(HiddenLook.BUILDING, color)
	return made


## A field as it lies on the land, dug as far as `dug`.
func field_at(rect: Rect2i, dug: int, in_rows := false) -> ArrayMesh:
	if _land.map.is_level(rect):
		return _body(Defs.FIELD, dug, 0)
	return _models.field_on(_lift(rect), dug, in_rows)


## The pegs round where a building will go.
func pegs(rect: Rect2i) -> ArrayMesh:
	return _models.pegs(Vector2(rect.size), _lift(rect))


func rope_fence(rect: Rect2i) -> ArrayMesh:
	return _models.rope_fence(Vector2(rect.size), _lift(rect))


## How much higher the land is at a point of an area than in its middle.
func _lift(rect: Rect2i) -> Callable:
	var middle := middle_of(rect)
	return func(x: float, z: float) -> float: return _land.height_at(Vector2(middle.x + x, middle.z + z)) - middle.y


## A model of a kind of building, finished.
func finished(kind: String) -> ArrayMesh:
	return _body(kind, 16 if kind == Defs.FIELD else BuildingModels.STAGES, {Defs.LUMBER_CAMP: 12, Defs.LANDING: 8, Defs.OUTPOST: 16, Defs.SMOKEHOUSE: 6, Defs.TAR_KILN: 4, Defs.COOPERAGE: 4, Defs.WORKSHOP: 6, Defs.WATER_HOUSE: BuildingModels.CASKS, Defs.DIGGINGS: 3, Defs.CLAPBOARD_YARD: 5}.get(kind, 0))


## The way a building faces, in radians, which the player chose. A fishing stage reaches out to its spot.
func facing(building: Building) -> float:
	if building.kind != Defs.FISHING_STAGE:
		return building.facing * PI / 2.0
	var out := Vector2(building.spot) - building.middle()
	if absf(out.x) >= absf(out.y):
		return 0.0 if out.x > 0.0 else PI
	return -PI / 2.0 if out.y > 0.0 else PI / 2.0


func _raise(building: Building) -> Drawn:
	var made := Drawn.new()
	made.kind = building.kind
	made.root.position = middle_of(building.rect())
	made.body.rotation.y = facing(building)
	made.root.add_child(made.body)
	made.root.add_child(made.lumber)
	var size := Vector2(building.rect().size)
	made.lumber.position = Vector3(size.x / 2.0 - 0.3, 0, size.y / 2.0 + 0.15)
	if building.kind == Defs.LANDING:  # Beside the tent, clear of the barrels.
		made.lumber.position = Vector3(-0.55, 0, size.y / 2.0 + 0.45)
	if building.kind == Defs.COOK_FIRE:
		made.fire = fire()
		made.body.add_child(made.fire)
	if building.kind == Defs.KITCHEN:  # In the oven's mouth, and out of its chimney.
		made.fire = fire(Vector3(1.20, 0.17, 0.68), 0.42, Vector3(1.10, 1.6, -0.34))
		made.body.add_child(made.fire)
	if building.kind == Defs.SMOKEHOUSE:  # Out of the sight of anyone, but for the smoke.
		made.fire = fire(Vector3(0, 0.10, 0), 0.3, Vector3(0, 1.5, 0))
		var smoke: CPUParticles3D = made.fire.get_child(1)
		smoke.amount = 26
		smoke.color_ramp.set_color(0, Color(0.42, 0.42, 0.43, 0.55))
		made.body.add_child(made.fire)
	if building.kind == Defs.TAR_KILN:  # Thick and black, out of the top.
		made.fire = fire(Vector3(0, 0.5, 0), 0.3, Vector3(0, 0.95, 0))
		var smoke: CPUParticles3D = made.fire.get_child(1)
		smoke.amount = 30
		smoke.color_ramp.set_color(0, Color(0.16, 0.15, 0.15, 0.6))
		made.body.add_child(made.fire)
	if building.kind == Defs.HOMESTEAD:
		made.fire = fire(Vector3.ZERO, 0.0, BuildingModels.HOMESTEAD_CHIMNEY)
		made.fire.get_child(0).hide()
		made.body.add_child(made.fire)
	if CHIMNEYS.has(building.kind):  # Its smoke, and its light in the windows. See Winter.
		made.fire = fire(Vector3.ZERO, 0.0, CHIMNEYS[building.kind])
		made.fire.get_child(0).hide()
		var light := MeshInstance3D.new()
		light.mesh = _models.hearth_light(building.kind)
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.fire.add_child(light)
		made.body.add_child(made.fire)
	if building.is_farm():
		made.ground = MeshInstance3D.new()
		made.root.add_child(made.ground)
	elif building.is_field():
		_lay_tiles(made, WorldMap.cells_in(building.rect()))
	add_child(made.root)
	return made


## Somewhere for a crop to stand, for each of these cells.
func _lay_tiles(made: Drawn, cells: Array) -> void:
	for tile in made.corn:
		tile.queue_free()
	made.corn.clear()
	for cell: Vector2i in cells:
		var tile := MeshInstance3D.new()
		tile.position = _land.place(Vector2(cell)) - made.root.position
		var rise := Vector2.ZERO  # It leans with the land, but the stalks stay upright.
		for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			rise += way * (_land.height_at(Vector2(cell) + way * 0.4) - _land.height_at(Vector2(cell) - way * 0.4)) / 0.8
		tile.basis = Basis(Vector3(1, rise.x, 0), Vector3.UP, Vector3(0, rise.y, 1))
		made.root.add_child(tile)
		made.corn.append(tile)


## The soil that has been dug, and the fence, which goes up with the barn.
func _show_land(sim: Colony, farm: Building, made: Drawn) -> void:
	var dug: Array[Vector2i] = []
	if farm.done:
		dug = Farms.dug(farm)
	var worn := 1.0 - farm.crop.strength() / 100.0
	var now := hash([dug, farm.land.keys(), farm.sown.keys(), farm.burnt.keys(), farm.done, farm.crop.strength(), farm.crop.has_scarecrow])
	if now == made.ground_look:
		return
	made.ground_look = now
	var fenced := farm.ground().filter(func(cell: Vector2i) -> bool: return not sim.map.is_water(cell)) if farm.done and not farm.land.is_empty() else []
	made.ground.mesh = _models.farm_land(dug, fenced, farm.rect(), _lift(farm.rect()), worn, farm.burnt, farm.crop.has_scarecrow) if not fenced.is_empty() else null
	_lay_tiles(made, farm.sown.keys())


func _show(sim: Colony, building: Building, made: Drawn) -> void:
	_staves = sim.staves
	_boards = sim.clapboard
	var look_kind := building.kind
	var stage := BuildingModels.STAGES if building.done else int(building.progress() * BuildingModels.STAGES)
	if building.upgrading:
		look_kind = Defs.BECOMES[building.kind]
		stage = int(Upgrades.progress(building) * BuildingModels.STAGES)
	if building.is_ruin():
		stage = int(BuildingModels.STAGES * RUIN)
	if building.is_farm():
		_show_land(sim, building, made)
	elif building.is_field():
		stage = 16 if building.done else int(building.progress() * 16)
	var look := "%s %d %d" % [look_kind, stage, _goods(sim, building)]
	if look != made.look:
		made.look = look
		made.body.mesh = field_at(building.rect(), stage, building.crop.on_hill) if building.kind == Defs.FIELD else _body(look_kind, stage, _goods(sim, building))
	if made.worn != building.wear:
		made.worn = building.wear
		made.body.set_instance_shader_parameter("worn", building.wear / float(Repairs.FULL))
	var loads := building.amount(B.Good.TIMBER) if building.kind == Defs.LANDING or building.dismantling and building.kind != Defs.LUMBER_CAMP else building.timber_unused()
	var logs := mini(ceili(loads / LOADS_PER_LOG), 9)
	if logs != made.logs:
		made.logs = logs
		made.lumber.mesh = _models.pile(true, false, logs) if logs > 0 else null
	if made.fire != null:
		var is_tended := building.cooked > 0 or not sim.workers_at(building.id).is_empty()
		if building.kind == Defs.SMOKEHOUSE:
			is_tended = Smoking.can_smoke(building)
		if building.kind == Defs.TAR_KILN:
			is_tended = is_tended and building.amount(B.Good.STUMP) > 0
		if CHIMNEYS.has(building.kind):
			is_tended = not building.is_cold and Winter.burns(building, sim.day()) > 0 and Winter.is_lived_in(sim, building)
		if building.kind == Defs.PUBLIC_HOUSE:
			is_tended = Needs.is_kept(sim, building)
		made.fire.visible = building.done and not building.is_shut() and is_tended and not building.upgrading
	var is_lit_now := sim.war.battle != null and sim.war.battle.lit.has(building.id)  # Raiders have just set it alight.
	var is_alight := is_lit_now or Fire.is_alight(sim, building)
	if is_alight and made.blaze == null:
		made.blaze = _set_alight(building)
		made.root.add_child(made.blaze)
	elif made.blaze != null and building.is_ruin() and not is_alight:  # What is left of it has burned out.
		made.blaze.queue_free()
		made.blaze = null
	_bar(building, made, sim.picks_work and building.is_shut())
	if building.is_farm():
		_show_burning(building, made)
	if building.is_field() and building.done:
		_show_corn(building, made)
	elif building.dismantling:
		for tile in made.corn:
			tile.mesh = null


## Boards across the way in, and a sign, before and behind a building, so that one of them shows whichever way the map is
## turned.
func _bar(building: Building, made: Drawn, is_shut: bool, size := Vector2(Defs.size_of(building.kind))) -> void:
	if is_shut and made.bars == null:
		made.bars = Node3D.new()
		made.bars.rotation.y = building.facing * PI / 2.0
		made.root.add_child(made.bars)
		if _barred == null:
			_barred = _models.barred_way()
		var lift := _lift(building.rect())
		for side: float in [-1.0, 1.0]:
			var stand := MeshInstance3D.new()
			stand.mesh = _barred
			var at := Vector3(0, 0, side * (size.y / 2.0 + BARS_OUT))
			var there := made.bars.basis * at
			at.y = lift.call(there.x, there.z)
			stand.position = at
			made.bars.add_child(stand)
			for face: float in [0.0, PI]:
				var words := Label3D.new()
				words.text = "CLOSED"
				words.font_size = 64
				words.outline_size = 0
				words.pixel_size = 0.0038
				words.modulate = Color(0.16, 0.05, 0.03)
				words.double_sided = false
				words.alpha_cut = Label3D.ALPHA_CUT_DISCARD
				words.rotation.y = face
				words.position = Vector3(0, 0.90, 0.035 if face == 0.0 else -0.035)
				stand.add_child(words)
	if made.bars != null:
		made.bars.visible = is_shut


## A fire on each square of a crop that burns.
func _show_burning(farm: Building, made: Drawn) -> void:
	for cell: Vector2i in made.flames.keys():
		if not farm.alight.has(cell):
			made.flames[cell].queue_free()
			made.flames.erase(cell)
	for cell in farm.alight:
		if not made.flames.has(cell):
			var flames := fire(Vector3(0, 0.35, 0), 1.7, Vector3(0, 0.8, 0))
			flames.position = _land.place(Vector2(cell)) - made.root.position
			made.root.add_child(flames)
			made.flames[cell] = flames


func _show_corn(field: Building, made: Drawn) -> void:
	var looks := CornLook.looks(field)
	var is_weedy := CornLook.is_weedy(field)
	var is_parched := field.crop.state == Crop.State.GROWING and field.crop.days * 5 > field.crop.grow_days()
	is_parched = is_parched and field.crop.rain() < DRY_ENOUGH_TO_SHOW
	for i in looks.size():
		var variant := i * 7 % CORN_VARIANTS
		var key := "%d %d %s %s %d" % [field.crop.kind, looks[i], is_weedy, is_parched, variant]
		if not _corn.has(key):
			_corn[key] = _models.corn(looks[i], is_weedy, is_parched, variant, field.crop.kind)
		made.corn[i].mesh = _corn[key]


## How many barrels, baskets or logs to show with a building.
## With BuildingModels.CABIN more if there is a cabin beside it.
func _goods(sim: Colony, building: Building) -> int:
	return _goods_there(sim, building) + (BuildingModels.CABIN if building.has_cabin() else 0) + (BuildingModels.WEIR if building.has_weir else 0)


func _goods_there(sim: Colony, building: Building) -> int:
	match building.kind:
		Defs.LANDING:
			return clampi(ceili(building.food() / float(BARRELS_SHOWN)), 0, 24)
		Defs.STOREHOUSE:  # A third full, two thirds, or full.
			return mini(3, ceili(3.0 * building.slots_taken() / building.def()["slots"])) if building.done or building.dismantling else 0
		Defs.LUMBER_CAMP:
			return clampi(ceili(building.amount(B.Good.TIMBER) / LOADS_PER_LOG), 0, 18)
		Defs.COOK_FIRE:
			return clampi(ceili(building.food() / 3.0), 0, 4)
		Defs.KITCHEN:
			return clampi(ceili(building.food() / 6.0), 0, 4) if building.done else 0
		Defs.FISHING_STAGE:
			return clampi(ceili(building.food() / 2.0), 0, 6)
		Defs.OUTPOST:
			return clampi(ceili(building.food() / 3.0), 0, 20)
		Defs.GRAVEYARD:
			return building.graves
		Defs.HUNTING_CAMP:
			return clampi(building.food(), 0, 6)
		Defs.SMOKEHOUSE:
			return clampi(building.food(), 0, 6) if building.done else 0
		Defs.TAR_KILN:  # Barrels of it.
			return clampi(ceili(sim.tar / 5.0), 0, 4) if building.done else 0
		Defs.DIGGINGS:  # Heaps of ore.
			return clampi(sim.ship.ore / 4, 0, 4) if building.done else 0
		Defs.CLAPBOARD_YARD:  # Stacks of boards, the first as soon as there are any.
			return clampi(ceili(_boards / 5.0), 0, 8) if building.done else 0
		Defs.WELL:  # Whether it is lined with stone.
			return int(building.fitted)
		Defs.CHAPEL:  # Whether it has bells.
			return int(building.done and (building.fitted or not sim.picks_work))
		Defs.HOMESTEAD:  # What is growing: 0 in winter, then sprouts, tall, ripe and stubble.
			return [0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 0, 0][int(Calendar.date(sim.day())["month"]) - 1] if building.done else 0
		Defs.BUNKHOUSE, Defs.HUT:  # What its walls are made of.
			return int(building.boarded) + int(building.bricked)
		Defs.WORKSHOP:  # Lumber by the saw pit, only for looks: what they fix things with goes straight there.
			return 4 if building.done else 0
		Defs.COOPERAGE:  # Stacks of staves.
			return clampi(ceili(_staves / 7.0), 0, 6) if building.done else 0
		Defs.WATER_HOUSE:  # Casks with water in them.
			return ceili(building.amount(B.Good.WATER) * BuildingModels.CASKS / float(B.WATER_HOUSE_HOLDS)) if building.done else 0
	return 0


func _body(kind: String, stage: int, goods: int) -> ArrayMesh:
	var key := "%s %d %d" % [kind, stage, goods]
	if not _bodies.has(key):
		_bodies[key] = _models.building(kind, stage, goods)
	return _bodies[key]


func _pile(good: int, count: int) -> ArrayMesh:
	var is_timber := good == B.Good.TIMBER
	if good in B.TOOLS:
		return _models.dropped_tool(good)
	return _models.pile(is_timber, good in [B.Good.CORN, B.Good.SEED, B.Good.VEGETABLES, B.Good.WHEAT], mini(count if is_timber else ceili(count / 2.0), 9 if is_timber else 4))


## Flames, and smoke drifting off them.
func fire(at := Vector3(0, 0.27, 0), scale_by := 1.0, smoke_at := Vector3(0, 0.6, 0)) -> Node3D:
	var made := Node3D.new()
	var flame := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(0.46, 0.50) * scale_by
	flame.mesh = card
	flame.position = at
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hot := ShaderMaterial.new()
	hot.shader = preload("res://scripts/view/map/flame.gdshader")
	hot.set_shader_parameter("noise", _noise)
	hot.render_priority = 1
	flame.material_override = hot
	made.add_child(flame)
	var smoke := CPUParticles3D.new()
	var puff := QuadMesh.new()
	puff.size = Vector2(0.42, 0.42)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.vertex_color_use_as_albedo = true
	haze.render_priority = 1  # After the sea, which would be drawn over it.
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	haze.albedo_texture = soft_spot()
	puff.material = haze
	smoke.mesh = puff
	smoke.position = smoke_at
	smoke.amount = 14
	smoke.lifetime = 4.5
	smoke.preprocess = 4.5  # Puffs that haven't begun to rise are black.
	smoke.direction = Vector3(0.35, 1.0, 0.1)
	smoke.spread = 9.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 0.42
	smoke.initial_velocity_max = 0.60
	var growing := Curve.new()
	growing.max_value = 3.0
	growing.add_point(Vector2(0.0, 0.5))
	growing.add_point(Vector2(1.0, 2.6))
	smoke.scale_amount_curve = growing
	var fading := Gradient.new()
	fading.set_color(0, Color(0.55, 0.55, 0.55, 0.34))
	fading.set_color(1, Color(0.75, 0.76, 0.78, 0.0))
	smoke.color_ramp = fading
	made.add_child(smoke)
	return made


func soft_spot() -> GradientTexture2D:
	var spot := GradientTexture2D.new()
	spot.width = 32
	spot.height = 32
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	spot.gradient = Gradient.new()
	spot.gradient.set_color(0, Color.WHITE)
	spot.gradient.set_color(1, Color(1, 1, 1, 0))
	return spot
