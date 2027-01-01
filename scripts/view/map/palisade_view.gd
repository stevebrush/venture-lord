extends Node3D
## The palisades, going up a post at a time, and where one would go while the player draws it.

const Approach := preload("res://scripts/sim/approach.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Eye := preload("res://scripts/view/map/eye.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WarModels := preload("res://scripts/view/map/war_models.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const VARIANTS := 4
const STEPS_NEARER := 5  ## Half cells that its top hides behind it.
const SWINGS := 3.0  ## How fast the gates turn.
const LOADS_PER_LOG := 4.0
## A wall that is only drawn, as a pale likeness of itself.
const DRAWN := Color(Palette.CHOSEN, 0.72)
const IN_TREES := Color(Palette.POOR, 0.80)  ## A tree would be cut down for it.
const WRONG := Color(Palette.BAD, 0.90)  ## It can't go here.
const KNOB := Palette.NEWS
const KNOB_HELD := Palette.CHOSEN
const KNOB_AT := 0.34  ## Over the top of the wall.

## One color all over, given for each part, and still lit by the sun.
const TINTED := """
shader_type spatial;
render_mode cull_back;
varying vec4 tint;
void vertex() {
	tint = INSTANCE_CUSTOM;
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
	EMISSION = tint.rgb * 0.10;
}
"""

var _land: LandView
var _models: BuildingModels
var _parts: Dictionary[String, MultiMeshInstance3D] = {}
var _leaves: Array[MeshInstance3D] = []  ## Two for each gate, which know their gate's "cell" and how far it is "shut".
var _leaf: ArrayMesh = null
var _piles: Dictionary[int, MeshInstance3D] = {}  ## Lumber waiting, by the wall's id.
var _piles_at: Dictionary[int, Vector2] = {}
var _shown := ""
var _plan: Dictionary[String, MultiMeshInstance3D] = {}  ## What is only drawn, with a color for each part.
var _knobs := MultiMeshInstance3D.new()  ## At the corners of that, to take hold of.
var _planned := []
var hidden := 0  ## The id of a wall that is being changed, and is drawn as a plan instead.


func setup(land: LandView, models: BuildingModels) -> void:
	_land = land
	_models = models
	for name: String in ["wall0", "wall1", "wall2", "wall3", "half", "corner", "bulwark", "gate", "trench", "burned", "cannon", "flag", "target"]:
		var maker := Maker.new()
		match name:
			"corner":
				WarModels.corner(maker)
			"half":
				WarModels.half_wall(maker)
			"bulwark":
				WarModels.bulwark(maker)
			"gate":
				WarModels.gate_frame(maker)
			"trench":
				WarModels.trench(maker)
			"burned":
				WarModels.burned_bulwark(maker)
			"cannon":
				WarModels.cannon(maker)
			"flag":
				WarModels.flag(maker)
			"target":
				WarModels.target(maker)
			_:
				WarModels.wall(maker, name.right(1).to_int())
		var part := MultiMeshInstance3D.new()
		part.multimesh = _many(maker)
		add_child(part)
		_parts[name] = part
	var tint := ShaderMaterial.new()
	tint.shader = Shader.new()
	tint.shader.code = TINTED
	var faint := ShaderMaterial.new()  # Through the trees that it is to be built among, which would hide it.
	faint.shader = Shader.new()
	faint.shader.code = TINTED.replace("cull_back", "cull_back, unshaded, depth_test_disabled").replace("ALPHA = tint.a", "ALPHA = tint.a * 0.45")
	tint.next_pass = faint
	for name: String in ["wall", "half", "corner", "bulwark", "gate"]:
		var maker := Maker.new()
		match name:
			"wall":
				WarModels.wall(maker, 1)
			"corner":
				WarModels.corner(maker)
			"half":
				WarModels.half_wall(maker)
			"bulwark":
				WarModels.bulwark(maker)
			"gate":
				WarModels.gate(maker)
		_plan[name] = MultiMeshInstance3D.new()
		_plan[name].multimesh = _many(maker, true)
		_plan[name].material_override = tint
	_knobs.multimesh = MultiMesh.new()
	_knobs.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_knobs.multimesh.use_custom_data = true
	var ball := SphereMesh.new()
	ball.radius = 0.24
	ball.height = 0.48
	_knobs.multimesh.mesh = ball
	_knobs.material_override = tint
	for part: MultiMeshInstance3D in _plan.values() + [_knobs]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.hide()
		add_child(part)


func _many(maker: Maker, is_tinted := false) -> MultiMesh:
	var mesh := ArrayMesh.new()
	maker.finish(mesh, _models.wood)
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = is_tinted
	made.mesh = mesh
	return made


func show_state(sim: Colony, delta: float) -> void:
	var look := "%d;" % hidden
	for made in Palisade.standing(sim):
		look += "%d %d %d %d %s %s %s %s;" % [made.id, made.up.size(), made.rising.size(), made.falling.size(), made.corners, burned_in(sim, made), with_cannon(sim, made), with_targets(sim, made)]
	if look != _shown:
		_shown = look
		_raise(sim)
	var shut: Array[Vector2i] = []
	if sim.war.battle != null:
		shut = sim.war.battle.shut
	for leaf in _leaves:
		var swung: float = move_toward(leaf.get_meta("shut"), float(shut.has(leaf.get_meta("cell"))), delta * SWINGS)
		leaf.set_meta("shut", swung)
		var open := 1.75 * (1.0 - swung)
		leaf.rotation.y = leaf.get_meta("facing") + (-open if leaf.get_meta("side") < 0.0 else PI + open)
	_show_lumber(sim)


## What is still to be put up lies behind the wall.
func _show_lumber(sim: Colony) -> void:
	var there: Dictionary[int, bool] = {}
	for made in Palisade.standing(sim):
		var logs := mini(ceili(made.timber_unused() / LOADS_PER_LOG), 9)
		if logs == 0 or not _piles_at.has(made.id):
			continue
		there[made.id] = true
		if not _piles.has(made.id):
			_piles[made.id] = MeshInstance3D.new()
			_piles[made.id].position = _land.place(_piles_at[made.id])
			_piles[made.id].set_meta("logs", 0)
			add_child(_piles[made.id])
		if _piles[made.id].get_meta("logs") != logs:
			_piles[made.id].set_meta("logs", logs)
			_piles[made.id].mesh = _models.pile(true, false, logs)
	for id: int in _piles.keys():
		if not there.has(id):
			_piles[id].queue_free()
			_piles.erase(id)


## Which way is out at each part of a wall, as a unit across its line. It is the same side all along. For what is meant to be there, and for what is.
static func ways_out(sim: Colony, made: Building, land: Approach.Lay) -> Dictionary[Vector2i, Vector2]:
	var side := _side_out(sim, made, land)
	var found: Dictionary[Vector2i, Vector2] = {}
	for cell in made.up:
		found[cell] = Vector2.from_angle(deg_to_rad(made.up[cell][Palisade.Up.ANGLE])).orthogonal() * side
	for piece in Palisade.pieces(made.corners):
		found[piece.cell] = piece.along.orthogonal() * side
	return found


## 1.0 if out is to the left of the way it was drawn, and -1.0 if it is to the right. That is away from the
## middle if it goes right round, or else toward where raiders can walk to, or away from what stands near it.
static func _side_out(sim: Colony, made: Building, land: Approach.Lay) -> float:
	var line := Palisade.pieces(made.corners)
	if line.is_empty():
		return 1.0
	if Palisade.is_round(made.corners):
		var ring := PackedVector2Array()
		for corner in made.corners:
			ring.append(Vector2(corner))
		for piece in line:
			for side: float in [1.0, -1.0]:
				if not piece.is_corner and Geometry2D.is_point_in_polygon(piece.at + piece.along.orthogonal() * side * 0.3, ring):
					return -side
	var votes := 0.0
	for piece in line:
		var beside: Dictionary = land.beside.get(piece.cell, {})
		if beside.has(land.beyond):
			for part: int in beside:
				if part != land.beyond and land.ours.has(part):
					votes += signf(Vector2(beside[land.beyond] - beside[part]).dot(piece.along.orthogonal()))
					break
	if absf(votes) * 2.0 >= line.size():
		return signf(votes)
	votes = 0.0
	var places: Array[Array] = [[Vector2(Tasks.gathering_cell(sim)), 4.0]]
	for each in sim.buildings:
		if not Palisade.is_part(each) and each.kind != Defs.LUMBER_CAMP:
			places.append([each.middle(), 3.0 if each.is_food_store() or int(each.def()["homes"]) > 0 else 1.0])
	for place in places:
		var best := line[0]
		for piece in line:
			if piece.at.distance_squared_to(place[0]) < best.at.distance_squared_to(place[0]):
				best = piece
		var way: Vector2 = place[0] - best.at
		votes -= way.normalized().dot(best.along.orthogonal()) * place[1] / (4.0 + way.length())
	return 1.0 if votes >= 0.0 else -1.0


## How a cell of wall is set down: turned to face out, and as long as the line is through it.
func _set_down(at: Vector2, long: float, out: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)) * Basis.from_scale(Vector3(long, 1, 1)), _land.place(at))


