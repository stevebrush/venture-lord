extends "res://scripts/view/modal.gd"
## Stops the game for one of the advisers, when there is something new to build, somewhere new to go or something to
## decide: a likeness of them, what they say, and a picture of what is new.

signal read
## The player wants the Build window, at this kind of building.
signal build_wanted(kind: String)
## The player wants the Explore window.
signal explore_wanted
## The player has chosen what to do about it, as a command.
signal ordered(order: Dictionary)

const Advice := preload("res://scripts/view/advice.gd")
const Arrival := preload("res://scripts/sim/arrival.gd")
const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")

const WIDTH := 360.0
const PICTURE := Vector2(125, 150)
const SHADE := 0.35

var _title: Label
var _portrait: TextureRect
var _words: Label
var _who: Label
var go_button: Button  ## To the Build window, for what the engineer says.
var explore_button: Button  ## To the Explore window, if there is a new trip.
var forbid_button: Button  ## The three ways to take the sailors' trade. The last is to close the window.
var send_button: Button
var eat_button: Button
var answer_buttons: Array[Button] = []  ## For one with several answers, in the order of _answers().
var _choices: HBoxContainer
var _hogs := 0
var _done: Button
var building: Unlocked  ## What can be built now that couldn't be before,
var trip: Unlocked  ## and where a party can be sent.
var _kind := ""


func _init() -> void:
	super()
	shade.color.a = SHADE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 16)
	column.add_child(across)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = PICTURE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	across.add_child(_portrait)
	var beside := VBoxContainer.new()
	beside.add_theme_constant_override("separation", 8)
	across.add_child(beside)
	_words = Widgets.paragraph(WIDTH)
	beside.add_child(_words)
	_who = Widgets.paragraph(WIDTH)
	Widgets.tint(_who, Widgets.INK_FADED)
	beside.add_child(_who)
	building = Unlocked.new(WIDTH + PICTURE.x + 16.0)
	column.add_child(building)
	trip = Unlocked.new(WIDTH + PICTURE.x + 16.0)
	column.add_child(trip)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	go_button = Widgets.button("")
	go_button.custom_minimum_size.x = 130
	go_button.pressed.connect(func() -> void: build_wanted.emit(_kind))
	buttons.add_child(go_button)
	explore_button = Widgets.button("See the expeditions")
	explore_button.pressed.connect(func() -> void: explore_wanted.emit())
	buttons.add_child(explore_button)
	forbid_button = Widgets.button("Forbid it")
	forbid_button.pressed.connect(func() -> void: ordered.emit({"type": "forbid_sailors", "on": true}))
	buttons.add_child(forbid_button)
	send_button = Widgets.button("Send her home")
	send_button.tooltip_text = "London will think the less of you"
	send_button.pressed.connect(func() -> void: ordered.emit({"type": "send_ship_home"}))
	buttons.add_child(send_button)
	eat_button = Widgets.button("Eat them")
	eat_button.pressed.connect(func() -> void: ordered.emit({"type": "slaughter", "count": _hogs}))
	buttons.add_child(eat_button)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 10)
	buttons.add_child(_choices)
	_done = Widgets.button("")
	_done.custom_minimum_size.x = 130
	_done.pressed.connect(func() -> void: read.emit())
	buttons.add_child(_done)


## `given` is one of Colony.warnings.
func open(sim: Colony, given: Dictionary) -> void:
	var said := Advice.warning(sim, given)
	_title.text = said["title"]
	_words.text = "“%s”" % said["say"]
	_who.text = "— %s" % said["who"]
	_portrait.texture = Portrait.of(said["who"])
	_kind = given.get("building", "")
	var waits := Construction.waits_for(sim, _kind) if _kind != "" else Defs.Unlock.LATER
	go_button.visible = waits in [Defs.Unlock.NONE, Defs.Unlock.PLANS]
	var what: Warnings.Kind = given["kind"]
	go_button.text = "Set me to work" if what == Warnings.Kind.ENGINEER else "Build it" if waits == Defs.Unlock.NONE else "See the engineer"
	building.show_building(sim, _kind if what != Warnings.Kind.ENGINEER else "")
	var goal := int(given.get("goal", -1))
	trip.show_trip(sim, goal)
	explore_button.visible = goal >= 0
	var is_trade := what == Warnings.Kind.SAILORS
	forbid_button.visible = is_trade
	forbid_button.disabled = not Sailors.has_watch(sim)
	forbid_button.tooltip_text = "It takes a watch house, with people in it" if forbid_button.disabled else "Most of it will stop, and people will mind"
	send_button.visible = is_trade
	_hogs = sim.hogs
	eat_button.visible = what == Warnings.Kind.HOGS and _hogs > 0 and not sim.picks_work
	eat_button.tooltip_text = "%s of pork" % Widgets.barrels(_hogs * B.HOG_BARRELS)
	_offer(_answers(sim, what))
	_done.text = "None of them" if what == Warnings.Kind.REBUILD else "Let it be" if is_trade else ("Not now" if eat_button.visible else "Okay")
	_done.visible = what not in [Warnings.Kind.DEAD, Warnings.Kind.STORE]  # Those can't wait.
	visible = true


## The answers to one that asks for more than a yes or no: [what the button says, the command, more about it].
static func _answers(sim: Colony, what: Warnings.Kind) -> Array[Array]:
	var found: Array[Array] = []
	if what == Warnings.Kind.REBUILD:
		for kind in Arrival.helped(sim):
			found.append([Defs.DEFS[kind]["name"], {"type": "sailors_build", "kind": kind}, "%d lumber, and they do the building" % Defs.DEFS[kind]["timber"]])
	elif what == Warnings.Kind.STORE:
		found.append(["Share it out", {"type": "answer_store", "answer": PrivateStore.Answer.SHARE}, "%s, and better spirits for some weeks" % Widgets.barrels(B.STORE_BARRELS)])
		found.append(["Keep it for the sick", {"type": "answer_store", "answer": PrivateStore.Answer.KEEP}, "Fewer of them will die, and everyone will resent it"])
		found.append(["Let them look", {"type": "answer_store", "answer": PrivateStore.Answer.LOOK}, "The sick have it, and nobody resents it, but London will hear"])
	return found


func _offer(answers: Array[Array]) -> void:
	Widgets.clear(_choices)
	answer_buttons.clear()
	for each in answers:
		var button := Widgets.button(each[0])
		button.tooltip_text = each[2]
		button.pressed.connect(func() -> void: ordered.emit(each[1]))
		_choices.add_child(button)
		answer_buttons.append(button)
	_choices.visible = not answers.is_empty()
