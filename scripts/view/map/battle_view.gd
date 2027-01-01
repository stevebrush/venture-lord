extends Node3D
## A fight as the player watches it: those who have come, how everyone stands, runs, loads and
## shoots, and the arrows, flashes and smoke. What happens is worked out in fighting.gd, and none
## of this changes it.

const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildingsView := preload("res://scripts/view/map/buildings_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Pace := preload("res://scripts/view/pace.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const PalisadeView := preload("res://scripts/view/map/palisade_view.gd")
const PeopleView := preload("res://scripts/view/map/people_view.gd")
const SeaView := preload("res://scripts/view/map/sea_view.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const WarModels := preload("res://scripts/view/map/war_models.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const MADE_AT_ONCE := 12  ## So that the game doesn't stumble when they come.
const MOST_PUFFS := 700
const MOST_ARROWS := 260
const LIGHTS := 4
const FLASH := 0.09  ## Seconds.
const CANNON_HIGH := 0.95  ## On a bulwark.
const FLIGHT := 13.0  ## Cells a second, for an arrow.
const HANDS := 0.56  ## How high a gun is held, in tiles.
const KICKS := 7  ## Ticks after a shot before he starts to load again.
const READY_IN := 14  ## Ticks before he can shoot that he takes aim.
const COMES_CLEAR := 0.6  ## Seconds that one of them takes to come out of the mist.
const LIES_FOR := 4.0  ## Seconds that one of theirs lies there before he fades,
const FADES_IN := 3.0  ## and how long that takes.
const FADE_STEPS := 16
const LOOKS_EVERY := 8  ## Frames between working out what can be seen.
const STRIKES := 10  ## Ticks that a blow takes.
const HUNTS_EVERY := 60  ## Ticks from one shot of a hunter's to the next,
const AIMS_FROM := 38  ## and when he takes aim.
const LEDGE := 0.50  ## How far behind the wall they stand on a bulwark.
const SPREAD := 0.62  ## Between one man at a bulwark and the next, as a part of a turn round it.
const IN_A_CANOE := 14.0
const MOST_CANOES := 9
const DRILL_BEAT := 24  ## Ticks for each posture.
const POSTURES: Array[Array] = [["ready", "musket"], ["load", "musket"], ["aim", "aimed"], ["recoil", "aimed"]]


class Puff:
	var at := Vector3.ZERO
	var way := Vector3.ZERO
	var age := 0.0
	var lasts := 1.0
	var from := 0.1  ## How big it is at first,
	var to := 1.0  ## and at last.
	var color := Color.WHITE
	var falls := 0.0


class Arrow:
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var age := 0.0
	var time := 0.5
	var sticks := false


## One of theirs who is down.
class Lying:
	var figure: PeopleView.Figure
	var age := 0.0


var figures: Dictionary[int, PeopleView.Figure] = {}  ## Of those who came, by their ids in the fight.
var fallen: Array[PeopleView.Figure] = []  ## Of ours who have died in it.
var puffs: Array[Puff] = []
var arrows: Array[Arrow] = []

var _people: PeopleView
var _land: LandView
var _buildings: BuildingsView
var _sea: SeaView
var lying: Array[Lying] = []  ## Theirs who are down, until they have faded away.

var _fight: Battle = null
var _shown: Battle = null  ## The same, or the last one while they are still running off from it.
var _laid: Dictionary[int, bool] = {}  ## Those of them who are lying there, or have been, by id.
var _pale := {}  ## Materials that are partly see-through, by the material and the step.
var _in_sight: Dictionary[Vector2i, bool] = {}  ## The cells that somebody sees now.
var _clear: Dictionary[int, float] = {}  ## How plainly each of them is seen, from 0 to 1, by id.
var _before: Dictionary[int, Vector2] = {}
var _strikes: Dictionary[int, int] = {}  ## Until which tick each of them is striking someone.
var _standing: Dictionary[int, Transform3D] = {}  ## Where each of ours was last seen, by id.
var _count := 0  ## Shots shown.
var _hunts: Dictionary[int, int] = {}  ## Which shot each hunter is at.
var _bulwarks: Dictionary[Vector2i, Vector2] = {}  ## Those that are up, and which way is out.
var _towers: Dictionary[Vector2i, bool] = {}  ## Watchtowers.
var _canoes: Array[MeshInstance3D] = []  ## What they came in, drawn up on the shore.
var _canoe: ArrayMesh
var _seen_revision := -1
var _smoke := MultiMeshInstance3D.new()
var _shafts := MultiMeshInstance3D.new()
var _flashes: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _flash_left: Array[float] = []
var _next_flash := 0


func setup(people: PeopleView, land: LandView, buildings: BuildingsView, sea: SeaView) -> void:
	_people = people
	_land = land
	_buildings = buildings
	_sea = sea
	people.battles = self
	add_moves(people)
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.vertex_color_use_as_albedo = true
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	haze.billboard_keep_scale = true
	haze.albedo_texture = buildings.soft_spot()
	haze.render_priority = 2
	card.material = haze
	_smoke.multimesh = _many(card, MOST_PUFFS, true)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke.custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(400, 60, 400))
	add_child(_smoke)
	_shafts.multimesh = _many(WarModels.arrow(people.painted()), MOST_ARROWS, false)
	_shafts.custom_aabb = _smoke.custom_aabb
	add_child(_shafts)
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fire.billboard_keep_scale = true
	fire.albedo_color = Color(1.0, 0.72, 0.30)
	fire.albedo_texture = haze.albedo_texture
	fire.render_priority = 3
	for i in LIGHTS * 3:
		var flash := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.material = fire
		flash.mesh = quad
		flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flash.hide()
		add_child(flash)
		_flashes.append(flash)
		_flash_left.append(0.0)
		if i < LIGHTS:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.66, 0.30)
			light.omni_range = 3.5
			light.hide()
			add_child(light)
			_lights.append(light)


