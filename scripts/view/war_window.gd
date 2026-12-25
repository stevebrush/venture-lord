extends "res://scripts/view/modal.gd"
## Stops the game when they come, for the governor to say what is to be done, and again to hear
## how it ended. Captain Hale does the talking. It stands to one side, with the place in sight.

signal ordered(order: Battle.Order)
signal read
## The player wants the Build window, at this kind of building.
signal build_wanted(kind: String)

const Battle := preload("res://scripts/sim/battle.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")
const WarWords := preload("res://scripts/view/war_words.gd")

const FROM := 0.42  ## How far across the screen the window's side of it begins.
const SHADE := 0.12
const WIDTH := 350.0
const PICTURE := Vector2(110, 132)
const CHOICE := Vector2(210, 44)

var choices: Dictionary[int, Button] = {}  ## By Battle.Order.
var done: Button
var go: Button  ## To the Build window.
var _title: Label
var _words: Label
var _facts: Label
var _list: GridContainer
var _build := ""


func _init() -> void:
	super()
	shade.color.a = SHADE
	middle.anchor_left = FROM
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 16)
	column.add_child(across)
	var face := TextureRect.new()
	face.custom_minimum_size = PICTURE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	face.texture = Portrait.of(Widgets.SOLDIER)
	across.add_child(face)
	var beside := VBoxContainer.new()
	beside.add_theme_constant_override("separation", 8)
	across.add_child(beside)
	_words = Widgets.paragraph(WIDTH)
	beside.add_child(_words)
	var who := Widgets.label("— %s" % Widgets.SOLDIER)
	Widgets.tint(who, Widgets.INK_FADED)
	beside.add_child(who)
	_facts = Widgets.paragraph(WIDTH + PICTURE.x + 16.0)
	column.add_child(_facts)
	_list = GridContainer.new()
	_list.columns = 2
	_list.add_theme_constant_override("h_separation", 14)
	_list.add_theme_constant_override("v_separation", 8)
	column.add_child(_list)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	go = Widgets.button("")
	go.custom_minimum_size.x = 130
	go.pressed.connect(func() -> void: build_wanted.emit(_build))
	buttons.add_child(go)
	done = Widgets.button("Okay")
	done.custom_minimum_size.x = 130
	done.pressed.connect(func() -> void: read.emit())
	buttons.add_child(done)


## They are coming: a button for each thing that can be done, with what he thinks of it.
func open_alarm(sim: Colony) -> void:
	_title.text = WarWords.alarm_title(sim)
	_words.text = "“%s”" % WarWords.alarm(sim)
	_facts.hide()
	_list.show()
	go.hide()
	done.hide()
	Widgets.clear(_list)
	choices.clear()
	for order in Fighting.choices(sim):
		var button := Widgets.button(WarWords.choice(sim, order))
		button.custom_minimum_size = CHOICE
		button.disabled = Fighting.problem(sim, order) != ""
		button.pressed.connect(func() -> void: ordered.emit(order))
		_list.add_child(button)
		choices[order] = button
		var opinion := Widgets.paragraph(WIDTH + PICTURE.x - CHOICE.x)
		opinion.text = WarWords.opinion(sim, order)
		opinion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Widgets.tint(opinion, Widgets.INK_FADED)
		_list.add_child(opinion)
	visible = true


## `given` is one of WarState.notices.
func open_notice(sim: Colony, given: Dictionary) -> void:
	var said := WarWords.notice(sim, given)
	_title.text = said["title"]
	_words.text = "“%s”" % said["say"]
	_facts.text = "\n".join(said["facts"])
	_facts.visible = _facts.text != ""
	_list.hide()
	_build = said["build"]
	go.visible = _build != ""
	if go.visible:
		go.text = "Build a %s" % String(Defs.DEFS[_build]["name"]).to_lower()
	done.show()
	visible = true
