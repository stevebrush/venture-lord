extends VBoxContainer
## The page of a building's window that says what it has made, used and lost. See tally.gd.

const Building := preload("res://scripts/sim/building.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Tally := preload("res://scripts/sim/tally.gd")
const TallyTable := preload("res://scripts/view/tally_table.gd")

const MADE := "Made"
const USED := "Used"
const LOST := "Lost"
const DONE := "Done"
const IN_A_STORE := {LOST: {Tally.What.SPOILED: "Barrels spoiled", Tally.What.GNAWED: "Eaten by rats", Tally.What.STOLEN: "Stolen"}}
const AT_A_FIRE := {MADE: {Tally.What.MEALS: "Meals"}, USED: {Tally.What.FOOD: "Barrels of food", Tally.What.WOOD: "Firewood"}}
const AT_HOME := {USED: {Tally.What.WOOD: "Firewood"}}
## What is worth telling of each kind of building, under a heading for each sort.
const TELLS := {
	Defs.LUMBER_CAMP: {MADE: {Tally.What.LUMBER: "Lumber", Tally.What.TREES: "Trees felled"}},
	Defs.COOK_FIRE: AT_A_FIRE, Defs.KITCHEN: AT_A_FIRE,
	Defs.FISHING_STAGE: {MADE: {Tally.What.CATCH: "Barrels of fish"}},
	Defs.HUNTING_CAMP: {MADE: {Tally.What.CATCH: "Barrels of meat"}},
	Defs.SMOKEHOUSE: {MADE: {Tally.What.SMOKED: "Barrels smoked"}, USED: {Tally.What.WOOD: "Firewood"}},
	Defs.FIELD: {MADE: {Tally.What.HARVEST: "Barrels picked"}},
	Defs.HOMESTEAD: {MADE: {Tally.What.HARVEST: "Barrels sent"}},
	Defs.HOG_PEN: {MADE: {Tally.What.PORK: "Barrels of pork"}},
	Defs.TAR_KILN: {MADE: {Tally.What.TAR: "Barrels of tar"}, USED: {Tally.What.STUMPS: "Stumps"}},
	Defs.PUBLIC_HOUSE: {MADE: {Tally.What.DRINKS: "Drinks served"}, USED: {Tally.What.WHEAT: "Barrels of wheat", Tally.What.WOOD: "Firewood"}},
	Defs.WORKSHOP: {DONE: {Tally.What.FIXED: "Breakdowns fixed", Tally.What.INSPECTED: "Inspections"}, USED: {Tally.What.FOOD: "Barrels of food", Tally.What.REPAIRS: "Lumber"}},
	Defs.GRAVEYARD: {DONE: {Tally.What.BURIED: "Burials"}},
	Defs.WATCH_HOUSE: {DONE: {Tally.What.CAUGHT: "Thieves caught"}, USED: {Tally.What.FOOD: "Barrels of food"}},
	Defs.SICK_TENT: {DONE: {Tally.What.PATIENTS: "Patients"}},
	Defs.SICK_HOUSE: {DONE: {Tally.What.PATIENTS: "Patients"}, USED: {Tally.What.FOOD: "Barrels of food"}},
	Defs.STOREHOUSE: IN_A_STORE, Defs.OUTPOST: IN_A_STORE, Defs.LANDING: IN_A_STORE,
	Defs.BUNKHOUSE: AT_HOME, Defs.HUT: AT_HOME,
}

var _rows: RowGrid
var _table: TallyTable


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_table = TallyTable.new()
	add_child(_table)
	_rows = RowGrid.new()
	_rows.wraps = true
	add_child(_rows)


static func has_any(building: Building) -> bool:
	return TELLS.has(building.kind)


## `rows` are what else there is to say, such as how much it brings in a week.
func show_state(building: Building, rows: Array[Dictionary]) -> void:
	var lines: Array[Array] = []
	var sorts: Dictionary = TELLS[building.kind]
	for sort: String in sorts:
		if sorts.size() > 1:
			lines.append([sort])
		for what: Tally.What in sorts[sort]:
			lines.append([sorts[sort][what]] + Tally.When.values().map(func(when: Tally.When) -> String: return str(Tally.of(building, what, when))))
	_table.show_lines(lines)
	_rows.show_rows(rows)
