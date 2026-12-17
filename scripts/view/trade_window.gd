extends Control
## Opens when the neighbors arrive to trade, and covers everything else until the
## player has struck a bargain or sent them home.

## `gift` is whether to give them some copper as well.
signal agreed(barrels: int, axes: int, gift: bool)
signal declined

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Portrait := preload("res://scripts/view/portrait.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const PORTRAIT_SIZE := Vector2(165, 198)
const WIDTH := 470.0
const COUNT_WIDTH := 28.0

var _sim: Colony
var _barrels := 0
var _axes := 0
var _gift := false

var _title: Label
var _mood: Label
var _offer: Label
var _copper_row: Dictionary
var _axe_row: Dictionary
var _gift_button: Button
var _gift_box: TextureRect
var _sum: Label
var _trade: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.04, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var panel := PanelContainer.new()
	middle.add_child(panel)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 18)
	panel.add_child(across)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Widgets.box(Widgets.INK_FADED, 2, 4))
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	across.add_child(frame)
	var portrait := TextureRect.new()
	portrait.texture = Portrait.trader()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(portrait)

	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 9)
	across.add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_mood = Widgets.label()
	Widgets.tint(_mood, Widgets.INK_FADED)
	column.add_child(_mood)
	_offer = Widgets.label()
	column.add_child(_offer)
	column.add_child(HSeparator.new())
	_copper_row = _add_row(column, "Corn for copper", func(by: int) -> void: _barrels += by)
	_axe_row = _add_row(column, "Corn for axes", func(by: int) -> void: _axes += by)
	_add_gift(column)
	column.add_child(HSeparator.new())
	_sum = Widgets.label()
	_sum.custom_minimum_size.y = 42.0  # Two lines, so the window keeps its size.
	column.add_child(_sum)

	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_trade = Widgets.button("Trade")
	_trade.custom_minimum_size.x = 150
	_trade.pressed.connect(func() -> void: agreed.emit(_barrels, _axes, _gift))
	buttons.add_child(_trade)
	var no := Widgets.button("Not this time")
	no.custom_minimum_size.x = 130
	no.pressed.connect(func() -> void: declined.emit())
	buttons.add_child(no)


func open(sim: Colony) -> void:
	_sim = sim
	_barrels = 0
	_axes = 0
	_gift = false
	visible = true
	_refresh()


## A heading, buttons for fewer and more, what that comes to, and what is left.
func _add_row(column: VBoxContainer, text: String, change: Callable) -> Dictionary:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	var heading := Widgets.label(text)
	heading.custom_minimum_size.x = 124
	line.add_child(heading)
	var fewer := Widgets.button("−")
	fewer.pressed.connect(func() -> void:
		change.call(-1)
		_refresh()
	)
	line.add_child(fewer)
	var count := Widgets.label()
	count.custom_minimum_size.x = COUNT_WIDTH
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(count)
	var more := Widgets.button("+")
	more.pressed.connect(func() -> void:
		change.call(1)
		_refresh()
	)
	line.add_child(more)
	var price := Widgets.label()
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(price)
	var have := Widgets.label()
	Widgets.tint(have, Widgets.INK_FADED)
	line.add_child(have)
	return {"fewer": fewer, "count": count, "more": more, "price": price, "have": have}


func _add_gift(column: VBoxContainer) -> void:
	_gift_button = Widgets.button("", true)
	_gift_button.theme_type_variation = "RowButton"
	_gift_button.custom_minimum_size.y = 30
	_gift_button.pressed.connect(func() -> void:
		_gift = not _gift
		_refresh()
	)
	column.add_child(_gift_button)
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift_button.add_child(line)
	_gift_box = Widgets.picture()
	_gift_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(_gift_box)
	line.add_child(Widgets.label("Give %d copper as a gift, to be better friends" % B.GIFT))


func _refresh() -> void:
	var near := _sim.neighbors
	var day := _sim.day()
	_title.text = "%s has come to trade" % near.trader
	_mood.text = "The neighbors are %s." % Widgets.feeling(near.regard)
	_offer.text = "They have brought %s of corn, and want %s most this time." % [
		Widgets.barrels(near.corn), "axes" if near.wants_axes else "copper"
	]
	var bargain := near.quote(day, _barrels, _axes)
	var next: int = near.quote(day, _barrels + 1, 0)["copper"] - bargain["copper"]
	var paid: int = bargain["copper"] + (B.GIFT if _gift else 0)
	_fill(_copper_row, _barrels, "%d copper for the next" % next, "%d copper left" % (_sim.copper - paid))
	_copper_row["more"].disabled = _sim.trade_problem(_barrels + 1, _axes, _gift) != ""
	var another: int = near.quote(day, _barrels, _axes + 1)["corn"] - bargain["corn"]
	var buys := "they have no more corn"
	if another > 0:
		buys = "%s for the next" % Widgets.barrels(another)
	_fill(_axe_row, _axes, buys, "%d axes free" % (_sim.axes_free() - _axes))
	_axe_row["more"].disabled = _sim.trade_problem(_barrels, _axes + 1, _gift) != ""
	_gift_box.texture = Widgets.icon("box_ticked" if _gift else "box")
	_gift_button.set_pressed_no_signal(_gift)
	_gift_button.disabled = not _gift and _sim.copper < paid + B.GIFT

	var corn: int = _barrels + bargain["corn"]
	var giving: Array[String] = []
	if paid > 0:
		giving.append("%d copper" % paid)
	if _axes > 0:
		giving.append("1 axe" if _axes == 1 else "%d axes" % _axes)
	_sum.text = "Choose what to trade."
	if not giving.is_empty():
		_sum.text = "You give %s.\nYou get %s." % [
			" and ".join(giving), "their thanks" if corn == 0 else "%s of corn" % Widgets.barrels(corn)
		]
	_trade.disabled = _sim.trade_problem(_barrels, _axes, _gift) != ""


func _fill(row: Dictionary, count: int, price: String, have: String) -> void:
	row["fewer"].disabled = count == 0
	row["count"].text = str(count)
	row["price"].text = price
	row["have"].text = have
