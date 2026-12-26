extends "res://scripts/view/modal.gd"
## Stops the game for one of the advisers, when something will end badly if nothing is done
## about it: a likeness of them, and what they say. It is kept on the desk's Advice page.

signal read
## The player wants the Build window, at this kind of building.
signal build_wanted(kind: String)
## The player has chosen what to do about it, as a command.
signal ordered(order: Dictionary)

const Advice := preload("res://scripts/view/advice.gd")
const Arrival := preload("res://scripts/sim/arrival.gd")
const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")

## Those whose building needs nothing worked out first.
const BUILT_AT_ONCE: Array[Warnings.Kind] = [Warnings.Kind.PLANS, Warnings.Kind.DEAD, Warnings.Kind.FISH_LEAVE, Warnings.Kind.FAREWELL, Warnings.Kind.HOGS, Warnings.Kind.GOLD]
## Those that open a building to be built.
const UNLOCKS: Array[Warnings.Kind] = [Warnings.Kind.DEAD, Warnings.Kind.FAREWELL, Warnings.Kind.HOGS, Warnings.Kind.GOLD]
const WIDTH := 360.0
const PICTURE := Vector2(125, 150)
const SHADE := 0.35
const BUILDING_PICTURE := Vector2(125, 90)

var _title: Label
var _portrait: TextureRect
var _words: Label
var _who: Label
var go_button: Button  ## To the Build window, for what the engineer says.
var picture_of: Callable  ## Takes a kind of building, and gives its picture.
var forbid_button: Button  ## The three ways to take the sailors' trade. The last is to close the window.
var send_button: Button
var eat_button: Button
var help_buttons: Array[Button] = []  ## What Newport's sailors could build, in the order of Arrival.HELPED.
var _hogs := 0
var _done: Button
var _unlocked: VBoxContainer  ## For a building that has just become one that can be built.
var _building_picture: TextureRect
var _purpose: Label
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
	_unlocked = VBoxContainer.new()
	_unlocked.add_theme_constant_override("separation", 8)
	column.add_child(_unlocked)
	_unlocked.add_child(HSeparator.new())
	_unlocked.add_child(Widgets.label("New building unlocked"))
	var shown := HBoxContainer.new()
	shown.add_theme_constant_override("separation", 16)
	_unlocked.add_child(shown)
	_building_picture = TextureRect.new()
	_building_picture.custom_minimum_size = BUILDING_PICTURE
	_building_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_building_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shown.add_child(_building_picture)
	_purpose = Widgets.paragraph(WIDTH)
	_purpose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shown.add_child(_purpose)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	go_button = Widgets.button("")
	go_button.custom_minimum_size.x = 130
	go_button.pressed.connect(func() -> void: build_wanted.emit(_kind))
	buttons.add_child(go_button)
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
	for kind in Arrival.HELPED:
		var help := Widgets.button(Defs.DEFS[kind]["name"])
		help.pressed.connect(func() -> void:
			ordered.emit({"type": "sailors_build", "kind": kind})
		)
		buttons.add_child(help)
		help_buttons.append(help)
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
	go_button.visible = _kind != "" and not sim.ship.keeps_waiting(_kind)
	var what: Warnings.Kind = given["kind"]
	go_button.text = "Set me to work" if what == Warnings.Kind.ENGINEER else ("Build it" if what in BUILT_AT_ONCE else "See the engineer")
	_unlocked.visible = what in UNLOCKS
	var is_trade := what == Warnings.Kind.SAILORS
	forbid_button.visible = is_trade
	forbid_button.disabled = not Sailors.has_watch(sim)
	forbid_button.tooltip_text = "It takes a watch house, with people in it" if forbid_button.disabled else "Most of it will stop, and people will mind"
	send_button.visible = is_trade
	_hogs = sim.hogs
	eat_button.visible = what == Warnings.Kind.HOGS and _hogs > 0
	eat_button.tooltip_text = "%s of pork" % Widgets.barrels(_hogs * B.HOG_BARRELS)
	for help in help_buttons:
		help.visible = what == Warnings.Kind.REBUILD
	_done.text = "None of them" if what == Warnings.Kind.REBUILD else "Let it be" if is_trade else ("Not now" if eat_button.visible else "Okay")
	_done.visible = what != Warnings.Kind.DEAD  # That one can't wait.
	if _unlocked.visible:
		_building_picture.texture = picture_of.call(_kind) if picture_of.is_valid() else null
		_purpose.text = "%s. %s" % [Defs.DEFS[_kind]["name"], Widgets.PURPOSES[_kind]]
	visible = true
