extends "res://scripts/view/modal.gd"
## Opens when the neighbors come to the colony, or when a party has reached their town to
## trade, and covers everything else until the player has struck a bargain or ended it. If
## the visitors have brought gifts, in return for one, the player chooses one first.

## `gift` is whether to give them some copper as well.
signal agreed(seeds: int, barrels: int, axes: int, gift: bool)
signal declined
signal gift_chosen(gift: int)

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Portrait := preload("res://scripts/view/portrait.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Story := preload("res://scripts/sim/story.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Trading := preload("res://scripts/sim/trading.gd")

const PORTRAIT_SIZE := Vector2(165, 198)
const WIDTH := 470.0
const COUNT_WIDTH := 28.0
const ICON := 28.0
const OUT_OF_REACH := Color(1, 1, 1, 0.45)  ## For a gift there isn't enough for.
const LOOKS := {
	Gifts.Gift.DEER: ["A deer", "Killed this morning. %d barrels of meat."],
	Gifts.Gift.CORN: ["Corn from their stores", "%d barrels, ready to cook."],
	Gifts.Gift.SEED: ["Seed corn", "Enough to plant 64 squares."],
	Gifts.Gift.GIRDLING: ["How to kill a tree", "Cut a ring round the bark and plant beneath it when it dies. You can dig fields among trees, and still fell them later."],
	Gifts.Gift.WEIRS: ["How to build a weir", "A fence of reeds that fish swim into and can't leave. Add one to any seine landing from its window. Two people then catch what six did."],
	Gifts.Gift.BEANS: ["Beans among the corn", "Planted together in small hills, with squash between. Add them to any field from its window. Corn then gives a fifth more there, for less hoeing."],
	Gifts.Gift.PLACES: ["Where the good land is", "They draw it for you in the dirt: black earth for corn, and hollows where a well is always sweet. The closest that you haven't seen are marked on your map."],
	Gifts.Gift.SMOKING: ["How to smoke fish", "Split, and laid on racks of sticks over a low fire. A smokehouse gets through twice as much, on the same wood."],
	Gifts.Gift.ROOT: ["A root for the sick", "Wisacan, as they call it. They show you how to pound it. It is said to have saved many. There is enough for 40 days."],
	Gifts.Gift.FEAST: ["A feast together", "They come with drums and food, and dance. It lifts everyone's spirits for a week."],
	Gifts.Gift.GUIDE: ["Someone to guide you", "A guide who knows the paths and where the deer feed. Hunters bring in half as much again."],
}

var _sim: Colony
var _party: Expedition  ## The one that has gone to them, or null for when they have come here.
var _seeds := 0
var _barrels := 0
var _axes := 0
var _gift := false

var _portrait: PanelContainer  ## Of the Paspahegh's speaker, and nobody else.
var _title: Label
var _mood: Label
var _offer: Label
var _gifts: VBoxContainer  ## In place of the bargain, until one has been chosen.
var _bargain: VBoxContainer
var _seed_row: Dictionary
var _copper_row: Dictionary
var _axe_row: Dictionary
var _gift_button: Button
var _gift_line: HBoxContainer  ## What is on it.
var _gift_box: TextureRect
var _gift_text: Label
var _warning: Label  ## That an axe would come out of someone's hands.
var _totals: Dictionary[String, Label] = {}  ## What each side has left.
var _their_seed: Control
var _your_axes: Control  ## Nobody trades in them where people need no tools.
var _your_food: Control  ## For gifts of it.
var _gift_note: Label
var _trade: Button


func _init() -> void:
	super()
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 18)
	panel.add_child(across)

	_portrait = PanelContainer.new()
	var frame := _portrait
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
	_seed_row = _add_row(column, "Seed corn for copper", func(by: int) -> void: _seeds += by)
	_copper_row = _add_row(column, "Corn for copper", func(by: int) -> void: _barrels += by)
	_axe_row = _add_row(column, "Corn for axes", func(by: int) -> void: _axes += by)
	_warning = Widgets.paragraph(WIDTH)
	Widgets.tint(_warning, Widgets.AMBER)
	column.add_child(_warning)
	_add_gift(column)
	_gift_note = Widgets.paragraph(WIDTH)
	Widgets.tint(_gift_note, Widgets.INK_FADED)
	column.add_child(_gift_note)
	column.add_child(HSeparator.new())
	var sums := HBoxContainer.new()
	sums.add_theme_constant_override("separation", 18)
	column.add_child(sums)
	_add_total(sums, "copper", Widgets.icon("copper"), "Your copper")
	_your_axes = _add_total(sums, "axes", InventoryView.picture(B.Good.AXE), "Your axes")
	_your_food = _add_total(sums, "stored", InventoryView.picture(B.Good.FOOD), "Your food in store, in barrels")
	sums.add_child(Widgets.gap())
	var theirs := Widgets.label("They have")
	Widgets.tint(theirs, Widgets.INK_FADED)
	sums.add_child(theirs)
	_their_seed = _add_total(sums, "seed", InventoryView.picture(B.Good.SEED), "Their seed corn, in barrels")
	_add_total(sums, "food", InventoryView.picture(B.Good.CORN), "Their corn, in barrels")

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
		heading.add_theme_font_size_override("font_size", 14)
		words.add_child(heading)
		var about := Widgets.paragraph(WIDTH - 100.0)
		about.text = LOOKS[gift][1] % Gifts.barrels(_sim, gift, Gifts.GOODS[gift].keys()[0]) if gift in [Gifts.Gift.DEER, Gifts.Gift.CORN] else LOOKS[gift][1]
		Widgets.tint(about, Widgets.INK_FADED)
		words.add_child(about)


