extends HFlowContainer
## How often carpenters look a building over: a button for each choice, with the one that is kept pressed in.

signal chosen(days: int)

const Repairs := preload("res://scripts/sim/repairs.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

var choices: Dictionary[int, Button] = {}  ## By days.


func _init() -> void:
	add_theme_constant_override("h_separation", 6)
	var said := Widgets.label("Inspect every")
	Widgets.tint(said, Widgets.INK_FADED)
	add_child(said)
	for days in Repairs.OFTEN:
		choices[days] = Widgets.button("Never" if days == Repairs.NEVER else Widgets.days(days), true)
		choices[days].pressed.connect(func() -> void: chosen.emit(days))
		add_child(choices[days])


func show_choice(kept: int) -> void:
	for days in choices:
		choices[days].set_pressed_no_signal(days == kept)
