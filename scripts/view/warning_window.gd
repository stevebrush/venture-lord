extends "res://scripts/view/modal.gd"
## Stops the game for one of the advisers, when something will end badly if nothing is done
## about it: a likeness of them, and what they say. It is kept on the desk's Advice page.

signal read

const Advice := preload("res://scripts/view/advice.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")

const WIDTH := 360.0
const PICTURE := Vector2(125, 150)
const SHADE := 0.35

var _title: Label
var _portrait: TextureRect
var _words: Label
var _who: Label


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
	var done := Widgets.button("Okay")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_END
	done.pressed.connect(func() -> void: read.emit())
	column.add_child(done)


## `given` is one of Colony.warnings.
func open(sim: Colony, given: Dictionary) -> void:
	var said := Advice.warning(sim, given)
	_title.text = said["title"]
	_words.text = "“%s”" % said["say"]
	_who.text = "— %s" % said["who"]
	_portrait.texture = Portrait.sailor() if said["who"] == Widgets.SAILOR else Portrait.soldier()
	visible = true