static func _many(mesh: Mesh, most: int, has_colors: bool) -> MultiMesh:
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_colors = has_colors
	made.mesh = mesh
	made.instance_count = most
	made.visible_instance_count = 0
	return made


func remember_positions(sim: Colony) -> void:
	if _shown != null:
		for foe in _shown.foes:
			_before[foe.id] = foe.pos


## Call before people_view.gd's, which asks how each of ours stands.
func show_state(sim: Colony, between: float, delta: float, speed: float) -> void:
	if sim.revision != _seen_revision:
		_seen_revision = sim.revision
		_find_posts(sim)
	var now := sim.war.battle if sim.war.battle != null else sim.war.leaving
	if now != _shown:
		_shown = now
		_begin(sim)
	if sim.war.battle != _fight:
		_fight = sim.war.battle
		_see_to_ours(sim)
	if _shown != null:
		_show_shots(sim)
		_show_foes(sim, between, delta, speed)
	_fade_the_dead(delta * minf(speed, 4.0))
	if _fight != null:
		_show_fallen(sim)
	else:
		_show_hunting(sim)
	var time := delta * minf(speed, 4.0)
	_drift(time)
	_fly(time)
	_fade(delta)


func _begin(sim: Colony) -> void:
	for id in figures:
		_people.others.erase(figures[id])
		figures[id].root.queue_free()
	figures.clear()
	_before.clear()
	_strikes.clear()
	_laid.clear()
	_clear.clear()
	arrows.clear()
	_show_canoes(sim)
	_count = _shown.shot_count if _shown != null else 0


func _see_to_ours(sim: Colony) -> void:
	for figure in fallen:
		_people.others.erase(figure)
		figure.root.queue_free()
	fallen.clear()
	_standing.clear()
	_buildings.lying_until = sim.next_body_id if _fight != null else BuildingsView.ALL
	_buildings.show_dead(sim)


func _show_canoes(sim: Colony) -> void:
	for each in _canoes:
		each.queue_free()
	_canoes.clear()
	if _shown == null or not _shown.by_water:
		return
	if _canoe == null:
		_canoe = WarModels.canoe(_people.painted())
	var most := clampi(ceili(_shown.foes.size() / float(IN_A_CANOE)), 1, MOST_CANOES)
	for cell in WorldMap.cells_in(Rect2i(_shown.from, Vector2i.ONE).grow(9)):
		if _canoes.size() >= most:
			break
		if not WorldMap.WHOLE.has_point(cell) or not sim.map.is_water(cell) or _canoes.any(func(each: MeshInstance3D) -> bool: return Vector2(each.position.x, each.position.z).distance_to(Vector2(cell)) < 1.6):
			continue
		for step in WorldMap.ORTHOGONAL:
			if WorldMap.WHOLE.has_point(cell + step) and not sim.map.is_water(cell + step) and sim.map.is_walkable(cell + step):
				var boat := MeshInstance3D.new()
				boat.mesh = _canoe
				boat.position = Vector3(cell.x, LandView.SEA_LEVEL + 0.03, cell.y)
				boat.rotation.y = atan2(step.x, step.y) + sin(cell.x * 3.0 + cell.y) * 0.35
				add_child(boat)
				_canoes.append(boat)
				break


func _find_posts(sim: Colony) -> void:
	var land := Approach.lay(sim)
	_bulwarks.clear()
	_towers.clear()
	for each in sim.buildings:
		if each.kind == Defs.WATCHTOWER and each.done:
			_towers[each.cell] = true
	for made in Palisade.standing(sim):
		var outs := PalisadeView.ways_out(sim, made, land)
		for cell in made.up:
			if Palisade.is_up(made, cell, Palisade.Part.BULWARK):
				_bulwarks[cell] = outs[cell]


# --- Ours --------------------------------------------------------------------


