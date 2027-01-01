extends "res://scripts/view/modal.gd"
## How a chapter ended: victory or defeat, with what became of the colony beside what really did. After a defeat there is one thing
## to try, and a way back to the start of each season that was played. See chapter.gd.

signal restarted
signal left  ## For the main screen.
signal season_chosen(season: Chapter.Season)

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Health := preload("res://scripts/sim/health.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Saves := preload("res://scripts/view/saves.gd")
const Story := preload("res://scripts/sim/story.gd")
const Standing := preload("res://scripts/sim/standing.gd")

const WIDTH := 460.0
const TITLE := 40
const MOST := 4  ## Things that people died of.
const FEVERS := "fevers"
const OF := {"hunger": "hunger", "fighting": "fighting", "exploring": "exploring", "sickness": FEVERS}
## What to do otherwise another time, by what killed the most.
const TIPS := {
	Health.Group.WATER: "Foul water killed the most. The river is bad from June to August, so dig a well as soon as you have a cook fire.",
	Health.Group.AIR: "Bad air killed the most. Keep homes and cook fires off the marsh, and bury the dead.",
	Health.Group.COLD: "The cold killed the most. Have a bed for everyone by October, and firewood laid in until spring.",
	Health.Group.CAUGHT: "Most died of what they caught from each other. Put up a sick tent early, away from where people sleep.",
	"hunger": "Hunger killed the most. Build more seine landings in summer, and a hunter's camp before the fish go in November.",
	"fighting": "Fighting killed the most. Close the wall first, and keep men at its bulwarks.",
}

var tip := Widgets.paragraph(WIDTH)
var back := HBoxContainer.new()  ## A button for each season there is a way back to.
var _title := Widgets.title()
var _text := Widgets.paragraph(WIDTH)
var _facts := RowGrid.new()
var _back_to := Widgets.label("Try again from the start of")
var _again := Widgets.button("Start again")


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title.add_theme_font_size_override("font_size", TITLE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	column.add_child(_text)
	column.add_child(HSeparator.new())
	column.add_child(_facts)
	column.add_child(tip)
	column.add_child(HSeparator.new())
	column.add_child(_back_to)
	back.add_theme_constant_override("separation", 10)
	column.add_child(back)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_again.pressed.connect(func() -> void: restarted.emit())
	buttons.add_child(_again)
	var quit := Widgets.button("Quit to main screen")
	quit.pressed.connect(func() -> void: left.emit())
	buttons.add_child(quit)


func open(sim: Colony) -> void:
	var is_won := sim.ending == Standing.Ending.WON
	_title.text = "VICTORY!" if is_won else "DEFEAT"
	Widgets.tint(_title, Widgets.LEAF if is_won else Widgets.WAX)
	_text.text = _what_happened(sim, is_won)
	_facts.show_rows(_rows(sim))
	tip.text = "" if is_won else _tip(sim)
	tip.visible = tip.text != ""
	Widgets.clear(back)
	for season: Chapter.Season in Chapter.SEASONS:
		if not is_won and has_kept(sim, season):
			var button := Widgets.button(Widgets.SEASONS[season].capitalize())
			button.pressed.connect(func() -> void: season_chosen.emit(season))
			back.add_child(button)
	_back_to.visible = back.get_child_count() > 0
	back.visible = _back_to.visible
	_again.visible = not is_won
	visible = true


## Whether there is a copy of this very game from the start of one.
static func has_kept(sim: Colony, season: Chapter.Season) -> bool:
	if sim.day() < Chapter.begins_on(season):
		return false
	var about := Saves.describe(Saves.of_season(season))
	return not about.is_empty() and about["fits"] and about["colony"] == str(sim.rng.seed)


static func _what_happened(sim: Colony, is_won: bool) -> String:
	if is_won:
		return "The First Winter is over. %d of you have lived to see the spring." % sim.settlers.size()
	if sim.settlers.is_empty():
		return "There is nobody left. The next ship will find empty houses."
	return "The First Winter was too hard. Only %d of you are left, and it took %d." % [sim.settlers.size(), Chapter.wanted(sim)]


static func _rows(sim: Colony) -> Array[Dictionary]:
	var rows: Array[Dictionary] = [{"heading": "Alive", "text": "%d, and %d dead" % [sim.settlers.size(), sim.dead.size()]}]
	var found := -1 if sim.ship.landings.is_empty() else int(sim.ship.landings[0].get("found", -1))
	if found >= 0:
		rows.append({"heading": "When Newport came back", "text": "%d were alive. In life it was about %d" % [found, Chapter.REALLY]})
	var causes: Array[String] = []
	for each in Chapter.died_of(sim).slice(0, MOST):
		causes.append("%s %d" % [_called(each[0]), each[1]])
	if not causes.is_empty():
		rows.append({"heading": "What killed them", "text": Widgets.sentence(", ".join(causes))})
	rows.append({"heading": "Sickness", "text": "%d fell sick" % sim.fell_sick})
	rows.append({"heading": "Food", "text": "%d barrels caught, hunted and grown" % (sim.barrels_caught + sim.deer_taken + sim.fowl_taken + sim.corn_grown)})
	rows.append({"heading": "", "text": "%d eaten, and %d lost to rot and rats" % [sim.barrels_cooked + sim.barrels_eaten_cold, sim.barrels_spoiled + sim.barrels_gnawed]})
	rows.append({"heading": "Lumber", "text": "%d loads cut from %d trees, and %d used" % [sim.loads_cut, sim.trees_felled, maxi(0, sim.lumber_had + sim.loads_cut - sim.total_stored(B.Good.TIMBER) - sim.total_on_ground(B.Good.TIMBER))]})
	for page in sim.journal:
		if int(page["page"]) == Story.Page.FIRE:
			rows.append({"heading": "The great fire", "text": "Took %s and %s of food" % ["1 building" if page["lost"] == 1 else "%d buildings" % page["lost"], Widgets.barrels(page["food"])]})
	rows.append({"heading": "Thefts", "text": "%d, and %d thieves caught" % [sim.thefts, sim.thieves_caught] if sim.thefts > 0 else "None"})
	var built := sim.buildings.filter(func(each: Building) -> bool: return each.done and each.kind != Defs.LANDING and not each.is_ruin()).size()
	rows.append({"heading": "The town", "text": "%d buildings, and %s of food" % [built, Widgets.barrels(sim.total_food())]})
	return rows


static func _called(what: Variant) -> String:
	return Widgets.GROUPS[what] if what is int else OF.get(what, what)


## For the commonest that anything can be done about.
static func _tip(sim: Colony) -> String:
	for each in Chapter.died_of(sim):
		if TIPS.has(each[0]):
			return TIPS[each[0]]
	return ""
