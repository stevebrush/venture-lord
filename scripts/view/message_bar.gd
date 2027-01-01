extends Control
## The news, over the bar at the foot of the screen: one thing at a time, in the order that it happened. Each slides up, stays
## until it can have been read, and slides away, and then the next one comes. What is too long slides along, as in the bar.
## Whatever was missed is on the desk.

signal followed(entry: Dictionary)  ## The player wants to see what it is about.

const Ticker := preload("res://scripts/view/ticker.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const WIDEST := 530.0  ## Of the words, before they have to slide. More would run under the small map.
const STAYS := 6.0  ## Real seconds, however fast the game goes,
const HURRIES := 3.0  ## and while others wait.
const MOVES := 0.25  ## Seconds to come or go.
const MOST := 8  ## That wait. More than that only go to the desk, and good news sooner than bad.

enum Phase { NONE, COMING, STAYING, GOING }

var is_held := false  ## While a window covers the game, nothing comes or goes.
var is_hidden := false  ## While something is shown that nothing may draw the eye from.
var can_show := func(_entry: Dictionary) -> bool: return false  ## Whether there is still something to see.
var now: Dictionary = {}  ## What it says, as news_words.gd gives it.
var waiting: Array[Dictionary] = []
var button := Widgets.button("Show me")

var _panel := PanelContainer.new()
var _line := Ticker.new()
var _phase := Phase.NONE
var _since := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_panel.add_child(row)
	_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_line)
	button.pressed.connect(func() -> void:
		var entry := now
		_turn_to(Phase.GOING)
		followed.emit(entry)
	)
	row.add_child(button)


func push(entry: Dictionary) -> void:
	waiting.append(entry)
	if waiting.size() > MOST:
		var good := waiting.find_custom(func(each: Dictionary) -> bool: return not each["bad"])
		waiting.remove_at(maxi(good, 0))
	if _phase == Phase.NONE:
		_next()


func clear() -> void:
	waiting.clear()
	_next()


## All that it says, or is about to.
func text() -> String:
	var said: Array[String] = []
	for entry in ([now] if not now.is_empty() else []) + waiting:
		said.append(entry["text"])
	return "\n".join(said)


func _process(delta: float) -> void:
	visible = _phase != Phase.NONE and not is_hidden
	if _phase == Phase.NONE or is_held or is_hidden:
		return
	_since += delta
	match _phase:
		Phase.COMING:
			if _since >= MOVES:
				_turn_to(Phase.STAYING)
		Phase.STAYING:
			if _since >= (STAYS if waiting.is_empty() else HURRIES) and _line.is_read():
				_turn_to(Phase.GOING)
		Phase.GOING:
			if _since >= MOVES:
				_next()
	_lay_out()


func _turn_to(phase: Phase) -> void:
	_phase = phase
	_since = 0.0


func _next() -> void:
	now = {} if waiting.is_empty() else waiting.pop_front()
	visible = not now.is_empty()
	_turn_to(Phase.COMING if visible else Phase.NONE)
	if not visible:
		return
	button.visible = can_show.call(now)
	_line.begin(now["text"])
	_line.tint(Widgets.WAX if now["bad"] else Widgets.INK)
	_line.custom_minimum_size.x = minf(_line.wide(), WIDEST)
	_panel.reset_size()
	custom_minimum_size = _panel.get_combined_minimum_size()
	_lay_out()


## It rises from the bar as it comes, and sinks back as it goes.
func _lay_out() -> void:
	var there := 1.0
	if _phase == Phase.COMING:
		there = ease(clampf(_since / MOVES, 0.0, 1.0), 0.4)
	elif _phase == Phase.GOING:
		there = 1.0 - ease(clampf(_since / MOVES, 0.0, 1.0), 2.5)
	_panel.size = custom_minimum_size
	_panel.position = Vector2(0.0, (1.0 - there) * custom_minimum_size.y)
	modulate.a = there
