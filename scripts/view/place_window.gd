extends PanelContainer
## While the player looks for a place for a building, where people choose their own work: how good the one under the mouse is. It has
## the button for where people walk.

signal walking_shown(on: bool)

const JobRating := preload("res://scripts/sim/job_rating.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const WIDE := 300.0
const TWO_LINES := 38.0
const AT := Vector2(-12, 62)  ## From the top right corner of the screen.

var walking: CheckButton

var _title: Label
var _icons: TextureRect
var _worth: Label
var _serves: Label
var _says: Label
var _nearby: Label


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
	_says.custom_minimum_size.y = TWO_LINES  # Both are always there, so that the window keeps its height as the mouse moves.
	_nearby = Widgets.paragraph(WIDE)
	Widgets.tint(_nearby, Widgets.WAX)
	body.add_child(_nearby)
	_nearby.custom_minimum_size.y = TWO_LINES
	walking = Widgets.switch("Show where people walk", "Cells that people cross often. Red if the building would be in their way")
	walking.toggled.connect(func(on: bool) -> void: walking_shown.emit(on))
	body.add_child(walking)


## `of` is which of the three matter to it, and `has` those that it would have near. What it `says` is of the place itself, in
## the color of the outline on the map, and `nearby` what it would do to others.
func show_place(title: String, has: Array[JobRating.Part], of: Array[JobRating.Part], serves: String, says: String, look: Color, nearby: String) -> void:
	show()
	_title.text = title
	_icons.visible = not of.is_empty()
	_worth.visible = of.size() == JobRating.Part.size()
	if _icons.visible:
		_icons.texture = RatingLook.icons(has, of, RatingLook.IN_WINDOW)
		_icons.custom_minimum_size = _icons.texture.get_size() / 2.0  # Drawn larger, for sharp screens.
	if _worth.visible:
		_worth.text = RatingLook.words(has)
	_serves.visible = serves != ""
	_serves.text = serves
	_says.text = says if says != "" else "Nothing wrong with the place"
	Widgets.tint(_says, look)
	_nearby.text = "Nearby: " + (nearby if nearby != "" else "nothing that it would harm")
	Widgets.tint(_nearby, Widgets.WAX if nearby != "" else Widgets.INK_FADED)
	reset_size()
