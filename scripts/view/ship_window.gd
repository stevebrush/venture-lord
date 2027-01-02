extends "res://scripts/view/modal.gd"
## A ship from England is in: how the orders stood, what it has brought, and what
## London wants next. Covers everything else until the player has read it.

signal read
## The player has chosen who is to stay, by their place in Colony.hand.
signal chosen(place: int)
## And what she is to pay for a cargo of tar or tobacco, as an Exports.Pay.
signal paid(pay: int)

const CardRow := preload("res://scripts/view/card_row.gd")
const Judgment := preload("res://scripts/view/judgment.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")

const WIDTH := 640.0
const WIDE := 780.0  ## With people to choose from.
const EACH := 195.0  ## For each of them, if there are many.
const HEIGHT := 610.0  ## The most of it that shows at once. The rest scrolls.
## What comes with an order, so that it can be carried out, and what that is for.
const BROUGHT := {
	Defs.COOPERAGE: ["a cooper with his tools", "a cooperage"],
	Defs.WATCH_HOUSE: ["irons and a great lantern", "a watch house"],
	Defs.CHAPEL: ["a bell", "a chapel"],
	Defs.WELL: ["men who can sink a shaft", "a well"],
}

## The real ships, in the order they came. See Voyages.
const REAL := [
	["The first supply", "Captain Newport is back, with the first supply. A second ship, the Phoenix, was driven off by a storm within sight of the coast, and is given up for lost."],
	["The Phoenix", "Everyone had given up the Phoenix for lost. Captain Nelson wintered her in the West Indies, and has brought all his people safe. He left England beside Newport, so he has no new orders for you."],
	["The second supply", "Captain Newport has come a third time. He brings many people, and little for them to eat. Among them are the first two women."],
	["The third supply", "Nine ships sailed together, and a hurricane scattered them. The one with the new governor aboard, and much of the food, has not been seen since."],
	["Ships from Bermuda", "Sir Thomas Gates was not drowned. Wrecked on Bermuda, his people built two ships out of the one, and have come at last."],
]

var _column: VBoxContainer
var _scroll: ScrollContainer
var _width := WIDTH
var _done: Button
const PAY := {
	Exports.Pay.PEOPLE: "%d settlers", Exports.Pay.FOOD: "%d barrels of food", Exports.Pay.COPPER: "%d copper", Exports.Pay.CHOICE: "Two may stay",
}

var pay: HBoxContainer  ## What she could pay with, before who is to stay.
var cards: CardRow  ## Those who offer to stay, where people choose their own work.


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
	pay = HBoxContainer.new()
	pay.add_theme_constant_override("separation", 10)
	all.add_child(pay)
	cards = CardRow.new()
	cards.chosen.connect(func(place: int) -> void: chosen.emit(place))
	all.add_child(cards)
	var done := Widgets.button("Very good")
	done.custom_minimum_size.x = 130
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(func() -> void: read.emit())
	all.add_child(done)
	_done = done