## The half lengths of wall that join each plain corner to the stretches on both sides of it, which begin
## some way off if they are aslant.
func _halves(made: Building, outs: Dictionary[Vector2i, Vector2]) -> Dictionary[Vector2i, Array]:
	var found: Dictionary[Vector2i, Array] = {}
	var line := Palisade.pieces(made.corners)
	var is_round := Palisade.is_round(made.corners)
	for i in line.size():
		var here := line[i]
		if not here.is_corner or Palisade.part_at(made, here.cell) != Palisade.Part.POST:
			continue
		var side := signf(outs[here.cell].dot(here.along.orthogonal()))
		found[here.cell] = []
		for step: int in [-1, 1]:
			if not is_round and (i + step < 0 or i + step >= line.size()):
				continue
			var way := line[posmod(i + step, line.size())].at - here.at
			found[here.cell].append(_set_down(here.at + way * 0.25, way.length(), way.normalized().orthogonal() * side * step))
	return found


## The bulwarks that are shut until someone has fixed them.
static func burned_in(sim: Colony, made: Building) -> Array:
	return made.bulwarks.filter(func(cell: Vector2i) -> bool:
		var bulwark := Palisade.bulwark_at(sim, cell)
		return bulwark != null and bulwark.broken)


static func with_targets(sim: Colony, made: Building) -> Array:
	return made.bulwarks.filter(func(cell: Vector2i) -> bool:
		var bulwark := Palisade.bulwark_at(sim, cell)
		return bulwark != null and bulwark.trained)


