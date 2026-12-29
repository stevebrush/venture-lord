extends PanelContainer
## While the player looks for a place for a building, where people choose their own work: how good the one under the mouse is. It has
## the button for where people walk.

signal walking_shown(on: bool)

const JobRating := preload("res://scripts/sim/job_rating.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const WIDE := 300.0
const AT := Vector2(-12, 62)  ## From the top right corner of the screen.

var walking: CheckButton

var _title: Label
var _icons: TextureRect
var _worth: Label
var _serves: Label
var _says: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_left = AT.x
	offset_right = AT.x
	offset_top = AT.y
	hide()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	_title = Widgets.title()
	body.add_child(_title)
	_icons = TextureRect.new()
	_icons.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icons.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_icons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(_icons)
	_worth = Widgets.paragraph(WIDE)
	body.add_child(_worth)
	_serves = Widgets.paragraph(WIDE)
	body.add_child(_serves)
	_says = Widgets.paragraph(WIDE)
	body.add_child(_says)
	walking = Widgets.switch("Show where people walk", "Cells that people cross often. Red if the building would be in their way")
	walking.toggled.connect(func(on: bool) -> void: walking_shown.emit(on))
	body.add_child(walking)


## `of` is which of the four matter to it, and `has` those that it would have near. The band on the map to each that is `too_far` has snapped. `is_bad` is whether what it `says` is a warning.
func show_place(title: String, has: Array[JobRating.Part], of: Array[JobRating.Part], too_far: Array[JobRating.Part], serves: String, says: String, is_bad: bool) -> void:
	show()
	_title.text = title
	_icons.visible = not of.is_empty()
	_worth.visible = of.size() == JobRating.Part.size()
	if _icons.visible:
		_icons.texture = RatingLook.icons(has, of, RatingLook.IN_WINDOW, too_far)
		_icons.custom_minimum_size = _icons.texture.get_size() / 2.0  # Drawn larger, for sharp screens.
	if _worth.visible:
		_worth.text = RatingLook.words(has)
	_serves.visible = serves != ""
	_serves.text = serves
	_says.visible = says != ""
	_says.text = says
	Widgets.tint(_says, Widgets.WAX if is_bad else Widgets.INK)
	reset_size()