## `landing` is one of Ship.landings.
func open(sim: Colony, landing: Dictionary) -> void:
	Widgets.clear(_column)
	_width = WIDTH if sim.hand.is_empty() or not sim.ship.is_often else WIDE
	_show_hand(sim)
	if sim.ship.is_often:
		_open_small(sim, landing)
		return
	cards.hide()  # There is too much to tell already. They have a window of their own, after this one.
	pay.hide()
	_done.show()
	var number := sim.ship.landings.find(landing)
	var is_real := sim.ship.is_real and number < REAL.size()
	_column.add_child(Widgets.title(REAL[number][0] if is_real else "A ship from England"))
	if is_real:
		_say(REAL[number][1])
	var is_silent := sim.ship.is_silent(number)
	if not is_silent:
		_column.add_child(Widgets.section("Your orders" if Standing.is_judged(sim) else "What you had done"))
	for order: int in landing["met"] + landing["missed"]:
		_column.add_child(Widgets.order_row(sim, order, landing["met"].has(order), "", WIDTH))
	if int(landing.get("bonus", 0)) > 0:
		_column.add_child(Widgets.ticked_row(Widgets.BONUS, true, "", WIDTH))
	_column.add_child(Widgets.section("What it has brought"))
	var tools := "" if sim.picks_work else "%d axes, %d sets of fish hooks, %d fowling pieces, " % [landing["axes"], landing["hooks"], landing.get("muskets", 0)]
	_say("%s of provisions, %s%d pieces of copper and %d new settlers, who have nowhere to live yet. It is all at the landing place, and won't keep there." % [
		Widgets.barrels(landing["food"]), tools, landing["copper"], landing["people"]
	])
	if sim.picks_work:
		_say("There is seed too, for 32 squares each of peas and wheat%s." % (", and %s of ale" % Widgets.casks(PublicHouse.CASKS_BY_SHIP) if PublicHouse.are_there(sim) else ""))
	var wives: int = landing["wives"]
	if wives > 0 and not (is_real and number == 2):
		_say("Among them are %s." % ("a woman and her husband" if wives == 1 else "%d women and their husbands" % wives))
	if int(landing["women"]) > 0 and number != 2:
		_say("%d single women have come too." % landing["women"])
	if Lading.is_loading(sim) and not Lading.wants_gold(sim):
		_column.add_child(Widgets.section("She would take cedar home"))
		_say("Captain Nelson lies here until %s, and his men eat what he brought for them. If you can spare %d loads of lumber, he will sell it for the Company. Load it from your desk." % [Calendar.text(sim.ship.sails_by), sim.ship.hold])
	elif Lading.is_loading(sim) and sim.picks_work:
		_column.add_child(Widgets.section("He stays until spring"))
		_say("Newport sails on %s. Until you have loaded %d lumber for him, from your desk, his sailors eat %s of your food every day." % [
			Calendar.text(sim.ship.sails_by), sim.ship.hold, Widgets.barrels(B.SAILORS_EAT)
		])
	elif Lading.is_loading(sim):
		_column.add_child(Widgets.section("She won't sail empty"))
		_say("Newport waits until she has %d loads of %s aboard, or until %s. Till then his sailors eat %s of your food every day. %sHis refiners will be some weeks looking for gold, and will tell you where to dig if they find it. You can load wood now, from your desk, and see him gone the sooner." % [
			sim.ship.hold, "gold ore, lumber or clapboard", Calendar.text(sim.ship.sails_by), Widgets.barrels(B.SAILORS_EAT),
			"Your clapboard makes %d of them already. " % sim.ship.boards if sim.ship.boards > 0 else ""
		])
	var things: Array[String] = []
	var kinds: Array[String] = []
	var opened := Voyages.OPENS.keys().filter(func(kind: String) -> bool: return is_real and Voyages.OPENS[kind] == number + 1)
	for kind: String in BROUGHT:
		if is_silent or not (opened.has(kind) or Orders.newly_asked(sim).has(kind)):
			continue
		if Construction.waits_for(sim, kind) == Defs.Unlock.PLANS:
			things.append(BROUGHT[kind][0])
			kinds.append(BROUGHT[kind][1])
	if not things.is_empty():
		_say("It also brought %s. You can now ask the engineer to work out %s." % [Widgets.listed(things), Widgets.listed(kinds)])
	if opened.has(Defs.OUTPOST) and not sim.picks_work:
		_say("You can build outposts now too, to live on what there is farther out.")
	_column.add_child(Widgets.section("What to do now" if not Standing.is_judged(sim) else "Orders that still stand" if is_silent else "New orders from the Council"))
	for order in Orders.current(sim):
		_column.add_child(Widgets.order_row(sim, order, Orders.is_met(sim, order) and not Orders.waits_for_ship(order), "", WIDTH))
	_scroll.scroll_vertical = 0
	visible = true


## The ship that brought everyone is about to sail, and some of those aboard would sooner stay.
func open_farewell(sim: Colony) -> void:
	Widgets.clear(_column)
	_width = maxf(WIDE, sim.hand.size() * EACH)
	_show_hand(sim)
	_column.add_child(Widgets.title("The ship sails for England" if sim.ship.landings.is_empty() else "Off the ship"))
	if not sim.ship.landings.is_empty():
		_show_choice(sim, sim.ship.landings.back())
		_scroll.scroll_vertical = 0
		visible = true
		return
	_say("%s of those aboard would sooner stay here. There is room for one, and more will come with the next ships." % ["Nobody", "One", "Two", "Three", "Four"][mini(4, sim.hand.size())])
	_scroll.scroll_vertical = 0
	visible = true


