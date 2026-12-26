extends "res://tests/test_turning.gd"
## What is drawn on the open ground round buildings: it must never get in the way.

const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const YardsView := preload("res://scripts/view/map/yards_view.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_yards_")


func _yards(sim: Colony) -> YardsView:
	var noise := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_R8))
	var land := LandView.new()
	land.setup(sim.map, noise)
	root.add_child(land)
	var yards := YardsView.new()
	yards.setup(land, BuildingModels.new(noise))
	root.add_child(yards)
	yards.show_state(sim)
	return yards


func _check_clear(sim: Colony, yards: YardsView, when: String) -> void:
	for cells: Array in [yards.things.keys(), yards.trodden.keys()]:
		for cell: Vector2i in cells:
			check(sim.building_at(cell) == null and not sim.map.is_water(cell), "something is in the way at %s, %s" % [cell, when])
	for cell in yards.things:
		check(sim.map.is_walkable(cell) and not yards.trodden.has(cell), "something is badly placed at %s, %s" % [cell, when])


func test_yards_stay_out_of_the_way() -> void:
	for facing in 4:
		var sim := _colony()
		var yards := _yards(sim)
		check(yards.things.is_empty() and yards.trodden.is_empty(), "there are yards before anything is built")
		for kind: String in [Defs.STOREHOUSE, Defs.WELL, Defs.BUNKHOUSE, Defs.KITCHEN, Defs.CHAPEL, Defs.WATCH_HOUSE, Defs.COOK_FIRE, Defs.SMOKEHOUSE]:
			_turned(sim, kind, facing)
			yards.show_state(sim)
			_check_clear(sim, yards, "with a %s, turned %d" % [kind, facing])
		# Nothing is left out unless there is no room for it by the walls.
		var built_on: Dictionary[Vector2i, bool] = {}
		var wanted := 0
		var room := 0
		for building in sim.buildings:
			for cell in WorldMap.cells_in(building.rect()):
				built_on[cell] = true
		for building in sim.buildings:
			wanted += YardsView.THINGS.get(building.kind, {}).size()
			if YardsView.THINGS.has(building.kind):
				room += sim.map.cells_beside(building.rect()).filter(func(cell: Vector2i) -> bool: return yards._has_room(sim, cell, built_on)).size()
		check(yards.things.size() == wanted or room < wanted - yards.things.size(), "%d things of %d, and room for %d more, turned %d" % [yards.things.size(), wanted, room, facing])
		check(yards.things.size() >= 3, "only %d things, turned %d" % [yards.things.size(), facing])
		check(yards.trodden.size() >= 8, "paths cover only %d cells, turned %d" % [yards.trodden.size(), facing])

		# Drawing them changes nothing in the colony.
		var before := sim.to_json()
		yards._lay_out(sim)
		check_eq(sim.to_json(), before, "the colony after drawing its yards")

		# Goods put down on something hide it, for as long as they are there.
		var covered: Vector2i = yards.things.keys()[0]
		var pile := Vector3i(covered.x, covered.y, B.Good.FOOD)
		sim.piles[pile] = 1
		sim.revision += 1
		yards.show_state(sim)
		check(not yards.things[covered].visible, "a barrel lies in a bench")
		sim.piles.erase(pile)
		sim.revision += 1
		yards.show_state(sim)
		check(yards.things[covered].visible, "it didn't come back")

		# Anything can be built there, and then it goes.
		var is_free := false
		for cell: Vector2i in yards.things.keys():
			if Construction.placement_problem(sim, Defs.COOK_FIRE, cell) == "":
				_place_at(sim, Defs.COOK_FIRE, cell)
				yards.show_state(sim)
				check(not yards.things.has(cell), "it is still there under a building site")
				is_free = true
				break
		if facing == 0:
			check(is_free, "nothing can be built where people left things")
		_check_clear(sim, yards, "with a site on one")


## A yard goes when its building does.
func test_yards_go_with_their_building() -> void:
	for kind: String in [Defs.BUNKHOUSE, Defs.HOUSE]:
		var sim := _colony()
		var yards := _yards(sim)
		var house := _turned(sim, kind, 1)
		yards.show_state(sim)
		check(yards.things.size() >= 3 and not yards.trodden.is_empty(), "a %s has no yard" % kind)
		check_eq(sim.apply_command({"type": "dismantle", "id": house.id}), "", "dismantling the %s" % kind)
		sim.apply_command({"type": "dev_finish", "id": house.id})
		yards.show_state(sim)
		check(sim.building_by_id(house.id) == null, "the %s is still there" % kind)
		check(yards.things.is_empty() and yards.trodden.is_empty(), "the %s's yard is still there" % kind)
