extends VBoxContainer
## In the corner of the map, where people choose their own work: a button for each of the four things that make a good place to work,
## which shows where it reaches, and one for all of them together. Beside each is how many places have none, and clicking that goes to
## the next of them. main.gd decides what the map shows.

signal chosen(view: int)
signal gap_wanted(part: JobRating.Part)

const JobRating := preload("res://scripts/sim/job_rating.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const NONE := -1
const ALL := 4  ## After the parts.
const NAMES := {ALL: "All", JobRating.Part.FOOD: "Food", JobRating.Part.BED: "Housing", JobRating.Part.FAITH: "Faith", JobRating.Part.COMPANY: "Company"}
const WIDE := 112.0
const ICON := 18  ## Points across.

var buttons: Dictionary[int, Button] = {}
var gaps: Dictionary[int, Button] = {}


func _init() -> void:
	add_theme_constant_override("separation", 4)
	for view: int in NAMES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		add_child(row)
		var button := Widgets.button(NAMES[view], true)
		button.custom_minimum_size.x = WIDE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = "How good each place is to work at" if view == ALL else "Where there is %s nearby" % RatingLook.NAMES[view]
		if view != ALL:
			button.icon = RatingLook.icons([view], [view], RatingLook.SMALL)
			button.add_theme_constant_override("icon_max_width", ICON)
		button.pressed.connect(func() -> void: chosen.emit(view if button.button_pressed else NONE))
		row.add_child(button)
		buttons[view] = button
		if view == ALL:
			continue
		var gap := Widgets.button("")
		gap.tooltip_text = "Places of work with no %s nearby. Click to go to the next" % RatingLook.NAMES[view]
		gap.pressed.connect(func() -> void: gap_wanted.emit(view))
		row.add_child(gap)
		gaps[view] = gap


## `lacking` is how many places have none of each.
func show_state(view: int, lacking: Dictionary[int, int]) -> void:
	for each in buttons:
		buttons[each].set_pressed_no_signal(each == view)
	for part in gaps:
		var count: int = lacking.get(part, 0)
		gaps[part].visible = count > 0
		if gaps[part].text != str(count):
			gaps[part].text = str(count)
