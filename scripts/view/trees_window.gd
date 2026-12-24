extends "res://scripts/view/float_window.gd"
## Up while the player chooses which trees a lumber camp is to fell, in place of the camp's
## own window: how many are chosen, a way to start again, and to finish.

signal trees_reset
signal finished

const Colony := preload("res://scripts/sim/colony.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")

const WIDTH := 260.0

var _count: Label
var _reset: Button


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_title.text = "Choose trees"
	body.custom_minimum_size.x = WIDTH
	_count = Widgets.label()
	_count.add_theme_font_size_override("font_size", 19)
	body.add_child(_count)
	var hint := Widgets.label("Drag across trees on the map.")
	Widgets.tint(hint, Widgets.INK_FADED)
	body.add_child(hint)
	var buttons := HBoxContainer.new()
	body.add_child(buttons)
	_reset = Widgets.button("Reset")
	_reset.pressed.connect(func() -> void: trees_reset.emit())
	buttons.add_child(_reset)
	buttons.add_child(Widgets.gap())
	var done := Widgets.button("Done")
	done.theme_type_variation = "GoButton"
	done.pressed.connect(func() -> void: finished.emit())
	buttons.add_child(done)
	closed.connect(func() -> void: finished.emit())


## `camp` is the id of the one they are for.
func refresh(sim: Colony, camp: int) -> void:
	if not visible:
		return
	var count := Woodcutting.marked_count(sim, camp)
	_count.text = "1 tree chosen" if count == 1 else "%d trees chosen" % count
	_reset.disabled = count == 0
	stay_on_screen()
