extends Node3D
## The shallop, moored by the landing place or out with a party in it, who sit two by two.

const Battle := preload("res://scripts/sim/battle.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const ShallopModel := preload("res://scripts/view/map/shallop_model.gd")

const TURNS := 5.0  ## How fast it comes round to where it is going.
const FIRST_BENCH := 0.77  ## Where the foremost two sit, toward the bow.
const BENCHES := 0.21  ## From each two to the next.
const ASIDE := 0.13
const SEAT := 0.11  ## How high they sit.

var shallop := MeshInstance3D.new()
var _moored: ArrayMesh
var _under_way: ArrayMesh
var _before := Vector2.INF
var _heading := 0.0


func setup(wood: Material) -> void:
	_moored = ShallopModel.make(wood, false)
	_under_way = ShallopModel.make(wood, true)
	shallop.hide()
	add_child(shallop)


func remember_positions(sim: Colony) -> void:
	_before = _place(sim)


func show_state(sim: Colony, between: float, delta: float, speed: float) -> void:
	var out := Boats.party_in_it(sim)
	shallop.visible = Boats.is_ready(sim) and (out == null or not out.is_beyond())
	if not shallop.visible:
		_before = Vector2.INF
		return
	var now := _place(sim)
	if _before == Vector2.INF or _before.distance_to(now) > 3.0:
		_before = now
	var party := _party(sim)
	var way := now - _before
	var facing := _heading
	if party == null:
		var along := sim.map.leftward()
		facing = atan2(-along.y, along.x)
	elif way.length() > 0.001:
		facing = atan2(-way.y, way.x)
	_heading = lerp_angle(_heading, facing, clampf(delta * TURNS * maxf(speed, 1.0), 0.0, 1.0)) if party != null else facing
	shallop.mesh = _under_way if party != null and party.phase != Expedition.Phase.THERE else _moored
	var at := _before.lerp(now, between)
	var time := Time.get_ticks_msec() * 0.001
	shallop.position = Vector3(at.x, LandView.SEA_LEVEL + 0.02 + sin(time * 1.3) * 0.015, at.y)
	shallop.rotation = Vector3(sin(time * 1.1) * 0.03, _heading, sin(time * 0.8) * 0.02)


## Where someone sits in it, or null if they aren't in it.
func seat_of(sim: Colony, settler: Settler) -> Variant:
	if settler.site >= 0 or not Boats.is_afloat(sim, settler):
		return null
	if sim.war.battle != null and sim.war.battle.men.any(func(man: Battle.Man) -> bool: return man.id == settler.id):
		return null  # Ashore, fighting.
	var place := Boats.party_in_it(sim).members.find(settler.id)
	var bench := Vector3(FIRST_BENCH - (place / 2) * BENCHES, SEAT, ASIDE * (1.0 if place % 2 == 0 else -1.0))
	return shallop.transform * bench


## Whether someone has gone in it past the edge of the map.
static func is_out_of_sight(sim: Colony, settler: Settler) -> bool:
	return settler.site < 0 and Boats.is_afloat(sim, settler) and Boats.party_in_it(sim).is_beyond()


## The way they face, as a turn of their own.
func facing() -> float:
	return _heading + PI / 2.0


func _party(sim: Colony) -> Expedition:
	var party := Boats.party_in_it(sim)
	return party if party != null and party.is_out() else null


func _place(sim: Colony) -> Vector2:
	var party := _party(sim)
	if party != null:
		var first := sim.settler_by_id(party.members[0]) if not party.members.is_empty() else null
		if first != null:
			return first.pos
	return Vector2(Boats.mooring(sim))
