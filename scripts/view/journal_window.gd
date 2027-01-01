extends "res://scripts/view/modal.gd"
## Stops the game for a page of the journal, at Jamestown. See journal_words.gd.

signal read

const Colony := preload("res://scripts/sim/colony.gd")
const JournalWords := preload("res://scripts/view/journal_words.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")

const WIDTH := 500.0
const PICTURE := Vector2(75, 90)
const SHADE := 0.2
const FROM := 0.45  ## How much of the screen is left clear for what it tells of.

var go_button: Button
var _title: Label
var _date: Label
var _says: Label
var _speakers: VBoxContainer
var _after: Label


func _init() -> void:
	super()
	shade.color.a = SHADE
	middle.anchor_left = FROM
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	_title = Widgets.title()
	top.add_child(_title)
	top.add_child(Widgets.gap())
	_date = Widgets.label("")
	Widgets.tint(_date, Widgets.INK_FADED)
	top.add_child(_date)
	_says = Widgets.paragraph(WIDTH)
	column.add_child(_says)
	_speakers = VBoxContainer.new()
	_speakers.add_theme_constant_override("separation", 12)
	column.add_child(_speakers)
	_after = Widgets.paragraph(WIDTH)
	column.add_child(_after)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	go_button = Widgets.button("")
	go_button.custom_minimum_size.x = 130
	go_button.pressed.connect(func() -> void: read.emit())
	buttons.add_child(go_button)


## `entry` is one of Colony.journal. In the middle of the screen if there is nothing to see beside it.
func open(sim: Colony, entry: Dictionary, is_alone := false) -> void:
	middle.anchor_left = 0.0 if is_alone else FROM
	var page := JournalWords.page(sim, entry)
	_title.text = page["title"]
	_date.text = page["date"]
	_says.text = page["say"]
	_says.visible = _says.text != ""
	_after.text = page["after"]
	_after.visible = _after.text != ""
	go_button.text = page["button"]
	Widgets.clear(_speakers)
	_speakers.visible = not page["speaks"].is_empty()
	for each: Array in page["speaks"]:
		_speakers.add_child(_speaker(each[0], each[1]))
	visible = true


func _speaker(who: String, words: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var face := TextureRect.new()
	face.custom_minimum_size = PICTURE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	face.texture = Portrait.of(who)
	row.add_child(face)
	var beside := VBoxContainer.new()
	row.add_child(beside)
	var said := Widgets.paragraph(WIDTH - PICTURE.x - 14.0)
	said.text = "“%s”" % words
	beside.add_child(said)
	var name := Widgets.label(who)
	Widgets.tint(name, Widgets.INK_FADED)
	beside.add_child(name)
	return row
