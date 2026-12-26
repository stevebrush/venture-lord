extends "res://scripts/view/modal.gd"
## Saving, loading, starting again and leaving. Covers the game, which waits.

signal resumed
signal save_chosen
signal load_chosen(slot: String)
signal restart_chosen
signal quit_chosen
signal title_chosen

const Saves := preload("res://scripts/view/saves.gd")

const WIDTH := 330.0
const LOST := "Anything since you last saved will be lost."

var _list: VBoxContainer
var _save: Button
var _loads: Dictionary[String, Button] = {}
var _question: VBoxContainer
var _question_text: Label
var _yes: Button
var _action: Callable  ## What saying yes does.
var _is_saved := false  ## Nothing would be lost by leaving now.
var _overwrites := false  ## Saving would replace a different colony.


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(Widgets.title("Venture Lord"))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	column.add_child(_list)
	_add("Keep playing", func() -> void: resumed.emit())
	_save = _add("Save", func() -> void:
		if _overwrites:
			_ask("This replaces your saved game, which is of another colony.", "Save", save_chosen.emit)
		else:
			save_chosen.emit()
	)
	for slot: String in [Saves.SAVED, Saves.AUTO]:
		_loads[slot] = _add("", func() -> void: _ask_if_unsaved("Load it", load_chosen.emit.bind(slot)))
	_add("Start again", func() -> void: _ask_if_unsaved("Start again", restart_chosen.emit))
	_add("Main menu", func() -> void: _ask_if_unsaved("Leave it", title_chosen.emit))
	_add("Quit", func() -> void: _ask_if_unsaved("Quit", quit_chosen.emit))

	_question = VBoxContainer.new()
	_question.add_theme_constant_override("separation", 10)
	column.add_child(_question)
	_question_text = Widgets.paragraph(WIDTH)
	_question.add_child(_question_text)
	var line := HBoxContainer.new()
	_question.add_child(line)
	_yes = Widgets.button("")
	_yes.pressed.connect(func() -> void: _action.call())
	line.add_child(_yes)
	var no := Widgets.button("Back")
	no.pressed.connect(go_back)
	line.add_child(no)


## `colony` says which one is being played. `is_saved` is whether nothing has
## happened since it was saved. `can_save` is false once everyone has died.
func open(colony: String, is_saved: bool, can_save: bool) -> void:
	_is_saved = is_saved
	var kept := Saves.describe(Saves.SAVED)
	_overwrites = not kept.is_empty() and kept["colony"] != colony
	_save.disabled = not can_save
	for slot in _loads:
		var about := Saves.describe(slot)
		var button := _loads[slot]
		var what := "Load saved game" if slot == Saves.SAVED else "Load autosave"
		button.disabled = about.is_empty() or not about["fits"]
		if about.is_empty():
			button.text = "%s: none yet" % what
		else:
			button.text = "%s: %s" % [what, about["text"] if about["fits"] else "from another version"]
	_list.visible = true
	_question.visible = false
	visible = true


## Leaves a question unanswered. Returns false if there wasn't one.
func go_back() -> bool:
	var was_asking := _question.visible
	_list.visible = true
	_question.visible = false
	return was_asking


func _ask_if_unsaved(yes: String, action: Callable) -> void:
	if _is_saved:
		action.call()
	else:
		_ask(LOST, yes, action)


func _ask(text: String, yes: String, action: Callable) -> void:
	_question_text.text = text
	_yes.text = yes
	_action = action
	_list.visible = false
	_question.visible = true


func _add(text: String, action: Callable) -> Button:
	var button := Widgets.button(text)
	button.pressed.connect(action)
	_list.add_child(button)
	return button