## How someone who fights, guards, drills or hides is to be drawn, or an empty dictionary for
## anyone else. `aside` is how far from the middle of their cell, and `face` a way to look.
func stance(sim: Colony, settler: Settler, is_walking: bool) -> Dictionary:
	if settler.task == Settler.Task.HUNT and settler.is_working() and (_fight == null or _fight.is_creeping):
		return _hunting(sim, settler)
	if not sim.war.is_on:
		return {}
	var man: Battle.Man = _fight.man(settler.id) if _fight != null else null
	if man == null:
		return _on_duty(sim, settler, is_walking)
	var given := {"armed": man.weapon != Battle.Weapon.NONE, "move": "ready", "tool": "", "rate": 0.9 + settler.id % 5 * 0.05, "lift": 0.0}
	if not man.path.is_empty() and is_walking:
		given["move"] = "run"
		given["tool"] = {Battle.Weapon.MUSKET: "musket", Battle.Weapon.HALBERD: "halberd"}.get(man.weapon, "")
		given["rate"] = -0.62  # As fast as they go.
		return given
	if man.is_hurt:
		given["move"] = "slump"
		return given
	if man.weapon == Battle.Weapon.NONE:
		given["move"] = ["kneel", "cower", "stand"][settler.id % 3]
		return given
	_stand_to(sim, given, settler)
	var foe := _foe(man.at)
	if foe != null and foe.does not in [Battle.Does.GONE, Battle.Does.DOWN]:
		given["face"] = foe.pos - settler.pos
	elif not given.has("face"):
		given["face"] = Vector2(_fight.from) - settler.pos
	var is_close := foe != null and foe.does != Battle.Does.DOWN and (foe.pos.distance_to(settler.pos) <= W.REACH or foe.does == Battle.Does.CLIMBS)
	if man.weapon == Battle.Weapon.HALBERD:
		given["tool"] = "halberd"
		given["move"] = "thrust" if is_close else "ready"
	elif _fight.tick - man.fired < KICKS:
		given["tool"] = "aimed"
		given["move"] = "recoil"
	elif is_close:
		given["tool"] = "musket"
		given["move"] = "strike"
	elif man.load <= READY_IN and foe != null and not _fight.is_over:
		given["tool"] = "aimed"
		given["move"] = "aim"
	else:
		given["tool"] = "musket"
		given["move"] = "load" if man.fired >= 0 and man.load > READY_IN else "ready"
	return given


## Hunters stand and look about, take aim, and shoot.
func _hunting(sim: Colony, settler: Settler) -> Dictionary:
	var turn := (sim.tick_count + settler.id * 53) / HUNTS_EVERY
	var into := (sim.tick_count + settler.id * 53) % HUNTS_EVERY
	var face := _aims_at(settler, turn if into >= AIMS_FROM else turn - 1)
	if into < KICKS:
		return {"move": "recoil", "tool": "aimed", "rate": 1.0, "face": face}
	return {"move": "aim" if into >= AIMS_FROM else "stand", "tool": "aimed" if into >= AIMS_FROM else "musket", "rate": 0.8, "face": face}


static func _aims_at(settler: Settler, turn: int) -> Vector2:
	return Vector2.from_angle((settler.id * 7 + turn * 5) % 16 * TAU / 16.0)


## The flash and smoke of each hunter's gun, wherever the player could see it.
func _show_hunting(sim: Colony) -> void:
	for settler in sim.settlers:
		if settler.task != Settler.Task.HUNT or not settler.is_working():
			_hunts.erase(settler.id)
			continue
		var turn := (sim.tick_count + settler.id * 53) / HUNTS_EVERY
		if _hunts.get(settler.id, turn) != turn:
			_shoot(settler.pos, settler.pos + _aims_at(settler, turn - 1) * 5.0, true)
		_hunts[settler.id] = turn


## Guards on their rounds, and everyone on a Saturday.
func _on_duty(sim: Colony, settler: Settler, is_walking: bool) -> Dictionary:
	var site := sim.building_by_id(settler.site)
	var is_guard := site != null and site.job() == Defs.Job.GUARD
	if settler.task == Settler.Task.DRILL and not is_walking and settler.path.is_empty():
		var posture := POSTURES[sim.tick_count / DRILL_BEAT % POSTURES.size()]
		return {"armed": is_guard, "move": posture[0], "tool": posture[1], "rate": 1.0, "lift": 0.0, "face": Vector2(sim.map.inland())}
	if not is_guard or settler.sick > 0:
		return {}
	if is_walking or settler.task != Settler.Task.GUARD:
		return {"armed": true}
	var given := {"armed": true, "move": "ready", "tool": "halberd" if settler.id % 4 == 0 else "musket", "rate": 0.8, "lift": 0.0}
	_stand_to(sim, given, settler)
	return given


## Up on their bulwark, spread out along it, or in their tower.
func _stand_to(sim: Colony, given: Dictionary, settler: Settler) -> void:
	var site := sim.building_by_id(settler.site)
	if site != null and _bulwarks.has(site.cell) and settler.pos.distance_to(site.middle()) < 2.0:
		var those := sim.workers_at(site.id)
		var out := _bulwarks[site.cell].rotated((those.find(settler.id) - (those.size() - 1) / 2.0) * SPREAD)
		given["lift"] = WarModels.BULWARK_FLOOR
		given["aside"] = Vector2(site.cell) + out * (WarModels.BULWARK_WIDE - LEDGE) - Vector2(settler.cell())
		given["face"] = out
	elif site != null and _towers.has(site.cell) and settler.pos.distance_to(site.middle()) < 2.0:
		var those := sim.workers_at(site.id)
		var out := Vector2.from_angle(TAU * (those.find(settler.id) + 0.5) / maxi(1, those.size()))
		given["lift"] = BuildingModels.TOWER_FLOOR
		given["aside"] = Vector2(site.cell) + out * 0.24 - Vector2(settler.cell())
		given["face"] = out