func _show_hand(sim: Colony) -> void:
	cards.show_hand(sim, _width)
	cards.visible = not sim.hand.is_empty() and sim.owed == 0
	_done.visible = sim.hand.is_empty() and sim.owed == 0  # It takes one of them to go on.
	pay.visible = sim.owed > 0
	Widgets.clear(pay)
	for what: Exports.Pay in PAY:
		if Exports.can_pay(sim, what):
			var button := Widgets.button(PAY[what] % Exports.PAYS[what] if Exports.PAYS.has(what) else PAY[what] if sim.choices == 0 else "One more may stay")
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(func() -> void: paid.emit(what))
			pay.add_child(button)


## One of the small ships that come often, with London's letter in the same window, so that the game only stops once.
func _open_small(sim: Colony, landing: Dictionary) -> void:
	_column.add_child(Widgets.title("A ship from England"))
	if not sim.evaluations.is_empty():
		var after: int = sim.evaluations.back()["after"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.tooltip_text = "The desk says what they weighed, under Standing"
		row.add_child(Widgets.label("London thinks of you:  %s" % Judgment.word_for(after)))
		var bar := Widgets.bar()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Widgets.fill_bar(bar, after / 100.0, Judgment.state_of(after))
		row.add_child(bar)
		_column.add_child(row)
	var things: Array[String] = ["%s of provisions" % Widgets.barrels(landing["food"]), Widgets.people(landing["people"]), "%d copper" % landing["copper"]]
	if int(landing.get("women", 0)) > 0:
		things.insert(2, "%d single women" % landing["women"])
	things.append("%s of ale" % Widgets.casks(PublicHouse.CASKS_BY_SHIP))
	things.append("seed for 32 squares each of peas and wheat" if not Cards.has(sim, Cards.Card.GROWER) else "seed for 32 squares each of peas, wheat and tobacco")
	_say("It has brought %s." % Widgets.listed(things))
	if not Ranks.goals(sim).is_empty():
		_column.add_child(Widgets.section(Widgets.next_rank(sim)))
		var goals := VBoxContainer.new()
		goals.add_theme_constant_override("separation", 7)
		_column.add_child(goals)
		Widgets.fill_goals(goals, sim, _width)
	_show_choice(sim, landing)
	_scroll.scroll_vertical = 0
	visible = true


## What she pays for what she takes home, and then who is to stay.
func _show_choice(sim: Colony, landing: Dictionary) -> void:
	if sim.owed > 0:
		var aboard: Array[String] = []
		for what: Array in [["tar", "tar"], ["leaf", "tobacco"]]:
			if int(landing.get(what[0], 0)) > 0:
				aboard.append("%d barrels of %s" % [int(landing[what[0]]) * Exports.CARGO, what[1]])
		_column.add_child(Widgets.section("Your goods go to London"))
		_say("%s are going aboard. What should the Company send you?%s" % [Widgets.sentence(Widgets.listed(aboard)), "" if sim.owed == 1 else " There are %s to be paid for." % Widgets.cargoes(sim.owed)])
	elif int(landing.get("tar", 0)) + int(landing.get("leaf", 0)) == 0 and sim.tar + sim.leaf > 0:
		_say("She only takes full cargoes of %d barrels, so your goods wait for the next ship." % Exports.CARGO)
	if not sim.hand.is_empty() and sim.owed == 0:
		_column.add_child(Widgets.section("Who is to stay?" if sim.choices == 0 else "Which %s are to stay?" % ["two", "three", "four", "five"][mini(3, sim.choices - 1)]))
		if landing["progress"] > 0 and sim.ship.is_often:
			_say("The colony has got further since the last ship, so there is one more to choose from.")


## As tall as what is in it, as far as there is room. The scroll bar has its own place.
func _fit() -> void:
	var tall := _column.get_combined_minimum_size().y
	_scroll.custom_minimum_size = Vector2(_width + (14.0 if tall > HEIGHT else 0.0), minf(tall, HEIGHT))


func _say(text: String) -> void:
	var line := Widgets.paragraph(_width)
	line.text = text
	_column.add_child(line)
