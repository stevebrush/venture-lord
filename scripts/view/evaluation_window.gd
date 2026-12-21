extends "res://scripts/view/modal.gd"
## The Council's judgment of the governor, which comes with each ship and at the end of the
## three years.

signal read

const Calendar := preload("res://scripts/sim/calendar.gd")
const Judgment := preload("res://scripts/view/judgment.gd")
const Standing := preload("res://scripts/sim/standing.gd")

const WIDTH := 480.0
const OPENINGS := {
	Standing.Standing.FAVORED: "We read of your colony with the greatest satisfaction, and so does His Majesty.",
	Standing.Standing.TRUSTED: "We are well content with how you have governed.",
	Standing.Standing.DOUBTED: "We have had better hopes of you, and worse fears. We wait to see which was right.",
	Standing.Standing.WARNED: "We are ill content. There are those here who would send another in your place, and we will not hold them off for long.",
	Standing.Standing.RECALLED: "We have lost all confidence in you. You are to come home by this ship, and another will govern in your place.",
}
const CLOSINGS := {
	Standing.Standing.FAVORED: "Our next ship will be better laden than our orders alone would earn you.",
	Standing.Standing.TRUSTED: "Our next ship will be laden according to how our orders are carried out.",
	Standing.Standing.DOUBTED: "Our next ship will be laden according to how our orders are carried out.",
	Standing.Standing.WARNED: "Our next ship will bring less than it might have. If we are no better pleased when it comes, you will be sent for.",
	Standing.Standing.RECALLED: "",
}

var _date: Label
var _opening: Label
var _matters: Judgment
var _word: Label
var _bar: ProgressBar
var _closing: Label


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(Widgets.title("The Governor's Evaluation"))
	_date = Widgets.label()
	Widgets.tint(_date, Widgets.INK_FADED)
	column.add_child(_date)
	_opening = Widgets.paragraph(WIDTH)
	column.add_child(_opening)
	column.add_child(Widgets.section("What we have weighed"))
	_matters = Judgment.new(WIDTH, true)
	column.add_child(_matters)
	column.add_child(Widgets.section("What we think of you"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	_word = Widgets.label()
	_word.custom_minimum_size.x = 170
	row.add_child(_word)
	_bar = Widgets.bar()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_bar)
	_closing = Widgets.paragraph(WIDTH)
	column.add_child(_closing)
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	column.add_child(done)


## `evaluation` is one of Colony.evaluations.
func open(evaluation: Dictionary) -> void:
	var after: int = evaluation["after"]
	var standing := Standing.standing_at(after)
	_date.text = "To the governor, from the Council in London  ·  %s" % Calendar.text(evaluation["day"])
	_opening.text = OPENINGS[standing]
	if evaluation["last"]:
		_opening.text = "Your three years are done, and we have weighed them. " + OPENINGS[standing]
	_matters.show_matters(evaluation["matters"])
	var before := Judgment.word_for(evaluation["before"])
	_word.text = Judgment.word_for(after)
	if before != _word.text:
		_word.text = "%s, from %s" % [_word.text, before.to_lower()]
	Widgets.fill_bar(_bar, after / 100.0, Judgment.state_of(after))
	_closing.text = "" if evaluation["last"] else CLOSINGS[standing]
	_closing.visible = _closing.text != ""
	visible = true