static func with_cannon(sim: Colony, made: Building) -> Array:
	return made.bulwarks.filter(func(cell: Vector2i) -> bool:
		var bulwark := Palisade.bulwark_at(sim, cell)
		return bulwark != null and bulwark.fitted)


func _raise(sim: Colony) -> void:
	var spots: Dictionary[String, Array] = {}
	for name in _parts:
		spots[name] = []
	var were_shut: Dictionary[Vector2i, float] = {}
	for leaf in _leaves:
		were_shut[leaf.get_meta("cell")] = leaf.get_meta("shut")
		leaf.queue_free()
	_leaves.clear()
	_piles_at.clear()
	var land := Approach.lay_with(sim, null)
	var all := Palisade.standing(sim)
	for made in all:
		if made.id == hidden:
			continue
		var outs := ways_out(sim, made, land)
		var halves := _halves(made, outs)
		if not made.rising.is_empty():
			_piles_at[made.id] = Vector2(made.cell) - outs.get(made.cell, Vector2.ZERO) * 1.5
		for cell in made.up:
			var entry: Array = made.up[cell]
			var middle := Vector2(entry[Palisade.Up.X], entry[Palisade.Up.Y]) / 100.0
			var long: float = entry[Palisade.Up.LONG] / 100.0
			var at := _set_down(middle, long, outs[cell])
			match entry[Palisade.Up.PART]:
				Palisade.Part.BULWARK:
					at.basis = at.basis.orthonormalized()
					var bulwark := Palisade.bulwark_at(sim, cell)
					spots["burned" if bulwark != null and bulwark.broken else "bulwark"].append(at)
					if bulwark != null and bulwark.trained and not bulwark.broken:
						spots["target"].append(at)
					if bulwark != null and bulwark.fitted:
						spots["cannon"].append(at)
						if sim.saluted_on >= 0 and spots["flag"].is_empty():
							spots["flag"].append(Transform3D(Basis(), at.origin))
				Palisade.Part.GATE:
					spots["gate"].append(at)
					_hang_leaves(cell, long, at, outs[cell], were_shut.get(cell, 0.0))
				_:
					if entry[Palisade.Up.IS_CORNER]:
						at.basis = at.basis.orthonormalized()
						spots["corner"].append(at)
						spots["half"].append_array(halves.get(cell, []))
					else:
						spots["wall%d" % (absi(hash(cell)) % VARIANTS)].append(at)
		for piece in Palisade.pieces(made.corners):
			if made.rising.has(piece.cell) and not made.up.has(piece.cell):
				spots["trench"].append(_set_down(piece.at, piece.long, outs[piece.cell]))
	for name in _parts:
		_fill(_parts[name].multimesh, spots[name])


func _hang_leaves(cell: Vector2i, long: float, at: Transform3D, out: Vector2, shut: float) -> void:
	if _leaf == null:
		var maker := Maker.new()
		WarModels.gate_leaf(maker)
		_leaf = ArrayMesh.new()
		maker.finish(_leaf, _models.wood)
	for side: float in [-1.0, 1.0]:
		var leaf := MeshInstance3D.new()
		leaf.mesh = _leaf
		leaf.position = at * Vector3(side * 0.42, 0, 0)
		leaf.scale.x = long
		leaf.set_meta("facing", atan2(out.x, out.y))
		leaf.set_meta("side", side)
		leaf.set_meta("cell", cell)
		leaf.set_meta("shut", shut)
		add_child(leaf)
		_leaves.append(leaf)


