extends "res://scripts/view/modal.gd"
## Opens when the neighbors come to the colony, or when a party has reached their town to
## trade, and covers everything else until the player has struck a bargain or ended it. If
## the visitors have brought gifts, in return for one, the player chooses one first.

## `gift` is whether to give them some copper as well.
signal agreed(seeds: int, barrels: int, axes: int, gift: bool)
signal declined
signal gift_chosen(gift: int)

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Portrait := preload("res://scripts/view/portrait.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Trading := preload("res://scripts/sim/trading.gd")

const PORTRAIT_SIZE := Vector2(165, 198)
const WIDTH := 470.0
const COUNT_WIDTH := 28.0
const MANY_DEAD := 10
const LOOKS := {
	Gifts.Gift.DEER: ["A deer", "Killed this morning. 6 barrels of meat."],
	Gifts.Gift.CORN: ["Corn from their stores", "8 barrels, ready to cook."],
	Gifts.Gift.SEED: ["Seed corn", "2 barrels, enough to plant 2 fields."],
	Gifts.Gift.GIRDLING: ["How to kill a tree", "Cut a ring round the bark and plant beneath it when it dies. You can dig fields among trees, and still fell them later."],
	Gifts.Gift.WEIRS: ["How to build a weir", "A fence of reeds that fish swim into and can't leave. Fishing stages catch half as much again, and small fish slip through to breed."],
	Gifts.Gift.BEANS: ["Beans among the corn", "They climb the stalks and shade out the weeds. Fields sown from now on give a fifth more, and need less hoeing."],
	Gifts.Gift.PLACES: ["Where the good land is", "They draw it for you in the dirt: black earth for corn, and hollows where a well is always sweet. The closest that you haven't seen are marked on your map."],
	Gifts.Gift.SMOKING: ["How to smoke fish", "Split, and laid on racks of sticks over a low fire. A smokehouse gets through twice as much, on the same wood."],
	Gifts.Gift.GUIDE: ["Someone to guide you", "A guide who knows the paths and where the deer feed. Hunters bring in half as much again."],
}

var _sim: Colony
var _party: Expedition  ## The one that has gone to them, or null for when they have come here.
var _seeds := 0
var _barrels := 0
var _axes := 0
var _gift := false

var _title: Label
var _mood: Label
var _offer: Label
var _gifts: VBoxContainer  ## In place of the bargain, until one has been chosen.
var _bargain: VBoxContainer
var _seed_row: Dictionary
var _seed_rules: Label
var _copper_row: Dictionary
var _axe_row: Dictionary
var _gift_button: Button
var _gift_box: TextureRect
var _gift_text: Label
var _sum: Label
var _trade: Button


func _init() -> void:
	super()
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
	_offer = Widgets.paragraph(WIDTH)
	column.add_child(_offer)
	column.add_child(HSeparator.new())
	_gifts = VBoxContainer.new()
	_gifts.add_theme_constant_override("separation", 12)
	column.add_child(_gifts)
	_bargain = VBoxContainer.new()
	_bargain.add_theme_constant_override("separation", 9)
	column.add_child(_bargain)
	column = _bargain
	_seed_row = _add_row(column, "Seed corn", func(by: int) -> void: _seeds += by)
	# What it says on the sack.
	_seed_rules = Widgets.small("Plant from %s to %s. Ripe in %d days. Not for eating." % [
		Calendar.day_text(B.PLANT_FROM), Calendar.day_text(B.PLANT_BY), B.GROW_DAYS
	])
	column.add_child(_seed_rules)
	_copper_row = _add_row(column, "Food for copper", func(by: int) -> void: _barrels += by)
	_axe_row = _add_row(column, "Food for axes", func(by: int) -> void: _axes += by)
	_add_gift(column)
	column.add_child(HSeparator.new())
	_sum = Widgets.label()
	_sum.custom_minimum_size.y = 42.0  # Two lines, so the window keeps its size.
	column.add_child(_sum)

	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_trade = Widgets.button("Trade")
	_trade.custom_minimum_size.x = 150
	_trade.pressed.connect(func() -> void: agreed.emit(_seeds, _barrels, _axes, _gift))
	buttons.add_child(_trade)
	var no := Widgets.button("Not this time")
	no.custom_minimum_size.x = 130
	no.pressed.connect(func() -> void: declined.emit())
	buttons.add_child(no)


func open(sim: Colony) -> void:
	_sim = sim
	_party = Trading.party_in_town(sim)
	_seeds = 0
	_barrels = 0
	_axes = 0
	_gift = false
	visible = true
	_show_gifts()
	_refresh()


func _show_gifts() -> void:
	Widgets.clear(_gifts)
	if _party != null:
		return
	for gift in _sim.neighbors.gifts:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_gifts.add_child(row)
		var take := Widgets.button("Accept")
		take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		take.pressed.connect(func() -> void:
			gift_chosen.emit(gift)
			_gifts.hide()
			_refresh()
		)
		row.add_child(take)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 1)
		row.add_child(words)
		var heading := Widgets.label(LOOKS[gift][0])
		heading.add_theme_font_size_override("font_size", 17)
		words.add_child(heading)
		var about := Widgets.paragraph(WIDTH - 100.0)
		about.text = LOOKS[gift][1]
		Widgets.tint(about, Widgets.INK_FADED)
		words.add_child(about)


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
	return {"line": line, "fewer": fewer, "count": count, "more": more, "price": price, "have": have}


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
	_gift_text = Widgets.label()
	line.add_child(_gift_text)