## Whether someone has shut himself in somewhere until it is over.
func is_hidden(sim: Colony, settler: Settler) -> bool:
	var man: Battle.Man = _fight.man(settler.id) if _fight != null else null
	return man != null and man.hides != 0 and Fighting.is_hidden(sim, man)


func _foe(id: int) -> Battle.Foe:
	return _fight.foes[id] if _fight != null and id >= 0 and id < _fight.foes.size() else null


## Whoever has died is left where they fell until it is over.
func _show_fallen(sim: Colony) -> void:
	var there: Dictionary[int, bool] = {}
	for man in _fight.men:
		there[man.id] = true
		var settler := sim.settler_by_id(man.id)
		if settler != null and _people.is_drawn(man.id):
			_standing[man.id] = _people.figure_of(man.id).root.transform
	for id: int in _standing.keys():
		if there.has(id):
			continue
		var figure := _people.new_figure(id, _people.settler_body)
		figure.root.transform = _standing[id]
		figure.root.position = _land.place(Vector2(_standing[id].origin.x, _standing[id].origin.z))
		figure.cloth.albedo_color = Color(0.46, 0.40, 0.33)
		_people.move(figure, "fall", 1.0)
		_people.others.append(figure)
		_people.look_for_hiders(figure)
		fallen.append(figure)
		_standing.erase(id)


# --- Theirs ------------------------------------------------------------------


func _show_foes(sim: Colony, between: float, delta: float, speed: float) -> void:
	var made := 0
	if Engine.get_process_frames() % LOOKS_EVERY == 0 or _in_sight.is_empty():
		_in_sight = Sight.all_seen(sim)
	for foe in _shown.foes:
		if _laid.has(foe.id):
			continue
		if not figures.has(foe.id):
			if made >= MADE_AT_ONCE or foe.does == Battle.Does.GONE:
				continue
			made += 1
			figures[foe.id] = _people.new_figure(4000 + foe.id, _people.armed_body)
			_people.others.append(figures[foe.id])
			figures[foe.id].root.rotation.y = atan2(_shown.place.x - foe.pos.x, _shown.place.y - foe.pos.y)
			if foe.id % 4 == 1:
				_people.give(figures[foe.id], "shield").show()
			_clear[foe.id] = 0.0
			_fade_to(figures[foe.id], 0.0)
		var is_seen := foe.does != Battle.Does.GONE and _in_sight.has(Vector2i(foe.pos.round()))
		if _clear[foe.id] != float(is_seen):
			_clear[foe.id] = move_toward(_clear[foe.id], float(is_seen), delta * maxf(speed, 1.0) / COMES_CLEAR)
			_fade_to(figures[foe.id], _clear[foe.id])
		_show_foe(foe, figures[foe.id], between, delta, speed)
		if foe.does == Battle.Does.DOWN:
			var down := Lying.new()
			down.figure = figures[foe.id]
			lying.append(down)
			_laid[foe.id] = true
			figures.erase(foe.id)


## They come out of the mist, and go back into it. 1 is plain to see.
func _fade_to(figure: PeopleView.Figure, clear: float) -> void:
	figure.root.visible = clear > 0.0
	var step := roundi(clear * FADE_STEPS)
	for part: MeshInstance3D in figure.root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count() if part.mesh != null else 0:
			part.set_surface_override_material(i, null if step == FADE_STEPS else _faded(part.mesh.surface_get_material(i), step))


## The same material, partly see-through. They share them.
func _faded(material: Material, step: int) -> Material:
	var key := [material, step]
	if not _pale.has(key) and material is BaseMaterial3D:
		var made: BaseMaterial3D = material.duplicate()
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		made.albedo_color.a = step / float(FADE_STEPS)
		_pale[key] = made
	return _pale.get(key)


## Nobody carries them off. They lie there for a while, and then fade.
func _fade_the_dead(time: float) -> void:
	for down in lying.duplicate():
		down.age += time
		if down.age >= LIES_FOR + FADES_IN:
			_people.others.erase(down.figure)
			down.figure.root.queue_free()
			lying.erase(down)
		elif down.age > LIES_FOR:
			_fade_to(down.figure, 1.0 - (down.age - LIES_FOR) / FADES_IN)