static func _fill(many: MultiMesh, places: Array, colors: Array[Color] = []) -> void:
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		if not colors.is_empty():
			many.set_instance_custom_data(i, colors[i].srgb_to_linear())


## Shows a wall that is only drawn, or hides that again with null. `wrong` are the parts of it that can't
## go there, `in_trees` those that a tree would be cut down for, and `held` is the corner that the mouse has
## hold of or is over. What is protected is said by signs, and not by colors: see Palisade.stretches().
func show_plan(sim: Colony, made: Building, wrong: Dictionary[Vector2i, String] = {}, held := Colony.NOWHERE, in_trees: Dictionary[Vector2i, bool] = {}) -> void:
	hidden = made.edits if made != null else 0
	var look := [made.corners, made.gates, made.bulwarks, wrong.keys(), held, in_trees.keys()] if made != null else []
	if look == _planned:
		return
	_planned = look
	if made == null:
		_show_parts({}, [], [])
		return
	var knobs := []
	var knob_colors: Array[Color] = []
	for corner in made.corners:
		knobs.append(Transform3D(Basis(), knob_at(corner)))
		knob_colors.append(KNOB_HELD if corner == held else KNOB)
	var shades: Dictionary[Vector2i, Color] = {}
	for cell in Palisade.cells(made):
		shades[cell] = WRONG if wrong.has(cell) else IN_TREES if in_trees.has(cell) else DRAWN
	_show_parts(_drawn(sim, made, shades), knobs, knob_colors)


## Where the knob at a corner is.
func knob_at(corner: Vector2i) -> Vector3:
	return _land.place(Vector2(corner)) + Vector3.UP * (WarModels.TALL + KNOB_AT)


## For each kind of part, the places and the colors of those that have a shade.
func _drawn(sim: Colony, made: Building, shades: Dictionary[Vector2i, Color], larger := 1.0) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	var outs := ways_out(sim, made, Approach.lay_with(sim, made))
	var halves := _halves(made, outs)
	for piece in Palisade.pieces(made.corners):
		if not shades.has(piece.cell):
			continue
		var name := "wall"
		match Palisade.part_at(made, piece.cell):
			Palisade.Part.GATE:
				name = "gate"
			Palisade.Part.BULWARK:
				name = "bulwark"
			_:
				name = "corner" if piece.is_corner else "wall"
		_add_shaded(found, name, _set_down(piece.at, piece.long if name in ["wall", "gate"] else 1.0, outs[piece.cell]), shades[piece.cell], larger)
		if name == "corner":
			for at: Transform3D in halves.get(piece.cell, []):
				_add_shaded(found, "half", at, shades[piece.cell], larger)
	return found


static func _add_shaded(found: Dictionary[String, Array], name: String, at: Transform3D, shade: Color, larger: float) -> void:
	at.basis *= Basis.from_scale(Vector3(1.0, larger, 1.0 + (larger - 1.0) * 4.0))
	var those: Array = found.get_or_add(name, [[], [] as Array[Color]])
	those[0].append(at)
	those[1].append(shade)


func _show_parts(parts: Dictionary[String, Array], knobs: Array, knob_colors: Array[Color]) -> void:
	for name in _plan:
		_plan[name].visible = parts.has(name)
		if parts.has(name):
			_fill(_plan[name].multimesh, parts[name][0], parts[name][1])
	_knobs.visible = not knobs.is_empty()
	_fill(_knobs.multimesh, knobs, knob_colors)


## Whether there is anything drawn.
func is_planning() -> bool:
	return _knobs.visible


## The part of a wall that someone sees at this place on the ground, or that hides it from them:
## "cell", and how far that is toward them, "near". Empty if there is none. `toward` is the way to the camera, along the ground.
static func seen_at(made: Building, at: Vector2, toward: Vector2) -> Dictionary:
	var near := WarModels.TALL / tan(deg_to_rad(Eye.PITCH)) if not made.up.is_empty() else 0.0
	while near > -0.01:  # What is in front hides the rest.
		var place := at + toward * near
		for bulwark in made.bulwarks:  # These are wider than their cell.
			if made.up.has(bulwark) and place.distance_to(Vector2(bulwark)) <= WarModels.BULWARK_WIDE + 0.12:
				return {"cell": bulwark, "near": near}
		var cell := Vector2i(place.round())
		if made.up.has(cell) or Palisade.part_at(made, cell) != Palisade.Part.NONE:
			return {"cell": cell, "near": near}
		near = maxf(0.0, near - 0.3) if near > 0.0 else -1.0
	return {}
