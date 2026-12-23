extends "res://scripts/view/modal.gd"
## A ship from England is in: how the orders stood, what it has brought, and what
## London wants next. Covers everything else until the player has read it.

signal read

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Orders := preload("res://scripts/sim/orders.gd")

const WIDTH := 640.0
const HEIGHT := 610.0  ## The most of it that shows at once. The rest scrolls.
## What comes with an order, so that it can be carried out, and what that is for.
const BROUGHT := {
	Defs.COOPERAGE: ["a cooper with his tools", "a cooperage"],
	Defs.WATCH_HOUSE: ["irons and a great lantern", "a watch house"],
	Defs.CHAPEL: ["a bell", "a chapel"],
}

var _column: VBoxContainer
var _scroll: ScrollContainer


func _init() -> void:
	super()
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 7)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	panel.add_child(all)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_column)
	all.add_child(_scroll)
	_column.minimum_size_changed.connect(_fit)
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	all.add_child(done)


## `landing` is one of Ship.landings.
func open(sim: Colony, landing: Dictionary) -> void:
	Widgets.clear(_column)
	_column.add_child(Widgets.title("A ship from England"))
	_column.add_child(Widgets.section("Your orders"))
	for order: int in landing["met"] + landing["missed"]:
		_column.add_child(Widgets.order_row(order, landing["met"].has(order), "", WIDTH))
	_column.add_child(Widgets.section("What it has brought"))
	_say("%s of food, %d axes, %d sets of fish hooks, %d muskets, %d pieces of copper and %d new settlers." % [
		Widgets.barrels(landing["food"]), landing["axes"], landing["hooks"], landing.get("muskets", 0), landing["copper"], landing["people"]
	])
	var wives: int = landing["wives"]
	if wives > 0:
		_say("Among them are %s." % ("a woman and her husband" if wives == 1 else "%d women and their husbands" % wives))
	_say("It is all at the landing place, and won't keep there. The settlers have nowhere to live yet.")
	var things: Array[String] = []
	var kinds: Array[String] = []
	for kind in Orders.newly_asked(sim):
		if Construction.waits_for(sim, kind) == Defs.Unlock.PLANS:
			things.append(BROUGHT[kind][0])
			kinds.append(BROUGHT[kind][1])
	if not things.is_empty():
		_say("It also brought %s. You can now ask the engineer to work out %s." % [Widgets.listed(things), Widgets.listed(kinds)])
	_column.add_child(Widgets.section("New orders from the Council"))
	for order in Orders.current(sim):
		_column.add_child(Widgets.order_row(order, Orders.is_met(sim, order), "", WIDTH))
	_scroll.scroll_vertical = 0
	visible = true


## As tall as what is in it, as far as there is room. The scroll bar has its own place.
func _fit() -> void:
	var tall := _column.get_combined_minimum_size().y
	_scroll.custom_minimum_size = Vector2(WIDTH + (14.0 if tall > HEIGHT else 0.0), minf(tall, HEIGHT))


func _say(text: String) -> void:
	var line := Widgets.paragraph(WIDTH)
	line.text = text
	_column.add_child(line)
