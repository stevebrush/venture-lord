extends "res://tests/test_homesteads.gd"
## Children, the nine-pin court, sharing food out between storehouses, marsh, and where people walk, where people choose
## their own work.

const Beds := preload("res://scripts/sim/beds.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Children := preload("res://scripts/sim/children.gd")
const Footfall := preload("res://scripts/sim/footfall.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_life_")


func _stand(sim: Colony, kind: String, from := 10) -> Building:
	var made := Construction.add_building(sim, kind, _room(sim, kind, from), 0)
	made.delivered = int(made.def()["timber"])
	Construction.finish(sim, made)
	return made


func _same_after_loading(sim: Colony) -> void:
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")


func test_life_children() -> void:
	var sim := _survival()
	var place := _begun(sim)
	_run_until(sim, func() -> bool: return place.done, 80)
	Children.new_day(sim)
	check(place.next_child >= sim.day() + 170 and place.next_child <= sim.day() + 230, "when the first is due")
	place.next_child = sim.day()
	Children.new_day(sim)
	check(sim.children.is_empty(), "a child with no church near")
	var church := Construction.add_building(sim, Defs.CHAPEL, place.cell + Vector2i(0, 6), 0)
	church.done = true
	for i in 5:
		place.next_child = sim.day()
		Children.new_day(sim)
	check_eq(sim.children.size(), Children.MOST, "how many children")
	var father := sim.settlers.filter(func(each: Settler) -> bool: return each.site == place.id)[0] as Settler
	check(sim.children.all(func(each: Dictionary) -> bool: return String(each["name"]).ends_with(father.name.get_slice(" ", 1))), "what they are called")
	_same_after_loading(sim)
	var before := sim.settlers.size()
	for child in sim.children:
		child["born"] = sim.day() - Children.GROWN
	var girls := sim.children.filter(func(each: Dictionary) -> bool: return each["is_girl"]).size()
	Children.new_day(sim)
	check_eq(sim.settlers.size(), before + Children.MOST, "who grew up")
	check(sim.children.is_empty(), "they are still children")
	check_eq(sim.settlers.slice(-Children.MOST).filter(func(each: Settler) -> bool: return each.is_woman).size(), girls, "how many are women")
	var born := 0
	for i in 400:
		place.children_had = 0
		Children.bear(sim, place)
		born += int(sim.children.pop_back()["is_girl"])
	check(born > 220 and born < 300, "%d of 400 are girls" % born)


func test_life_nobody_marries_their_own() -> void:
	var sim := _survival()
	_stand(sim, Defs.CHAPEL)
	sim.apply_command({"type": "dev_women", "count": 1})
	var bride: Settler = sim.settlers.back()
	for settler in sim.settlers:
		settler.came = -100
		if settler != bride:
			settler.name = settler.name.get_slice(" ", 0) + " " + bride.name.get_slice(" ", 1)
	while Calendar.weekday(sim.day()) != Calendar.SUNDAY:
		sim.tick_count += B.TICKS_PER_DAY
	Weddings.new_day(sim)
	check_eq(Weddings.single_women(sim), 1, "she married a brother")
	sim.settlers[0].name = "Tom Other"
	Weddings.new_day(sim)
	check_eq(bride.spouse, sim.settlers[0].id, "whom she married")


func _saturday(sim: Colony) -> void:
	while Calendar.weekday(sim.day()) != NinePins.SATURDAY:
		sim.tick_count += B.TICKS_PER_DAY
	sim.tick_count += NinePins.FROM - sim.tick_count % B.TICKS_PER_DAY
	sim.weather.raining = false


func test_life_nine_pins() -> void:
	var sim := _survival()
	check_eq(Construction.waits_for(sim, Defs.NINE_PINS), Defs.Unlock.CARD, "what a court waits for")
	Cards.take(sim, Cards.Card.TURNER, "Hugh")
	check_eq(Construction.waits_for(sim, Defs.NINE_PINS), Defs.Unlock.NONE, "what it waits for now")
	var court := _stand(sim, Defs.NINE_PINS)
	sim.weather.raining = false
	check_eq(NinePins.gives(sim, court), 0, "with nobody to set up the pins")
	sim.settlers[0].site = court.id
	check_eq(NinePins.gives(sim, court), 0 if Calendar.weekday(sim.day()) == Calendar.SUNDAY and sim.keeps_sabbath else NinePins.GIVES, "on an ordinary day")
	var by := func(cells: int) -> Rect2i: return Rect2i(court.rect().position + Vector2i(cells, 0), court.rect().size)
	var far := int(B.PINS_WITHIN) + court.rect().size.x / 2  # Where the last cell that it reaches is the first of the other's.
	check(JobRating.parts(sim, by.call(far)).has(JobRating.Part.COMPANY), "it counts for no rating")
	check(not JobRating.parts(sim, by.call(far + 1)).has(JobRating.Part.COMPANY), "it counts as far as a public house")
	sim.weather.raining = true
	check_eq(NinePins.gives(sim, court), 0, "in the rain")
	_saturday(sim)
	check_eq(NinePins.gives(sim, court), NinePins.MATCH_GIVES, "at a match")
	var worker := sim.settlers[1]
	var store := _stand(sim, Defs.LUMBER_CAMP)
	worker.site = store.id
	worker.pos = Vector2(court.cell + Vector2i(0, 4))
	worker.needs[Needs.Need.COMPANY] = 50
	check(NinePins.calls(sim, worker) == court, "nobody leaves their work to watch")
	worker.needs[Needs.Need.COMPANY] = 80
	check(NinePins.calls(sim, worker) == null, "someone who has had enough goes")
	worker.needs[Needs.Need.COMPANY] = 50
	worker.pos = Vector2(court.cell + Vector2i(0, 25))
	check(NinePins.calls(sim, worker) == null, "someone far away goes")


func test_life_a_crowd_watches() -> void:
	var sim := _survival()
	Cards.take(sim, Cards.Card.TURNER, "Hugh")
	var court := _stand(sim, Defs.NINE_PINS, 6)
	_saturday(sim)
	sim.tick_count -= 100
	for settler in sim.settlers:
		settler.needs[Needs.Need.COMPANY] = 30
		settler.pos = Vector2(court.cell + Vector2i(1, 4))
	var most := 0
	var is_kept := false
	for i in 200:
		sim.weather.raining = false
		sim.tick()
		is_kept = is_kept or Needs.is_kept(sim, court)
		most = maxi(most, Needs.visitors(sim, court).filter(func(each: Settler) -> bool: return each.staying > 0).size())
	check(is_kept, "nobody set up the pins")
	check(most >= 12, "only %d came to watch" % most)
	check(sim.settlers.any(func(each: Settler) -> bool: return each.needs[Needs.Need.COMPANY] >= 80), "it did nobody any good")


func test_life_stores_even_out() -> void:
	var sim := _survival()
	sim.buildings[0].stock.clear()
	var full := _stand(sim, Defs.STOREHOUSE)
	var empty := _stand(sim, Defs.STOREHOUSE)
	full.add(B.Good.FOOD, 160)
	for settler in sim.settlers:
		settler.pos = Vector2(sim.map.cells_beside(full.rect())[0])
	sim.needs_off = true
	_run(sim, 3)
	check_eq(empty.food(), 0, "they moved it before there were rats")
	sim.rats_from = 0
	_run(sim, 8)
	check(absi(full.food() - empty.food()) <= B.EVEN_OUT + 8 and full.food() + empty.food() >= 150, "%d and %d" % [full.food(), empty.food()])


func test_life_marsh() -> void:
	var sim := _survival()
	for kind: String in [Defs.COOK_FIRE, Defs.KITCHEN, Defs.SICK_HOUSE, Defs.BUNKHOUSE, Defs.STOREHOUSE]:
		var place := Building.new()
		place.kind = kind
		place.boggy = true
		check_eq(place.is_bad_on_marsh(true), kind != Defs.STOREHOUSE, "%s on marsh" % kind)
		check_eq(place.is_bad_on_marsh(false), kind == Defs.BUNKHOUSE, "%s on marsh at Jamestown" % kind)
	var ward := _stand(sim, Defs.SICK_HOUSE)
	var ill := sim.settlers[0]
	ill.sick = 5
	ill.task = Settler.Task.VISIT
	ill.seeks = Needs.Need.CARE
	ill.staying = 1
	ill.to_id = ward.id
	check_eq(Needs.danger(sim, ill), Needs.BED_DIES, "in a bed")
	ward.boggy = true
	check_eq(Needs.danger(sim, ill), 85, "in a bed on marsh")


## The sick go to the closest sick house with a bed, however far off it is.
func test_life_ward_reach() -> void:
	var sim := _survival()
	var ward := _stand(sim, Defs.SICK_HOUSE, 30)
	var ill := sim.settlers[0]
	ill.sick = 5
	ill.pos = Vector2(sim.map.start)
	check(Needs.see_to(sim, ill) and ill.to_id == ward.id, "it is too far for the sick")
	check_eq(Needs.visitors(sim, ward).size(), 1, "who goes there")


## After a shift, people take the nearest bed that nobody is using, and no fewer have one for it.
func test_life_beds() -> void:
	var sim := _survival()
	var far := _stand(sim, Defs.BUNKHOUSE, 30)
	var near := _stand(sim, Defs.BUNKHOUSE, 5)
	var camp := _stand(sim, Defs.LUMBER_CAMP, 12)
	Housing.house_people(sim)
	check_eq(Housing.housed(sim), mini(60, sim.settlers.size()), "as many as there are beds")
	check_eq(Camp.tents(sim).size(), ceili((sim.settlers.size() - 60) / 5.0), "a tent for every five of the rest")
	var tired: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.home == far.id)[0]
	tired.pos = Vector2(near.cell)
	var others := sim.settlers.filter(func(each: Settler) -> bool: return each.home == near.id)
	Beds.after_shift(sim, tired)
	check_eq(tired.home, far.id, "a bed that somebody is using was taken")
	others[0].site = camp.id
	Beds.after_shift(sim, tired)
	check_eq(tired.home, near.id, "the bed of someone at work")
	check_eq(others[0].home, far.id, "who has the other one now")
	var outside: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.home == 0)[0]
	outside.pos = Vector2(far.cell)
	Beds.after_shift(sim, outside)
	check(outside.home == far.id and others[0].home == 0, "nobody without a bed can get one")
	check_eq(Housing.housed(sim), mini(60, sim.settlers.size()), "as many as before")
	check(not Camp.sleeps_out(sim, others[0]) and Camp.sleeps_at(sim, others[0]) == 0, "somebody sleeps at their work")
	camp.fitted = true
	Housing.house_people(sim)
	check_eq(others[0].home, camp.id, "the crew's cabin")
	var holders := func() -> int: return sim.settlers.filter(func(each: Settler) -> bool: return each.home == camp.id).size()
	check_eq(holders.call(), 1, "others sleep in it")
	camp.closed = true
	Housing.house_people(sim)
	check_eq(holders.call(), 0, "a cabin at a place that is shut has people in it")
	_same_after_loading(sim)


