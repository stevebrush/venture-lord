extends "res://scripts/view/modal.gd"
## Opens when explorers first reach the town of a people the colony hasn't met, or when some
## of them first come to the colony. It says who they are and how they feel. It keeps to the
## right, so that the town, or whoever has come, can be seen beside it.

signal closed

const Colony := preload("res://scripts/sim/colony.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")

const WIDTH := 430.0
const FROM := 0.5  ## How much of the screen is left clear for the town.
const SHADE := 0.18

var _title: Label
var _welcome: Label
var _feeling: Label
var _bar: ProgressBar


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
	var done := Widgets.button("Well met")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: closed.emit())
	column.add_child(done)


## `meeting` is one of Colony.meetings. Nobody "went" if they came to the colony instead.
func open(sim: Colony, meeting: Dictionary) -> void:
	var people: Dictionary = Peoples.PEOPLES[meeting["who"]]
	_title.text = "The %s" % people["name"]
	var leader: String = "%s, their weroance, or leader," % people["leader"] if people.has("history") else people["leader"]
	_welcome.text = "The smoke was from their town. %s shares a pipe with your party and gives them food. Then he asks why they have come." % leader
	if meeting["went"] == 0 and sim.picks_work:
		_welcome.text = "A few of them walk into your camp, with their leader. They have watched your smoke for weeks, and want to see who is making it. They have brought things to trade."
	elif meeting["went"] == 0:
		_welcome.text = "%s walks into your camp with a hundred armed men. You have landed on his country. He makes signs that you may have some of it, and that you should lay down your weapons." % leader
	elif people.has("welcome"):
		_welcome.text = people["welcome"]
	var regard := sim.neighbors.regard
	for goal in sim.others:
		if sim.others[goal].who == meeting["who"]:
			regard = sim.others[goal].regard
	_feeling.text = Widgets.sentence(Widgets.feeling(regard))
	Widgets.fill_bar(_bar, regard / 100.0, 0 if regard >= 50 else (1 if regard >= 30 else 2))
	visible = true