func _show_foe(foe: Battle.Foe, figure: PeopleView.Figure, between: float, delta: float, speed: float) -> void:
	if not figure.root.visible:
		return
	var before: Vector2 = _before.get(foe.id, foe.pos)
	var way := foe.pos - before
	var is_moving := way.length() > 0.001 and way.length() < 3.0 and speed > 0.0
	var at := before.lerp(foe.pos, between) if is_moving else foe.pos
	at += Vector2(foe.id * 7 % 15 - 7, foe.id * 5 % 13 - 6) * 0.045
	figure.root.position = _land.place(at)
	_people.look_for_hiders(figure)
	var move := "stand"
	var tool := "bow"
	var rate := 0.9 + foe.id % 5 * 0.06
	var face := way if is_moving else Vector2.ZERO
	var good := B.Good.NONE
	if foe.does == Battle.Does.DOWN:
		move = "fall"
		tool = ""
	elif _strikes.get(foe.id, -1) > _shown.tick:
		move = "strike"
		tool = "club"
	elif is_moving:
		move = "carry" if foe.barrels > 0 else "run"
		good = B.Good.FOOD if foe.barrels > 0 else B.Good.NONE
		tool = "" if foe.barrels > 0 else "bow"
		rate = way.length() * Pace.ticks_per_second() * PeopleView.STRIDES * speed * (0.62 if move == "run" else 1.0)
	elif foe.does == Battle.Does.SHOOTS:
		var mark := _people.figure_of(foe.at) if _people.is_drawn(foe.at) else null
		if mark != null:
			face = Vector2(mark.root.position.x, mark.root.position.z) - at
		move = "draw" if foe.load <= 12 else "nock"
		tool = "drawn" if foe.load <= 12 else "bow"
	elif foe.does == Battle.Does.LOOTS:
		move = "strike"
		tool = "club"
	if foe.over != Battle.NOWHERE and foe.path.is_empty() and foe.does in [Battle.Does.CLIMBS, Battle.Does.FLEES]:
		face = _put_on_wall(foe, figure, at)
		move = "climb"
		tool = ""
	if face != Vector2.ZERO:
		figure.root.rotation.y = lerp_angle(figure.root.rotation.y, atan2(face.x, face.y), clampf(delta * PeopleView.TURNS * maxf(speed, 1.0), 0.0, 1.0))
	_people.move(figure, move, rate if speed > 0.0 else 0.0)
	_people.hold(figure, tool)
	_people.burden(figure, good)


## Up one side and over. Returns which way they are going.
func _put_on_wall(foe: Battle.Foe, figure: PeopleView.Figure, at: Vector2) -> Vector2:
	const TOP := 0.72  ## How much of the time it takes to get there.
	var over := Vector2(foe.over)
	var way := (Vector2(foe.onto) - over).normalized()
	var foot := over - way * 0.34 + way.orthogonal() * (foe.id % 5 - 2) * 0.20
	var all := W.CLIMB if foe.does == Battle.Does.CLIMBS else W.CLIMB / 3
	var part := 1.0 - clampf(float(foe.load) / all, 0.0, 1.0)
	var place := at.lerp(foot, minf(1.0, part * 5.0)).lerp(foot + way * 0.7, clampf((part - TOP) / (1.0 - TOP), 0.0, 1.0))
	figure.root.position = _land.place(place) + Vector3.UP * WarModels.TALL * minf(1.0, part / TOP) * 0.9
	return way


# --- Shooting ----------------------------------------------------------------


func _show_shots(sim: Colony) -> void:
	var fresh := mini(_shown.shot_count - _count, _shown.shots.size())
	_count = _shown.shot_count
	for shot in _shown.shots.slice(_shown.shots.size() - fresh):
		match shot["what"]:
			Battle.Shot.ARROW:
				_loose(shot["from"], shot["to"], shot["hit"])
			Battle.Shot.MUSKET:
				_shoot(shot["from"], shot["to"], shot["hit"])
			Battle.Shot.CANNON:
				_fire_cannon(shot["to"], _mouth_of(sim, shot["from"]))
			Battle.Shot.BLOW:
				for foe in _shown.foes:
					if foe.pos == shot["from"]:
						_strikes[foe.id] = _shown.tick + STRIKES


func _ledge(at: Vector2) -> Vector3:
	for cell in _towers:
		if at.distance_to(Vector2(cell)) < 1.6:
			return Vector3.UP * BuildingModels.TOWER_FLOOR
	for cell in _bulwarks:
		if at.distance_to(Vector2(cell)) < 1.6:
			return Vector3.UP * WarModels.BULWARK_FLOOR
	return Vector3.ZERO


func _loose(from: Vector2, to: Vector2, did_hit: bool) -> void:
	var arrow := Arrow.new()
	arrow.from = _land.place(from) + Vector3.UP * HANDS
	arrow.to = _land.place(to) + _ledge(to) + Vector3.UP * HANDS
	arrow.sticks = not did_hit
	if not did_hit:
		arrow.to = _land.place(to + (to - from).normalized() * randf_range(-0.6, 1.2) + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)))
	arrow.time = maxf(0.12, from.distance_to(to) / FLIGHT)
	arrows.append(arrow)
	if arrows.size() > MOST_ARROWS:
		arrows.pop_front()


## A flash, and a great bank of white smoke that hangs about.
func _shoot(from: Vector2, to: Vector2, did_hit: bool) -> void:
	var start := _land.place(from) + _ledge(from) + Vector3.UP * HANDS
	var end := _land.place(to) + Vector3.UP * 0.4
	var way := (end - start).normalized()
	var muzzle := start + way * 0.60
	_flash(muzzle, 0.55)
	for i in 7:
		var far := i / 6.0
		var pale := randf_range(0.80, 0.95)
		_puff(muzzle + way * far * 0.6, way * randf_range(0.6, 3.4) + _any() * 0.45, randf_range(3.5, 7.0), 0.15, randf_range(0.7, 1.3), Color(pale, pale * 0.99, pale * 0.95, 0.48))
	_puff(start + way * 0.12 + Vector3.UP * 0.05, Vector3.UP * 0.35 + _any() * 0.1, 1.8, 0.07, 0.42, Color(0.93, 0.92, 0.88, 0.5))  # At the pan.
	if not did_hit:
		var earth := _land.place(to + Vector2(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7)))
		for i in 3:
			_puff(earth, Vector3.UP * randf_range(0.6, 1.3) + _any() * 0.4, 0.6, 0.06, 0.26, Color(0.33, 0.25, 0.16, 0.6), 3.0)


