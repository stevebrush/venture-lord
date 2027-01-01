extends "res://scripts/view/modal.gd"
## Asks whether a building is really to be taken down, and says what becomes of it. The clock waits.

signal answered(id: int, yes: bool)

const WIDTH := 420.0

var _id := 0
var _title := Widgets.title()
var _words := Widgets.paragraph(WIDTH)


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(_title)
	column.add_child(_words)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	for each: Array in [["Keep it", false], ["Take it down", true]]:
		var button := Widgets.button(each[0])
		button.custom_minimum_size.x = 130
		button.pressed.connect(func() -> void: answer(each[1]))
		buttons.add_child(button)


func open(id: int, title: String, words: String) -> void:
	_id = id
	_title.text = "Dismantle the %s?" % title.to_lower()
	_words.text = words
	visible = true


func answer(yes: bool) -> void:
	hide()
	answered.emit(_id, yes)


func text() -> String:
	return _words.text
