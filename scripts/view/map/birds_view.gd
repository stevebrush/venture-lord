extends Node3D
## Turkey vultures, circling high over the dead who have lain unburied since the day
## before. They are seen from a long way off, as they were.

const B := preload("res://scripts/sim/balance.gd")
const Body := preload("res://scripts/sim/body.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")

const GATHER := 8.0  ## Bodies closer than this share one set of birds.
const MOST_FLOCKS := 6
const HIGH := 2.6  ## How far up they circle. Seen from above at a slant, higher would look farther off.
const FEATHERS := Color(0.035, 0.028, 0.024)
const QUILLS := Color(0.16, 0.15, 0.14)  ## The pale undersides of the flight feathers.
const HEAD := Color(0.42, 0.06, 0.04)

var _land: LandView
var _mesh := ArrayMesh.new()
var _birds: Array[MeshInstance3D] = []
var _time := 0.0


func setup(land: LandView) -> void:
	_land = land
	var maker := Maker.new()
	maker.tube([[-0.20, 0.012, 0.012], [-0.10, 0.045, 0.040], [0.06, 0.050, 0.045], [0.16, 0.022, 0.022]], 7, FEATHERS, Basis(Vector3.RIGHT, PI / 2.0))
	maker.box(Vector3(0, 0, 0.20), Vector3(0.04, 0.035, 0.07), HEAD)
	maker.box(Vector3(0, -0.005, -0.24), Vector3(0.14, 0.012, 0.12), FEATHERS)  # The tail.
	for side: float in [-1.0, 1.0]:
		# The wings held up in a shallow V, as they glide.
		var lift := Basis(Vector3.BACK, side * 0.22)
		maker.box(lift * Vector3(side * 0.27, 0, 0), Vector3(0.48, 0.016, 0.20), FEATHERS, lift)
		maker.box(lift * Vector3(side * 0.30, -0.006, -0.085), Vector3(0.44, 0.012, 0.07), QUILLS, lift)
		maker.box(lift * Vector3(side * 0.56, 0, -0.02), Vector3(0.12, 0.012, 0.14), FEATHERS, lift)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	maker.finish(_mesh, material)


## `speed` is 0 while the game is paused, when they hang where they are.
func show_state(sim: Colony, delta: float, speed: float) -> void:
	if speed > 0.0:
		_time += delta
	var flocks := _flocks(sim)
	var count := 0
	for flock: Dictionary in flocks:
		var middle: Vector2 = flock["middle"]
		var ground := _land.place(middle).y
		for i: int in flock["birds"]:
			if count == _birds.size():
				var bird := MeshInstance3D.new()
				bird.mesh = _mesh
				add_child(bird)
				_birds.append(bird)
			var bird := _birds[count]
			count += 1
			var phase: float = i * TAU / int(flock["birds"]) + middle.x * 0.37
			var radius := 2.0 + i * 0.55
			var turning := 0.32 - i * 0.04  # The wider their circle, the slower they go round.
			var angle := phase + _time * turning
			var at := middle + Vector2(cos(angle), sin(angle)) * radius
			bird.position = Vector3(at.x, ground + HIGH + i * 0.3 + sin(_time * 0.5 + i) * 0.15, at.y)
			var ahead := Vector2(-sin(angle), cos(angle))  # Round anticlockwise.
			bird.basis = Basis(Vector3.UP, atan2(ahead.x, ahead.y)) * Basis(Vector3.BACK, -0.30)  # Banked into the turn.
			bird.visible = true
	for i in range(count, _birds.size()):
		_birds[i].visible = false


## The bodies, gathered into flocks: where each circles, and how many birds.
func _flocks(sim: Colony) -> Array[Dictionary]:
	var flocks: Array[Dictionary] = []
	for body: Body in sim.bodies:
		var carrier := sim.settler_by_id(body.carrier)
		if body.died >= sim.day() or carrier != null and carrier.carrying == B.Good.BODY:
			continue
		var joined := false
		for flock in flocks:
			if Vector2(body.cell).distance_to(flock["first"]) < GATHER:
				flock["bodies"] += 1
				flock["sum"] += Vector2(body.cell)
				joined = true
				break
		if not joined and flocks.size() < MOST_FLOCKS:
			flocks.append({"first": Vector2(body.cell), "sum": Vector2(body.cell), "bodies": 1})
	for flock in flocks:
		flock["middle"] = flock["sum"] / flock["bodies"]
		flock["birds"] = mini(2 + flock["bodies"], 5)
	return flocks