## Where a cannon is that fires from here: on a bulwark, or on the ship.
func _mouth_of(sim: Colony, from: Vector2) -> Vector3:
	return _land.place(from) + Vector3.UP * CANNON_HIGH if Palisade.bulwark_at(sim, Vector2i(from.round())) != null else _sea.ship.position + Vector3.UP * 0.45


## The ship fires over the water, with no shot, for whoever has something to be proud of. `after` is in seconds.
func salute(after: float) -> void:
	await get_tree().create_timer(after).timeout
	var from := _sea.ship.position + Vector3.UP * 0.45 + _any() * Vector3(0.7, 0.0, 0.7)
	var way := Vector3(-1, 0.1, 0.4).normalized()
	_flash(from + way, 1.7)
	for i in 30:
		var pale := randf_range(0.76, 0.95)
		_puff(from + way * randf_range(0.6, 2.2), way * randf_range(0.4, 5.0) + _any() * 1.3, randf_range(4.0, 8.0), 0.35, randf_range(1.2, 2.4), Color(pale, pale * 0.99, pale * 0.95, 0.40))


## The cannon on the walls answer, one after another, with no shot either.
func answer(sim: Colony, after: float) -> void:
	for bulwark: Building in sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.BULWARK and each.fitted):
		_boom(_land.place(Vector2(bulwark.cell)) + Vector3.UP * CANNON_HIGH, Vector3(0.9, 0.15, -0.4).normalized(), after)
		after += 0.9


func _boom(from: Vector3, way: Vector3, after: float) -> void:
	await get_tree().create_timer(after).timeout
	_flash(from + way * 0.6, 1.4)
	for i in 30:
		var pale := randf_range(0.76, 0.95)
		_puff(from + way * randf_range(0.4, 1.8), way * randf_range(0.4, 4.0) + _any() * 1.1, randf_range(4.0, 8.0), 0.35, randf_range(1.0, 2.0), Color(pale, pale * 0.99, pale * 0.95, 0.40))


func _fire_cannon(to: Vector2, ship: Vector3) -> void:
	var end := _land.place(to)
	var way := (end - ship)
	way.y = 0.0
	way = way.normalized()
	var muzzle := ship + way * 1.0
	_flash(muzzle, 1.7)
	for i in 30:
		var pale := randf_range(0.72, 0.93)
		_puff(muzzle + way * randf_range(0.0, 1.6), way * randf_range(0.4, 6.5) + _any() * 1.3, randf_range(5.0, 9.0), 0.35, randf_range(1.2, 2.4), Color(pale, pale * 0.99, pale * 0.95, 0.34))
	_flash(end + Vector3.UP * 0.2, 0.9)
	for i in 26:  # Earth thrown up, and dust.
		_puff(end + _any() * 0.3, Vector3.UP * randf_range(1.6, 4.4) + _any() * 1.5, randf_range(0.7, 1.3), 0.12, randf_range(0.25, 0.5), Color(0.20, 0.145, 0.085, 0.95), 7.0)
	for i in 9:
		_puff(end + _any() * 0.5, Vector3.UP * 0.4 + _any() * 0.5, randf_range(2.5, 4.0), 0.4, 1.7, Color(0.48, 0.41, 0.31, 0.42))


static func _any() -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 1.0), randf_range(-1.0, 1.0))


func _puff(at: Vector3, way: Vector3, lasts: float, from: float, to: float, color: Color, falls := 0.0) -> void:
	var puff := Puff.new()
	puff.at = at
	puff.way = way
	puff.lasts = lasts
	puff.from = from
	puff.to = to
	puff.color = color
	puff.falls = falls
	puffs.append(puff)
	if puffs.size() > MOST_PUFFS:
		puffs.pop_front()


func _flash(at: Vector3, size: float) -> void:
	_next_flash = (_next_flash + 1) % _flashes.size()
	_flashes[_next_flash].position = at
	_flashes[_next_flash].scale = Vector3.ONE * size
	_flash_left[_next_flash] = FLASH
	var light := _lights[_next_flash % LIGHTS]
	light.position = at + Vector3.UP * 0.1
	light.light_energy = 2.2 + size


## Smoke slows as it spreads, and goes off with the wind.
func _drift(time: float) -> void:
	const WIND := Vector3(0.30, 0.09, 0.08)
	var many := _smoke.multimesh
	var shown := 0
	var left: Array[Puff] = []
	for puff in puffs:
		puff.age += time
		if puff.age >= puff.lasts:
			continue
		if puff.falls > 0.0:
			puff.way.y -= puff.falls * time
		else:
			puff.way = puff.way.lerp(WIND, clampf(time * 1.9, 0.0, 1.0))
		puff.at += puff.way * time
		left.append(puff)
		var through := puff.age / puff.lasts
		var size := lerpf(puff.from, puff.to, 1.0 - pow(1.0 - through, 2.6))
		many.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * size), puff.at))
		many.set_instance_color(shown, Color(puff.color, puff.color.a * minf(1.0, puff.age / 0.05) * (1.0 - through) ** 1.3))
		shown += 1
	puffs = left
	many.visible_instance_count = shown


