extends "res://scripts/view/modal.gd"
## Stops the game before their town, or while people talk peace there, for the governor to say what is to be done, and to
## hear how each fight ended. Captain Hale does the talking. It stands to one side, with the place in sight.

signal ordered(order: Battle.Order)
## What to say to the neighbors, who have come with a demand.
signal answered(answer: Patience.Answer)
## What to offer for peace: one of War.Terms, or less than 0 to come away without it.
signal offered(terms: int)
signal read
## The player wants the Build window, at this kind of building.
signal build_wanted(kind: String)

const Battle := preload("res://scripts/sim/battle.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Trader := preload("res://scripts/view/portrait.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WarWords := preload("res://scripts/view/war_words.gd")

const FROM := 0.42  ## How far across the screen the window's side of it begins.
const SHADE := 0.12
const WIDTH := 350.0
const PICTURE := Vector2(110, 132)
const FIRST_HEARD: Array[WarState.Notice] = [WarState.Notice.QUARREL, WarState.Notice.WARNING, WarState.Notice.TOWER]  ## Those that open a building.
const CHOICE := Vector2(210, 44)

var choices: Dictionary[int, Button] = {}  ## By Battle.Order, or by Patience.Answer for a demand.
var done: Button
var go: Button  ## To the Build window.
var _title: Label
var _words: Label
var _face: TextureRect
var _who: Label
var _facts: Label
var _list: GridContainer
var _build := ""
var building: Unlocked  ## What can be built now that couldn't be before.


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
	_face = TextureRect.new()
	var face := _face
	face.custom_minimum_size = PICTURE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	across.add_child(face)
	var beside := VBoxContainer.new()
	beside.add_theme_constant_override("separation", 8)
	across.add_child(beside)
	_words = Widgets.paragraph(WIDTH)
	beside.add_child(_words)
	_who = Widgets.label()
	Widgets.tint(_who, Widgets.INK_FADED)
	beside.add_child(_who)
	_facts = Widgets.paragraph(WIDTH + PICTURE.x + 16.0)
	column.add_child(_facts)
	building = Unlocked.new(WIDTH + PICTURE.x + 16.0)
	column.add_child(building)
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


## The men are before their town: a button for each thing that can be done, with what he thinks of it.
func open_alarm(sim: Colony) -> void:
	_title.text = WarWords.alarm_title(sim)
	_words.text = "“%s”" % WarWords.alarm(sim)
	_speaks(Portrait.of(Widgets.SOLDIER), Widgets.SOLDIER)
	_clear_choices()
	for order in Fighting.choices(sim):
		_add_choice(order, WarWords.choice(sim, order), WarWords.opinion(sim, order), Fighting.problem(sim, order) == "", func() -> void: ordered.emit(order))
	visible = true


## Those who were sent to ask for peace are in their town.
func open_talks(sim: Colony) -> void:
	_title.text = "In the town of the %s" % sim.neighbors.people()["name"]
	_words.text = "“%s”" % WarWords.talks(sim)
	_speaks(Trader.trader(), sim.neighbors.people()["leader"])
	_clear_choices()
	for terms: War.Terms in War.Terms.values():
		if terms != War.Terms.CORN or sim.war.taken > 0:
			_add_choice(terms, WarWords.terms(sim, terms), WarWords.terms_mean(sim, terms), War.peace_problem(sim, terms) == "", func() -> void: offered.emit(terms))
	_add_choice(-1, "Come home", "There would be no peace.", true, func() -> void: offered.emit(-1))
	visible = true


## The neighbors have come to ask for something: see patience.gd.
func open_demand(sim: Colony) -> void:
	_title.text = "The %s have come to talk" % sim.neighbors.people()["name"]
	_words.text = "“%s”" % WarWords.demand(sim)
	_speaks(Trader.trader(), sim.neighbors.people()["speaker"])
	_clear_choices()
	for answer: Patience.Answer in [Patience.Answer.AGREE, Patience.Answer.PAY, Patience.Answer.REFUSE]:
		_add_choice(answer, WarWords.answer(sim, answer), WarWords.answer_means(sim, answer), Patience.answer_problem(sim, answer) == "", func() -> void: answered.emit(answer))
	visible = true


func _speaks(face: Texture2D, named: String) -> void:
	_face.texture = face
	_who.text = "— %s" % named


func _clear_choices() -> void:
	_facts.hide()
	building.hide()
	_list.show()
	go.hide()
	done.hide()
	Widgets.clear(_list)
	choices.clear()


func _add_choice(which: int, text: String, meaning: String, is_open: bool, chosen: Callable) -> void:
	var button := Widgets.button(text)
	button.custom_minimum_size = CHOICE
	button.disabled = not is_open
	button.pressed.connect(chosen)
	_list.add_child(button)
	choices[which] = button
	var about := Widgets.paragraph(WIDTH + PICTURE.x - CHOICE.x)
	about.text = meaning
	about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Widgets.tint(about, Widgets.INK_FADED)
	_list.add_child(about)


## `given` is one of WarState.notices.
func open_notice(sim: Colony, given: Dictionary) -> void:
	var said := WarWords.notice(sim, given)
	_speaks(Portrait.of(Widgets.SOLDIER), Widgets.SOLDIER)
	_title.text = said["title"]
	_words.text = "“%s”" % said["say"]
	_facts.text = "\n".join(said["facts"])
	_facts.visible = _facts.text != ""
	_list.hide()
	_build = said["build"]
	building.show_building(sim, _build if int(given["kind"]) in FIRST_HEARD and not sim.picks_work else "")
	if int(given["kind"]) == WarState.Notice.TALKS:
		building.show_errand(Expedition.Goal.TOWN, "Ask for peace. %d people go to their town. Send them from %s." % [W.ENVOYS, "Neighbors" if sim.picks_work else "Explore"])
	go.visible = _build != ""
	if go.visible:
		go.text = "Build a %s" % String(Defs.DEFS[_build]["name"]).to_lower()
	done.show()
	visible = true
