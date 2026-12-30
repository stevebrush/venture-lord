extends "res://tests/test_cards.gd"
## Why people steal in Survival, what the rest think of it, and what the watch does about it.

const Crime := preload("res://scripts/sim/crime.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_crime_")


## A colony where everyone is fed and has just come from work.
func _town() -> Colony:
	var sim := _survival()
	sim.apply_command({"type": "dev_reveal"})
	sim.unlock_all = true
	sim.tick_count = (Crime.FROM + 10) * B.TICKS_PER_DAY
	sim.ship.landings.clear()
	for settler in sim.settlers:
		settler.morale = 100
		settler.idle_days = 0
	return sim


func _built(sim: Colony, kind: String, at: Vector2i) -> Building:
	var made := _place(sim, at, kind)
	sim.apply_command({"type": "dev_finish", "id": made.id})
	return made


func test_crime_why() -> void:
	var sim := _town()
	var settler := sim.settlers[0]
	check_eq(Discipline.theft_odds(sim, settler), Crime.CHANCE, "the odds for the happiest")
	check_eq(Crime.why(sim, settler), Crime.Why.CHANCE, "why")
	settler.morale = 50
	check(Discipline.theft_odds(sim, settler) > Crime.CHANCE, "the unhappy steal no more often")
	settler.morale = 100
	settler.idle_days = B.IDLE_FED
	check_eq(Discipline.theft_odds(sim, settler), Crime.CHANCE * Crime.IDLE, "the odds with no work")
	check_eq(Crime.why(sim, settler), Crime.Why.IDLE, "why, with no work")
	settler.idle_days = 0
	var house := _built(sim, Defs.PUBLIC_HOUSE, sim.map.landing + sim.map.inland() * 14)
	settler.ale_until = sim.day() + PublicHouse.DOES_GOOD
	check_eq(Discipline.theft_odds(sim, settler), Crime.CHANCE * Crime.DRUNK, "the odds after a night out")
	check_eq(Crime.why(sim, settler), Crime.Why.DRINK, "why, after a night out")
	var watch := _built(sim, Defs.WATCH_HOUSE, house.cell + Vector2i(0, 6))
	sim.settlers[5].site = watch.id
	house.watched_on = sim.tick_count
	check(not Crime.is_drunk(sim, settler), "they are drunk with the watch by the door")
	settler.ale_until = sim.day() + 1
	settler.morale = 0
	check_eq(Crime.why(sim, settler), Crime.Why.NEED, "why, in despair")
	settler.morale = 100
	sim.tick_count = (Crime.FROM - 1) * B.TICKS_PER_DAY
	check_eq(Discipline.theft_odds(sim, settler), 0, "the odds in the first month")


func test_crime_the_barrel() -> void:
	var sim := _town()
	sim.needs_off = false
	check_eq(sim.apply_command({"type": "dev_steal"}), "", "sending a thief")
	_run_until(sim, func() -> bool: return not sim.wrecks.is_empty(), 5)
	check_eq(sim.wrecks.size(), 1, "broken barrels")
	check(sim.wrecks[0].z > sim.day() + Crime.LIES - 3, "it is gone too soon")
	# Whoever walks past minds, the more the more of them there are.
	var one := sim.settlers[7]
	var at := Vector2i(sim.wrecks[0].x, sim.wrecks[0].y)
	one.robbed_until = 0
	check_eq(Crime.weighs(sim, one), 0, "it weighs on whoever saw nothing")
	one.pos = Vector2(at + Vector2i(1, 0))
	Crime.notice(sim, one)
	check_eq(Morale.complaints(sim, one).get(B.Complaint.ROBBED, 0), B.COMPLAINTS[B.Complaint.ROBBED], "what one costs")
	for i in 5:
		sim.wrecks.append(Vector3i(at.x + i + 1, at.y, sim.day() + 9))
	check_eq(Crime.weighs(sim, one), Crime.COUNTS, "how much six weigh")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")


func test_crime_the_watch_clears_up() -> void:
	var sim := _town()
	var watch := _built(sim, Defs.WATCH_HOUSE, sim.map.landing + sim.map.inland() * 8)
	sim.apply_command({"type": "hire", "id": watch.id})
	var at := Colony.NOWHERE
	for cell in WorldMap.cells_in(watch.rect().grow(6)):
		if sim.map.is_walkable(cell) and sim.map.reachable(sim.settlers[0].cell(), cell):
			at = cell
	sim.wrecks.append(Vector3i(at.x, at.y, sim.day() + 90))
	_run_until(sim, func() -> bool: return sim.wrecks.is_empty(), 20)
	check(sim.wrecks.is_empty(), "nobody cleared the barrel away")


## Once anything has been stolen, a constable is with every ship until he is taken, and never more than there is room for.
func test_crime_constable() -> void:
	var sim := _survival()
	sim.hands = 1
	sim.thefts = 1
	for day: int in [80, 150, 170, 260]:
		sim.tick_count = day * B.TICKS_PER_DAY
		for are_pleased: bool in [false, true]:
			Cards.deal(sim, are_pleased)
			check(_dealt(sim).has(Cards.Card.CONSTABLE) and sim.hand.size() == (4 if are_pleased else 3), "on day %d they are %s" % [day, _dealt(sim)])
	Cards.take(sim, Cards.Card.CONSTABLE, "John Dogge")
	Cards.deal(sim, false)
	check(not _dealt(sim).has(Cards.Card.CONSTABLE), "another one comes")
