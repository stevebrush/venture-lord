extends Control
## Round the small map, where people choose their own work: a picture for each of the four things that make a good place to work, which
## shows where it reaches, and one for all of them together. On each is how many places have none, and clicking that number goes to the
## next of them. main.gd decides what the map shows.

signal chosen(view: int)
signal gap_wanted(view: int)

const JobRating := preload("res://scripts/sim/job_rating.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const NONE := -1
const ALL := 4  ## After the parts.
const SICK := 5  ## Where people fall sick. Its number is how many are.
const NAMES := {ALL: "All", JobRating.Part.FOOD: "Food", JobRating.Part.BED: "Housing", JobRating.Part.FAITH: "Faith", JobRating.Part.COMPANY: "Company", SICK: "Sickness"}
const ICON := 26.0
const NEXT := 41.0  ## From one to the one beside it, with room for its number.
const GAP := Vector2(19, 15)
const GAP_AT := Vector2(17, -5)  ## From the corner of its picture.
## The corner of the map that each is in, and how many pictures along it is.
const PLACES := {
	ALL: [Vector2(0, 0), 0], JobRating.Part.FOOD: [Vector2(0, 0), 1], SICK: [Vector2(0, 0), 2],
	JobRating.Part.BED: [Vector2(0, 1), 0], JobRating.Part.FAITH: [Vector2(0, 1), 1], JobRating.Part.COMPANY: [Vector2(0, 1), 2],
}

var buttons: Dictionary[int, Button] = {}
var gaps: Dictionary[int, Button] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for view: int in NAMES:
		var button := Widgets.round_button("", ICON)
		button.toggle_mode = true
		button.icon = RatingLook.all_icon() if view == ALL else RatingLook.sick_icon() if view == SICK else RatingLook.button_icon(view)
		button.expand_icon = true
		button.tooltip_text = "%s\n%s" % [NAMES[view], "How good each place is to work at" if view == ALL else "Where people fall sick, and what from" if view == SICK else "Where there is %s nearby" % RatingLook.NAMES.get(view, "")]
		button.pressed.connect(func() -> void: chosen.emit(view if button.button_pressed else NONE))
		add_child(button)
		var at := Vector2(PLACES[view][1] * NEXT, -PLACES[view][0].y * ICON)
		Widgets.pin(button, PLACES[view][0], at, Vector2.ONE * ICON)
		buttons[view] = button
		if view == ALL:
			continue
		var gap := Widgets.badge()
		gap.tooltip_text = "How many are sick. Click to go to the next place that made them so" if view == SICK else "Places of work with no %s nearby. Click to go to the next" % RatingLook.NAMES[view]
		gap.pressed.connect(func() -> void: gap_wanted.emit(view))
		add_child(gap)
		Widgets.pin(gap, PLACES[view][0], at + GAP_AT, GAP)
		gaps[view] = gap


## `lacking` is how many places have none of each, and how many are sick.
func show_state(view: int, lacking: Dictionary[int, int]) -> void:
	for each in buttons:
		buttons[each].set_pressed_no_signal(each == view)
	for part in gaps:
		var count: int = lacking.get(part, 0)
		gaps[part].visible = count > 0
		if gaps[part].text != str(count):
			gaps[part].text = str(count)