func _fly(time: float) -> void:
	var many := _shafts.multimesh
	var shown := 0
	var left: Array[Arrow] = []
	for arrow in arrows:
		arrow.age += time
		var is_there := arrow.age >= arrow.time
		if is_there and not arrow.sticks:
			continue
		left.append(arrow)
		var high := arrow.from.distance_to(arrow.to) * 0.10
		var part := minf(1.0, arrow.age / arrow.time)
		var at := arrow.from.lerp(arrow.to, part) + Vector3.UP * high * 4.0 * part * (1.0 - part)
		var way := (arrow.to - arrow.from) / 1.0 + Vector3.UP * high * 4.0 * (1.0 - 2.0 * part)
		var turned := Basis.looking_at(-way.normalized(), Vector3.UP) if absf(way.normalized().y) < 0.99 else Basis()
		many.set_instance_transform(shown, Transform3D(turned, at))
		shown += 1
	arrows = left
	many.visible_instance_count = shown


func _fade(time: float) -> void:
	for i in _flashes.size():
		_flash_left[i] = maxf(0.0, _flash_left[i] - time)
		_flashes[i].visible = _flash_left[i] > 0.0
	for i in LIGHTS:
		_lights[i].light_energy = move_toward(_lights[i].light_energy, 0.0, time * 30.0)
		_lights[i].visible = _lights[i].light_energy > 0.05


# --- Movements ---------------------------------------------------------------


