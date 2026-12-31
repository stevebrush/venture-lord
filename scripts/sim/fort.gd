extends RefCounted
## The triangular fort at Jamestown, where people choose their own work. In 1607 the president would have nothing but a
## half-moon of boughs. Two hundred men or more attacked on 26 May, the ships' guns drove them off, the palisade was begun two days
## later, and on 15 June it was done, a triangle with cannon at the corners.
##
## The game begins on 8 June, with about half of it up: see story.gd. If the wall is closed before Newport sails, there are cannon for it.

const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Story := preload("res://scripts/sim/story.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")

const CANNON := 3  ## That Newport leaves, one to a bulwark.
const BUILDERS := 45  ## The most who work on it at once, until it is up.
const SNIPES_APART := Vector2i(2, 4)  ## Days between arrows out of the grass until then.
const MOST_GATES := 3
const SEEN := 25  ## Cells round the middle of it that everyone has seen.
const UP := 50  ## Percent of it that stands as the game begins: the side along the river, and some of the next.


## Whether the game tells this story.
static func is_told(sim: Colony) -> bool:
	return Story.is_told(sim) and sim.war.is_on and not sim.map.fort.is_empty()


## Whether the ship that brought everyone still lies there.
static func is_newport_here(sim: Colony) -> bool:
	return sim.ship.landings.is_empty() and sim.ship.at == Ship.At.HERE


static func closed(corners: Array[Vector2i]) -> Array[Vector2i]:
	return corners + ([corners[0]] as Array[Vector2i])


## Where the gates go by themselves: one toward the landing place, and others only if there is ground that nobody could get to.
static func gates(sim: Colony, line: Array[Vector2i]) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var camp := Tasks.gathering_cell(sim)
	for i in MOST_GATES:
		var made := Palisade.plan(sim, line, found, line)
		var gate := Palisade.gate_through(sim, made, camp)
		if gate == Colony.NOWHERE and i == 0:
			gate = Palisade.gate_near(sim, made, camp, 40.0)
		if gate == Colony.NOWHERE or found.has(gate):
			break
		found.append(gate)
	return found


## The cells of a wall that are closest to these.
static func _on_the_line(line: Array[Vector2i], those: Array[Vector2i]) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in those:
		var pieces := Palisade.pieces(line)
		pieces.sort_custom(func(a: Palisade.Piece, b: Palisade.Piece) -> bool: return a.cell.distance_squared_to(cell) < b.cell.distance_squared_to(cell))
		found.append(pieces[0].cell)
	return found


## The middle of it.
static func middle_of(sim: Colony) -> Vector2:
	return Vector2(sim.map.fort[0] + sim.map.fort[1] + sim.map.fort[2]) / 3.0


# --- Building it -------------------------------------------------------------


## Puts up as much of it as stands when the game begins, and has the lumber for the rest at the landing place.
static func begin(sim: Colony) -> void:
	var line := closed(sim.map.fort)
	# One in the middle of each side, and none near a corner, where there is little room and one building could shut everyone out.
	var hung: Array[Vector2i] = [(line[0] + line[1]) / 2, (line[1] + line[2]) / 2, (line[2] + line[3]) / 2]
	var made := Palisade.start(sim, line, _on_the_line(line, hung), sim.map.fort)
	Palisade.put_up_some(sim, made, UP)
	sim.buildings[0].add(B.Good.TIMBER, made.timber_missing())


## Whether everyone who can puts other work aside for this one: until it is up, as long as they are shot at.
static func is_race(sim: Colony, building: Building) -> bool:
	return building.kind == Defs.PALISADE and not building.done and not building.dismantling and is_told(sim) and is_besieged(sim)


## Whether men are shot at out of the grass, from the great attack until there is a wall round the town, or peace.
static func is_besieged(sim: Colony) -> bool:
	return is_told(sim) and sim.war.attacks > 0 and not sim.war.is_truce and Story.is_first_year(sim)


## The same for a wall that runs down to the water, or whatever else keeps them from walking in.
static func is_closed_now(sim: Colony) -> bool:
	return Palisade.standing(sim).any(is_closed) or Approach.is_walled(sim)


## Whether this is a wall that he would leave cannon for.
static func is_closed(made: Building) -> bool:
	return made.done and Palisade.is_round(made.corners) and made.bulwarks.size() >= CANNON


## The last log is up, while he is still here.
static func wall_done(sim: Colony, made: Building) -> void:
	if is_told(sim) and Story.is_opening(sim) and is_closed(made) and not Story.is_written(sim, Story.Page.FORT):
		Story.fort_done(sim)


## As he sails he leaves his cannon, if the wall is closed.
static func leave_cannon(sim: Colony) -> void:
	if not is_told(sim) or sim.guns > 0:
		return
	for made in Palisade.standing(sim).filter(is_closed).slice(0, 1):
		for cell: Vector2i in made.bulwarks.slice(0, CANNON):
			var bulwark := Palisade.bulwark_at(sim, cell)
			if bulwark != null:
				bulwark.fitted = true
				sim.guns += 1
