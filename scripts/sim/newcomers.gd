extends RefCounted
## People who join the colony, at the start and off the ships, and what each of
## them is like.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Names := preload("res://scripts/sim/names.gd")
const Planters := preload("res://scripts/sim/planters.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")


## Gives everyone a demeanor, a couple of friends, and some a job they hate.
static func make_characters(sim: Colony, group: Array[Settler]) -> void:
	var order := range(group.size())
	for i in range(order.size() - 1, 0, -1):
		var other := sim.rng.randi_range(0, i)
		var kept: int = order[i]
		order[i] = order[other]
		order[other] = kept
	for i in order.size():
		var settler := group[order[i]]
		var first := mini(i / 3, maxi(1, order.size() / 3) - 1) * 3  # Threes, and maybe a four.
		for j in range(first, mini(first + 3, order.size()) if first + 6 <= order.size() else order.size()):
			if j != i:
				settler.friends.append(group[order[j]].id)
		var roll := sim.rng.randi_range(0, 99)
		for demeanor: B.Demeanor in B.DEMEANORS:
			roll -= B.DEMEANORS[demeanor]
			if roll < 0:
				settler.demeanor = demeanor
				break
		if sim.rng.randi_range(0, 99) < B.HATES_A_JOB:
			settler.hates = sim.rng.randi_range(1, Defs.Work.size() - 1) as Defs.Work
			var skilled := Defs.Work.NONE
			if settler.skill == B.Skill.WOODSMAN:
				skilled = Defs.Work.FELLING
			elif settler.skill == B.Skill.CARPENTER:
				skilled = Defs.Work.BUILDING
			elif settler.skill == B.Skill.BAKER:
				skilled = Defs.Work.COOKING
			if settler.hates == skilled:  # Nobody hates what they are good at.
				settler.hates = Defs.Work.NONE


## Of `count` people, so many are women, each with her husband. A ship brings a cooper too.
## `real` are those of them whose names are known. See planters.gd.
static func bring_settlers(sim: Colony, count: int, wives := 0, has_cooper := false, real := {}) -> void:
	var taken: Array[String] = Planters.names() if sim.ship.is_real else ([] as Array[String])
	for settler in sim.settlers:
		taken.append(settler.name)
	for who in sim.dead:
		taken.append(who["name"])
	var names := Names.pick(sim.rng, count, taken)
	var spots := Tasks.cells_around(sim, sim.buildings[0].rect(), count)
	var group: Array[Settler] = []
	for i in count:
		var settler := Settler.new()
		settler.id = sim.next_settler_id
		sim.next_settler_id += 1
		settler.name = names[i]
		settler.came = sim.day()
		settler.pos = Vector2(spots[i % spots.size()])
		settler.wait = sim.rng.randi_range(0, 200)
		settler.hunger = sim.rng.randi_range(0, B.MEAL)
		settler.burned = settler.hunger
		settler.since_meal = settler.hunger
		var turn := settler.id if sim.picks_work else i  # Many small ships come there, so it goes by everyone who has.
		if turn % B.CARPENTERS_SENT == 0:
			settler.skill = B.Skill.CARPENTER
		elif turn % B.WOODSMEN_SENT == 1:
			settler.skill = B.Skill.WOODSMAN
		elif turn % B.BAKERS_SENT == 2:
			settler.skill = B.Skill.BAKER
		elif i == 3 and has_cooper:
			settler.skill = B.Skill.COOPER
		group.append(settler)
	make_characters(sim, group)
	Planters.name_them(group, real)
	for i in mini(wives, count / 2):
		_marry(sim, group[count - 2 - i * 2], group[count - 1 - i * 2], taken)
	sim.settlers.append_array(group)


## Single women, who come by themselves. See weddings.gd.
static func bring_women(sim: Colony, count: int) -> void:
	bring_settlers(sim, count)
	var taken := _names(sim)
	for who in sim.dead:
		taken.append(who["name"])
	for settler: Settler in sim.settlers.slice(-count):
		settler.is_woman = true
		settler.skill = B.Skill.NONE
		settler.hates = Defs.Work.NONE
		settler.name = Names.of_a_woman(sim.rng, taken)
		taken.append(settler.name)


## Two of those who are here marry. She takes his name.
static func wed(sim: Colony, husband: Settler, wife: Settler) -> void:
	var called := "%s %s" % [wife.name.get_slice(" ", 0), husband.name.get_slice(" ", 1)]
	if not _names(sim).has(called):
		wife.name = called
	_bind(husband, wife)


## Somebody who has decided to stay. See cards.gd.
static func bring_one(sim: Colony, name: String) -> Settler:
	bring_settlers(sim, 1)
	var who: Settler = sim.settlers.back()
	who.name = name
	return who


static func _names(sim: Colony) -> Array[String]:
	var names: Array[String] = []
	for settler in sim.settlers:
		names.append(settler.name)
	return names


## The same with his wife. Gives the husband.
static func bring_couple(sim: Colony, name: String) -> Settler:
	bring_settlers(sim, 2, 1)
	var wife: Settler = sim.settlers.back()
	var who := sim.settler_by_id(wife.spouse)
	who.name = name
	wife.name = Names.wife_of(sim.rng, name, _names(sim))
	return who


static func _marry(sim: Colony, husband: Settler, wife: Settler, taken: Array[String]) -> void:
	wife.is_woman = true
	wife.skill = B.Skill.NONE
	wife.name = Names.wife_of(sim.rng, husband.name, taken)
	taken.append(wife.name)
	_bind(husband, wife)


static func _bind(husband: Settler, wife: Settler) -> void:
	for each: Array in [[husband, wife], [wife, husband]]:
		each[0].spouse = each[1].id
		if not each[0].friends.has(each[1].id):
			each[0].friends.append(each[1].id)