func _refresh() -> void:
	var near := _sim.neighbors
	var people := near.people()
	var there := Trading.on_offer(_sim, _party)
	var is_choosing := _party == null and not near.gifts.is_empty()
	_gifts.visible = is_choosing
	_bargain.visible = not is_choosing
	_mood.text = "The %s are %s." % [people["name"], Widgets.feeling(near.regard)]
	if is_choosing:
		_title.text = "%s has brought a gift in return" % people["speaker"]
		_offer.text = "You sit, share a pipe and eat before anyone speaks. Then %s offers you a choice of %s things, in the name of %s, the weroance of the %s." % [
			people["speaker"], "three" if near.gifts.size() > 2 else "two", people["leader"], people["name"]
		]
		return
	var goods := "%s of food" % Widgets.barrels(there.y)
	if Trading.sells_seed(_sim):
		goods = "%s of seed corn and %s" % [Widgets.barrels(there.x), goods]
	for part: CanvasItem in [_seed_row["line"], _seed_rules]:
		part.visible = Trading.sells_seed(_sim)
	if _party == null:
		_title.text = "%s has come to trade" % people["speaker"]
		_offer.text = "They have brought %s, and want %s most this time." % [goods, "axes" if near.wants_axes else "copper"]
		if near.relief > 0:
			_title.text = "The %s have brought you food" % people["name"]
			_offer.text = "%s says that %s, their weroance, has heard that you %s. %s of corn and bread are yours, and they ask for nothing. They have %s more to trade." % [
				people["speaker"], people["leader"], "bury your people every day" if _sim.dead.size() >= MANY_DEAD else "have no corn of your own", Widgets.sentence(Widgets.barrels(near.relief)), goods
			]
	else:
		_title.text = "Your party is in the town"
		_offer.text = "%s receives them. The town can spare %s." % [people["leader"], goods]
		if _party.by_boat:
			_offer.text += " It costs less here, where nobody has to carry it to you."
	if near.is_lean(_sim.day()):
		_offer.text += " They can spare little until their harvest in September."
	if near.presses > 100:
		_offer.text += " They can see that you %s, and ask %s." % ["are starving" if near.presses >= B.PRESSES_OUT else "are short of food", "twice the price" if near.presses >= B.PRESSES_OUT else "more for it"]
	if near.copper_worth < 100:
		_offer.text += " Copper buys %s, since the sailors gave so much away." % ("half what it did" if near.copper_worth <= B.COPPER_LEFT else "less every day")
	if near.regard < B.REGARD_REFUSES:
		_offer.text = "They won't trade with you. They might take a gift."
	var bargain := Trading.quote(_sim, _party, _seeds, _barrels, _axes)
	var paid: int = bargain["copper"] + (Gifts.price(_sim) if _gift else 0)
	var left := "%d copper left" % (_sim.copper - paid)
	var next_seed: int = Trading.quote(_sim, _party, _seeds + 1, _barrels, 0)["copper"] - bargain["copper"]
	_fill(_seed_row, _seeds, (
		"%d copper for the next" % next_seed if _seeds < there.x else "they have no more"
	), left)
	_seed_row["more"].disabled = _problem(_seeds + 1, _barrels, _axes) != ""
	var next: int = Trading.quote(_sim, _party, _seeds, _barrels + 1, 0)["copper"] - bargain["copper"]
	_fill(_copper_row, _barrels, (
		"%d copper for the next" % next if _barrels + bargain["food"] < there.y else "they have no more"
	), left)
	_copper_row["more"].disabled = _problem(_seeds, _barrels + 1, _axes) != ""
	var another: int = Trading.quote(_sim, _party, _seeds, _barrels, _axes + 1)["food"] - bargain["food"]
	var buys := "they have no more"
	if another > 0:
		buys = "%s for the next" % Widgets.barrels(another)
	_fill(_axe_row, _axes, buys, "%d axes to spare" % (Tools.to_give(_sim, B.Good.AXE) - _axes))
	_axe_row["more"].disabled = _problem(_seeds, _barrels, _axes + 1) != ""
	_gift_text.text = "Give %d copper as a gift. They will bring you one next time" % Gifts.price(_sim)
	_gift_box.texture = Widgets.icon("box_ticked" if _gift else "box")
	_gift_button.set_pressed_no_signal(_gift)
	_gift_button.disabled = not _gift and _sim.copper < paid + Gifts.price(_sim)

	var getting: Array[String] = []
	if _seeds > 0:
		getting.append("%s of seed corn" % Widgets.barrels(_seeds))
	if _barrels + bargain["food"] > 0:
		getting.append("%s of food" % Widgets.barrels(_barrels + bargain["food"]))
	if _gift:
		getting.append("a gift when they next come")
	var giving: Array[String] = []
	if paid > 0:
		giving.append("%d copper" % paid)
	if _axes > 0:
		giving.append("1 axe" if _axes == 1 else "%d axes" % _axes)
	_sum.text = "Choose what to trade."
	if not giving.is_empty():
		_sum.text = "You give %s.\nYou get %s." % [
			" and ".join(giving), " and ".join(getting)
		]
	_trade.disabled = _problem(_seeds, _barrels, _axes) != ""


func _problem(seeds: int, barrels: int, axes: int) -> String:
	return Trading.trade_problem(_sim, _party, seeds, barrels, axes, _gift)


func _fill(row: Dictionary, count: int, price: String, have: String) -> void:
	row["fewer"].disabled = count == 0
	row["count"].text = str(count)
	row["price"].text = price
	row["have"].text = have
