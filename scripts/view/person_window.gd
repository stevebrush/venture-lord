extends "res://scripts/view/float_window.gd"
## One person, clicked on the map: what they are doing, what they need and what they think. Only where people
## have needs. See needs.gd.

signal find_wanted(id: int)

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const NAMES := ["Food", "Rest", "Company", "Faith", "Morale"]  ## All but the first and last by Needs.Need.
const WIDTH := 330.0
const BAR := Vector2(200, 13)
const THOUGHTS := 4  ## The most shown, so that the window stays the same size.
const LINE := 21.0

var chosen := -1

var _doing: Label
var _bars: Array[ProgressBar] = []
var _says: Label


func _init() -> void:
	super(false, Vector2(SIDE, TOP))
	_doing = Widgets.paragraph(WIDTH)
	_doing.custom_minimum_size.y = LINE * 2.0
	body.add_child(_doing)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	body.add_child(grid)
	for each: String in NAMES:
		var heading := Widgets.label(each)
		Widgets.tint(heading, Widgets.INK_FADED)
		grid.add_child(heading)
		var bar := Widgets.bar()
		bar.custom_minimum_size = BAR
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		_bars.append(bar)
	_says = Widgets.paragraph(WIDTH)
	_says.custom_minimum_size.y = LINE * THOUGHTS
	body.add_child(_says)
	var find := Widgets.button("Find")
	find.tooltip_text = "Show where they are"
	find.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	find.pressed.connect(func() -> void: find_wanted.emit(chosen))
	body.add_child(find)


func open(sim: Colony, id: int) -> void:
	chosen = id
	show()
	refresh(sim)


func refresh(sim: Colony) -> void:
	if not visible:
		return
	var who := sim.settler_by_id(chosen)
	if who == null:
		hide()
		return
	stay_on_screen()
	_title.text = who.name
	var trade := Widgets.trade(who)
	_doing.text = "%s%s" % ["%s. " % Widgets.sentence(trade) if trade != "" else "", Widgets.sentence(Widgets.person_doing(sim, who))]
	Widgets.fill_bar(_bars[0], 1.0 - who.hunger / float(B.DEAD_AT), who.hunger_state())
	for need in who.needs.size():
		var left := who.needs[need]
		Widgets.fill_bar(_bars[need + 1], left / 100.0, 2 if left < Needs.BARE else 1 if left < Needs.LOW else 0)
	Widgets.fill_bar(_bars[-1], who.morale / 100.0, 2 if who.morale < B.WORKS_AGAIN_AT else 1 if who.morale < 55 else 0)
	var lines := Widgets.thoughts(sim, who).slice(0, THOUGHTS).map(func(line: String) -> String: return "“%s.”" % line)
	_says.text = "\n".join(lines)