func test_life_footfall() -> void:
	var sim := _survival()
	var at := _room(sim, Defs.BUNKHOUSE)
	var rect := Construction.plan_building(sim, Defs.BUNKHOUSE, at).rect()
	check_eq(Footfall.detour(sim, rect)["trips"], 0, "where nobody walks")
	for day in 12:
		for trip in 20:
			for x in range(rect.position.x - 2, rect.end.x + 2):
				Footfall.tread(sim, Vector2i(x, rect.position.y))
		if day < 11:
			sim.tick_count += B.TICKS_PER_DAY
			Footfall.new_day(sim)
	check(absf(Footfall.a_day(sim, rect.position) - 20.0) < 1.5, "%.1f a day" % Footfall.a_day(sim, rect.position))
	var found := Footfall.detour(sim, rect)
	check(absi(found["trips"] - 20) <= 1 and found["farther"] >= 1, "whose way it is in: %s" % found)
	check(not Footfall.is_in_the_way({"trips": 9, "farther": 1}) and Footfall.is_in_the_way({"trips": 9, "farther": -1}), "how much is worth telling")
	check(Footfall.blocks(Defs.BUNKHOUSE) and not Footfall.blocks(Defs.NINE_PINS), "what blocks the way")
	_same_after_loading(sim)
	var other := _survival()
	other.trod.clear()
	_run(other, 2)
	check(other.trod.size() > 50, "nobody has walked anywhere")