## A picture, and how many there are left. Goes down as the player asks for more.
func _add_total(line: HBoxContainer, what: String, image: Texture2D, meaning: String) -> Control:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 6)
	pair.tooltip_text = meaning
	line.add_child(pair)
	var picture := Widgets.picture()
	picture.texture = image
	picture.custom_minimum_size = Vector2.ONE * ICON
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_child(picture)
	_totals[what] = Widgets.label()
	_totals[what].add_theme_font_size_override("font_size", 15)
	pair.add_child(_totals[what])
	return pair


## A heading, and buttons for fewer and more on the right.
func _add_row(column: VBoxContainer, text: String, change: Callable) -> Dictionary:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	var heading := Widgets.label(text)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	return {"line": line, "fewer": fewer, "count": count, "more": more}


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
	_gift_line = line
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
	var near := Trading.whose_town(_sim, _party)
	var people := near.people()
	var there := Trading.on_offer(_sim, _party)
	var is_choosing := _party == null and not near.gifts.is_empty()
	_gifts.visible = is_choosing
	_bargain.visible = not is_choosing
	_mood.text = "The %s are %s." % [people["name"], Widgets.feeling(near.regard)]
	_portrait.visible = people.has("speaker")
	_title.text = "%s has come to trade" % people.get("speaker", "")
	_offer.text = ""
	if is_choosing:
		_title.text = "%s has brought you a gift" % people["speaker"]
		_offer.text = "Choose one."
	elif near.regard < B.REGARD_REFUSES:
		_offer.text = "They won't trade with you."
	elif _party != null:
		_title.text = "Your party is with the %s" % people["name"]
		if _party.given > 0:
			_offer.text = "%s has heard how it goes with you. He gives them %s of corn, and asks for nothing." % [people["leader"], Widgets.barrels(_party.given)]
	elif near.given > 0:
		_title.text = "%s has brought you corn" % people["speaker"]
		var why := "Their harvest is in. They can see how thin your men are" if _sim.day() < B.HELP_FROM else "They have heard that you are starving"
		_offer.text = "%s, and bring %s of corn and bread. They ask for nothing." % [why, Widgets.barrels(near.given)]
	if _party == null and near.given == 0 and Story.is_first_visit(_sim):
		_title.text = "%s has come in peace" % people["speaker"]
		_offer.text = "“We shot at your men, and your great guns killed ours. That is over. Powhatan has said so, and I say it too. Let us trade.”"
	if _offer.text == "" and _party == null and Patience.is_uneasy(_sim):
		_offer.text = "“%s”" % WarWords.COMPLAINTS[Patience.worst(_sim)]
	if _offer.text == "" and _party == null and Gifts.is_tired_of_copper(_sim):
		_offer.text = "“Our women have copper enough. If you want to please us, bring food with it.”"
	_offer.visible = _offer.text != ""
	if is_choosing:
		return
	_seed_row["line"].visible = Trading.sells_seed(_sim)
	if _sim.picks_work:
		_seed_row["line"].get_child(0).text = "Seed for 32 squares each of corn and beans, for copper"
	_their_seed.visible = Trading.sells_seed(_sim)
	_gift_button.visible = _party == null
	_axe_row["line"].visible = not _sim.picks_work
	_your_axes.visible = not _sim.picks_work
	_your_food.visible = _party == null and Gifts.food_price(_sim) > 0
	_totals["stored"].text = str(Outposts.food_in_store(_sim) - (Gifts.food_price(_sim) if _gift else 0))
	var bargain := Trading.quote(_sim, _party, _seeds, _barrels, _axes)
	var paid: int = bargain["copper"] + (Gifts.price(_sim) if _gift else 0)
	_fill(_seed_row, _seeds, _problem(_seeds + 1, _barrels, _axes))
	_fill(_copper_row, _barrels, _problem(_seeds, _barrels + 1, _axes))
	_fill(_axe_row, _axes, _problem(_seeds, _barrels, _axes + 1))
	_totals["copper"].text = str(_sim.copper - paid)
	_totals["axes"].text = str(Tools.total(_sim, B.Good.AXE) - _axes)
	_totals["seed"].text = str(there.x - _seeds)
	_totals["food"].text = str(there.y - _barrels - bargain["food"])
	var in_use := _axes - Tools.can_spare(_sim, B.Good.AXE)
	_warning.visible = in_use > 0
	_warning.text = "Every axe left is in use. %s will have to stop felling trees." % Widgets.sentence(Widgets.people(in_use)).trim_suffix(".")
	_gift_text.text = "Give %s as a gift" % _gift_price()
	var lately := Gifts.lately(_sim)
	_gift_note.visible = _party == null and _sim.picks_work and lately > 0
	_gift_note.text = "They have had %s this year, so another will please them less." % ("a gift" if lately == 1 else "%d gifts" % lately)
	_gift_box.texture = Widgets.icon("box_ticked" if _gift else "box")
	_gift_button.set_pressed_no_signal(_gift)
	var lacks_copper := _sim.copper < paid + Gifts.price(_sim)
	_gift_button.disabled = not _gift and (lacks_copper or Outposts.food_in_store(_sim) < Gifts.food_price(_sim))
	_gift_line.modulate = OUT_OF_REACH if _gift_button.disabled else Color.WHITE
	_gift_button.tooltip_text = "" if not _gift_button.disabled else "You don't have enough copper." if lacks_copper else "You don't have enough food in store."
	_trade.disabled = _problem(_seeds, _barrels, _axes) != ""


## Such as "8 copper", "14 barrels of food" or both.
func _gift_price() -> String:
	var parts: Array[String] = []
	if Gifts.price(_sim) > 0:
		parts.append("%d copper" % Gifts.price(_sim))
	if Gifts.food_price(_sim) > 0:
		parts.append("%s of food" % Widgets.barrels(Gifts.food_price(_sim)))
	return " and ".join(parts)


func _problem(seeds: int, barrels: int, axes: int) -> String:
	return Trading.trade_problem(_sim, _party, seeds, barrels, axes, _gift)


func _fill(row: Dictionary, count: int, problem: String) -> void:
	row["fewer"].disabled = count == 0
	row["count"].text = str(count)
	row["more"].disabled = problem != ""
	row["more"].tooltip_text = problem
