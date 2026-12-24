extends "res://scripts/view/modal.gd"
## Opens when explorers first reach the town of a people the colony hasn't met, or when some
## of them first come to the colony. It says who they are, how they feel, and what is possible
## now. It keeps to the right, so that the town, or whoever has come, can be seen beside it.

signal closed

const Colony := preload("res://scripts/sim/colony.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")

const WIDTH := 430.0
const FROM := 0.5  ## How much of the screen is left clear for the town.
const SHADE := 0.18

var _title: Label
var _welcome: Label
var _reaction: Label
var _feeling: Label
var _bar: ProgressBar
var _next: Array[Label] = []


func _init() -> void:
	super()
	shade.color.a = SHADE
	middle.anchor_left = FROM
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_welcome = Widgets.paragraph(WIDTH)
	column.add_child(_welcome)
	_reaction = Widgets.paragraph(WIDTH)
	column.add_child(_reaction)

	column.add_child(Widgets.section("How they feel about you"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	_feeling = Widgets.label()
	_feeling.custom_minimum_size.x = 90
	row.add_child(_feeling)
	_bar = Widgets.bar()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_bar)
	var why := Widgets.paragraph(WIDTH)
	why.text = "Fair trade and gifts make them better friends. Sending them home with nothing does the opposite."
	Widgets.tint(why, Widgets.INK_FADED)
	column.add_child(why)

	column.add_child(Widgets.section("From now on"))
	for i in 3:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		column.add_child(line)
		var dot := Widgets.picture()
		dot.texture = Widgets.icon("dot")
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(dot)
		_next.append(Widgets.paragraph(WIDTH - Widgets.ICON_SIZE - 8.0))
		line.add_child(_next[i])
	var done := Widgets.button("Well met")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: closed.emit())
	column.add_child(done)


## `meeting` is one of Colony.meetings. Nobody "went" if they came to the colony instead.
func open(sim: Colony, meeting: Dictionary) -> void:
	var people: Dictionary = Peoples.PEOPLES[meeting["who"]]
	_title.text = "The %s" % people["name"]
	_welcome.text = "The smoke rose from their town. %s, their weroance, or leader, receives your party. They are seated in silence, share a pipe and are given food. Only then does anyone ask why they have come." % people["leader"]
	_reaction.text = "They are polite, and wary. They neither want you here nor mean you harm, and will wait to see what sort of neighbors you are."
	if meeting["went"] == 0:
		_welcome.text = "The smoke up the river is from their town, and you have landed on their country. %s, their weroance, or leader, has come to see who you are, with a hundred men, all armed. By signs he asks you to lay down your weapons, and offers you as much land as you need." % people["leader"]
		_reaction.text = "They stand round your camp with bows in their hands, as many as there are of you. Nobody shoots. They will wait to see what sort of neighbors you are."
	_feeling.text = Widgets.sentence(Widgets.feeling(sim.neighbors.regard))
	Widgets.fill_bar(_bar, sim.neighbors.regard / 100.0, 0 if sim.neighbors.regard >= 50 else (1 if sim.neighbors.regard >= 30 else 2))
	_next[0].text = "%s and others will come to you every couple of months to trade %s for copper and axes." % [people["speaker"], "seed corn and food" if Trading.sells_seed(sim) else "food"]
	if sim.neighbors.is_lean(sim.day()):
		_next[0].text += " They have little to spare until their harvest in September."
	_next[1].text = "Give them a gift when they come, and they will bring you one on their next visit. Some of theirs teach you things."
	_next[2].text = "You can send people %s to trade as well. Look in Explore." % ("up the river to their town" if meeting["went"] == 0 else "here")
	visible = true
