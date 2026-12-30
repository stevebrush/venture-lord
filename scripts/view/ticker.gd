extends Control
## One line of text. If it is longer than there is room for, it starts at the left and slides along until its end
## shows, waits there a moment, and begins again.

const Widgets := preload("res://scripts/view/widgets.gd")

const WAITS := 1.5  ## Seconds, at each end.
const SPEED := 45.0  ## Pixels a second.

var text := "":
	set(value):
		if value != text:
			text = value
			_label.text = value
			_since = 0.0
			_has_ended = false
			_lay_out()

var _label := Widgets.label()
var _since := 0.0  ## Seconds since it began at the left.
var _has_ended := false  ## It has slid to its end and waited there, at least once.


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	resized.connect(_lay_out)
	_label.minimum_size_changed.connect(update_minimum_size)


func _get_minimum_size() -> Vector2:
	return Vector2(0, _label.get_combined_minimum_size().y)


## Says something from the start, even if it is what it says already.
func begin(what: String) -> void:
	text = what
	_since = 0.0
	_has_ended = false
	_lay_out()


## How much room all of it takes.
func wide() -> float:
	return ceilf(_label.get_combined_minimum_size().x)


func tint(color: Color) -> void:
	Widgets.tint(_label, color)


## How many pixels of it there is no room for.
func overrun() -> float:
	return maxf(0.0, _label.get_combined_minimum_size().x - size.x)


## Whether there has been time to read all of it.
func is_read() -> bool:
	return _has_ended or overrun() == 0.0


func _process(delta: float) -> void:
	_since += delta
	if _since > WAITS * 2.0 + overrun() / SPEED:
		_since = 0.0
		_has_ended = true
	_lay_out()


## In the middle if there is room for all of it.
func _lay_out() -> void:
	var wide := _label.get_combined_minimum_size()
	_label.size = wide
	var from := (size.x - wide.x) / 2.0 if overrun() == 0.0 else -clampf((_since - WAITS) * SPEED, 0.0, overrun())
	_label.position = Vector2(from, (size.y - wide.y) / 2.0).round()