static func add_moves(people: PeopleView) -> void:
	people.add_move("run", 1.0, {
		"LegL": [0.80, 0.05, -1.05, -0.35, 0.80], "LegR": [-1.05, -0.35, 0.80, 0.05, -1.05],
		"ShinL": [0.55, 1.65, 0.75, 0.15, 0.55], "ShinR": [0.75, 0.15, 0.55, 1.65, 0.75],
		"ArmL": [-0.75, -0.05, 0.65, -0.05, -0.75], "ArmR": [0.40, -0.05, -0.50, -0.05, 0.40],
		"ForeL": [-1.35, -1.25, -1.1, -1.25, -1.35], "ForeR": [-0.75, -0.85, -0.95, -0.85, -0.75],
		"Spine": [0.27, 0.22, 0.27, 0.22, 0.27], "Head": [-0.12, -0.1, -0.12, -0.1, -0.12],
	}, [0.0, 0.045, 0.0, 0.045, 0.0])
	var braced := {"LegL": [-0.24, -0.24, -0.24], "LegR": [0.27, 0.27, 0.27], "ShinL": [0.20, 0.20, 0.20], "ShinR": [0.10, 0.10, 0.10]}
	var ready := braced.duplicate()
	ready.merge({
		"ArmR": [-0.35, -0.38, -0.35], "ForeR": [-1.20, -1.17, -1.20], "ArmL": [-0.55, -0.58, -0.55], "ForeL": [-1.15, -1.12, -1.15],
		"Spine": [0.04, 0.06, 0.04], "Head": [0.0, -0.05, 0.0],
	})
	people.add_move("ready", 3.0, ready, [-0.01, -0.013, -0.01])
	var aim := braced.duplicate()
	aim.merge({
		"ArmR": [-1.22, -1.22, -1.22], "ForeR": [-0.40, -0.41, -0.40], "ArmL": [-1.32, -1.32, -1.32], "ForeL": [-0.30, -0.30, -0.30],
		"Spine": [0.08, 0.08, 0.08], "Head": [0.10, 0.10, 0.10],
	})
	people.add_move("aim", 2.0, aim, [-0.01, -0.01, -0.01])
	people.add_move("recoil", 0.6, {
		"ArmR": [-1.22, -1.40, -1.24], "ForeR": [-0.40, -0.55, -0.42], "ArmL": [-1.32, -1.50, -1.34], "ForeL": [-0.30, -0.36, -0.30],
		"Spine": [0.08, -0.16, 0.05], "Head": [0.10, -0.02, 0.08],
		"LegL": [-0.24, -0.24, -0.24], "LegR": [0.27, 0.33, 0.27], "ShinL": [0.20, 0.10, 0.20], "ShinR": [0.10, 0.20, 0.10],
	}, [-0.01, -0.01, -0.01], [0.0, 0.07, 0.6], false)
	# Down with the rod, and up again.
	people.add_move("load", 1.1, {
		"ArmR": [-0.50, -0.50, -0.50], "ForeR": [-1.05, -1.05, -1.05], "ArmL": [-2.15, -1.05, -2.15], "ForeL": [-0.95, -1.25, -0.95],
		"Spine": [0.08, 0.17, 0.08], "Head": [0.05, 0.30, 0.05],
		"LegL": [-0.20, -0.20, -0.20], "LegR": [0.20, 0.20, 0.20], "ShinL": [0.18, 0.18, 0.18], "ShinR": [0.08, 0.08, 0.08],
	}, [-0.01, -0.02, -0.01])
	var draw := braced.duplicate()
	draw.merge({
		"ArmR": [-1.50, -1.52, -1.50], "ForeR": [-0.02, -0.02, -0.02], "ArmL": [-1.20, -1.22, -1.20], "ForeL": [-2.15, -2.15, -2.15],
		"Spine": [-0.05, -0.06, -0.05], "Head": [0.05, 0.05, 0.05],
	})
	people.add_move("draw", 1.6, draw, [-0.01, -0.01, -0.01])
	# Low, with an arrow going to the string.
	people.add_move("nock", 1.4, {
		"ArmR": [-0.30, -0.35, -0.30], "ForeR": [-0.45, -0.40, -0.45], "ArmL": [-2.30, -0.60, -2.30], "ForeL": [-1.90, -0.90, -1.90],
		"Spine": [0.26, 0.32, 0.26], "Head": [-0.12, 0.05, -0.12],
		"LegL": [-0.85, -0.85, -0.85], "LegR": [0.05, 0.05, 0.05], "ShinL": [1.05, 1.05, 1.05], "ShinR": [0.85, 0.85, 0.85],
	}, [-0.075, -0.085, -0.075])
	people.add_move("climb", 0.9, {
		"ArmR": [-2.75, -1.75, -2.75], "ForeR": [-0.25, -1.30, -0.25], "ArmL": [-1.75, -2.75, -1.75], "ForeL": [-1.30, -0.25, -1.30],
		"Spine": [0.10, 0.10, 0.10], "Head": [-0.30, -0.30, -0.30],
		"LegL": [-0.15, -1.25, -0.15], "LegR": [-1.25, -0.15, -1.25], "ShinL": [0.25, 1.50, 0.25], "ShinR": [1.50, 0.25, 1.50],
	}, [0.0, 0.0, 0.0])
	people.add_move("thrust", 0.9, {
		"ArmR": [0.70, -0.85, 0.70], "ForeR": [-0.95, 0.35, -0.95], "ArmL": [-0.55, -1.10, -0.55], "ForeL": [-0.75, -0.20, -0.75],
		"Spine": [0.12, 0.34, 0.12], "Head": [-0.05, -0.2, -0.05],
		"LegL": [-0.35, -0.70, -0.35], "LegR": [0.35, 0.55, 0.35], "ShinL": [0.35, 0.60, 0.35], "ShinR": [0.10, 0.05, 0.10],
	}, [-0.02, -0.06, -0.02], [0.0, 0.22, 0.9])
	people.add_move("strike", 0.85, {
		"ArmR": [-0.70, -2.55, -0.45, -0.70], "ForeR": [-0.70, -1.15, -0.10, -0.70], "ArmL": [-0.70, -0.40, -0.90, -0.70], "ForeL": [-0.90, -1.20, -0.60, -0.90],
		"Spine": [0.12, -0.10, 0.42, 0.12], "Head": [0.0, 0.05, -0.2, 0.0],
		"LegL": [-0.30, -0.20, -0.55, -0.30], "LegR": [0.30, 0.25, 0.40, 0.30], "ShinL": [0.30, 0.20, 0.50, 0.30], "ShinR": [0.10, 0.10, 0.10, 0.10],
	}, [-0.02, 0.0, -0.05, -0.02], [0.0, 0.38, 0.52, 0.85])
	people.add_move("fall", 0.75, {
		"Hips": [0.0, -0.55, -1.5], "Spine": [0.0, 0.35, 0.05], "Head": [0.0, 0.40, -0.12],
		"ArmL": [-0.3, -1.6, -2.4], "ArmR": [-0.3, -1.2, -0.5], "ForeL": [-0.4, -0.7, -0.5], "ForeR": [-0.4, -0.9, -0.3],
		"LegL": [0.0, -0.75, -0.25], "LegR": [0.0, -0.35, 0.06], "ShinL": [0.0, 1.10, 0.75], "ShinR": [0.0, 0.80, 0.10],
	}, [0.0, -0.20, -0.43], [0.0, 0.38, 0.75], false)
	var down := {"LegL": [-1.45, -1.45, -1.45], "ShinL": [1.50, 1.50, 1.50], "LegR": [0.10, 0.10, 0.10], "ShinR": [1.45, 1.45, 1.45]}
	var kneel := down.duplicate()
	kneel.merge({"Spine": [0.22, 0.26, 0.22], "Head": [-0.10, 0.05, -0.10], "ArmL": [-0.70, -0.70, -0.70], "ForeL": [-0.80, -0.80, -0.80], "ArmR": [-0.40, -0.40, -0.40], "ForeR": [-0.90, -0.90, -0.90]})
	people.add_move("kneel", 3.0, kneel, [-0.225, -0.23, -0.225])
	var cower := down.duplicate()
	cower.merge({"Spine": [0.62, 0.68, 0.62], "Head": [0.45, 0.50, 0.45], "ArmL": [-2.25, -2.25, -2.25], "ForeL": [-1.30, -1.35, -1.30], "ArmR": [-2.20, -2.20, -2.20], "ForeR": [-1.35, -1.30, -1.35]})
	people.add_move("cower", 1.6, cower, [-0.225, -0.24, -0.225])
