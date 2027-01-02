extends HBoxContainer
## Those who offer to stay off a ship, side by side, each with a likeness, what they bring and a button to choose them.
## When there are goods on offer instead, there is only a picture of them.

signal chosen(place: int)  ## In Colony.hand.

const Crops := preload("res://scripts/sim/crops.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Faces := preload("res://scripts/view/card_faces.gd")
const Portrait := preload("res://scripts/view/portrait.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Unlocked := preload("res://scripts/view/unlocked.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const GAP := 10
const FACE := Vector2(70, 84)
const LINES := 5  ## Of what each says, so that the buttons are in line.
const LINE_HEIGHT := 25.0
const PADDING := 12.0

const SHOP := " They take a workshop."  ## What a wheelwright or a joiner brings, where there are workshops.

## What each is called, if it isn't somebody, what they bring, and the building to show.
const SAYS := {
	Cards.Card.SMOKER: ["", "Your smokehouses do twice as much, for the same wood.", Defs.SMOKEHOUSE],
	Cards.Card.STOREKEEPER: ["", "Tight casks and cats for your storehouses. Half as much spoils, and rats get half as much.", Defs.STOREHOUSE],
	Cards.Card.BAKER: ["", "Ovens. A cook fire by a well can become a kitchen, with better meals.", Defs.KITCHEN],
	Cards.Card.MASON: ["", "Stone round wells, which keeps them fit to drink in summer. And brick, for homes with clapboard walls.", Defs.WELL],
	Cards.Card.SURGEON: ["", "Can make a sick tent into a sick house, with nurses. Fewer of the sick die there.", Defs.SICK_HOUSE],
	Cards.Card.BREWER: ["", "Brews ale from your wheat. An evening at a public house does twice as much good with it.", Defs.PUBLIC_HOUSE],
	Cards.Card.CHAPLAIN: ["", "Can make a meeting house into a chapel, where people can marry, and reads the prayers in it.", Defs.CHAPEL],
	Cards.Card.CONSTABLE: ["", "Trains your watchmen, who then catch thieves from half as far off again.", Defs.WATCH_HOUSE],
	Cards.Card.WHEELWRIGHT: ["", "Carts for a lumber camp or tar kiln, which bring in five loads at a time.", Defs.LUMBER_CAMP],
	Cards.Card.JOINER: ["", "Clapboard walls for bunkhouses and huts, which then burn a third less wood.", Defs.BUNKHOUSE],
	Cards.Card.THATCHER: ["", "Cabins for stages and camps far from town. With beds there, more people choose the work, and they sleep warm in winter.", Defs.HUNTING_CAMP],
	Cards.Card.SWINEHERD: ["", "%d sows. From a hog pen, they mend the worn soil of a field in two months." % Cards.SOWS, Defs.HOG_PEN],
	Cards.Card.GUNNER: ["", "A cannon, for one of your bulwarks. It breaks up great raids, but the neighbors won't like it.", Defs.PALISADE],
	Cards.Card.INTERPRETER: ["", "Lives with the neighbors, and says what they hold against you. Gifts please them twice as much.", ""],
	Cards.Card.TURNER: ["", "A nine-pin court. Half as good as a public house, but with no ale to brew, and a match every Saturday.", Defs.NINE_PINS],
	Cards.Card.PLANTERS: ["", "Comes with his wife. They show others how, and every homestead sends half as much again to your stores.", Defs.HOMESTEAD],
	Cards.Card.GROWER: ["", "Tobacco, for your fields. It takes twice the people and nobody can eat it, but every ship buys it.", Defs.FARM],
	Cards.Card.SEED: ["Seed", "Enough of every crop for %d more squares." % (Cards.SEED * Crops.SEED_CELLS), Defs.FARM],
	Cards.Card.COPPER: ["Copper", "%d more pieces, to trade with the neighbors." % Cards.COPPER, Defs.LANDING],
	Cards.Card.ALE: ["Ale", "%d more casks of it, for your public houses." % Cards.CASKS, Defs.PUBLIC_HOUSE],
	Cards.Card.HANDS: ["More settlers", "%d more people, who will need food and a roof." % Cards.HANDS, Defs.BUNKHOUSE],
}

var buttons: Array[Button] = []


func _init() -> void:
	add_theme_constant_override("separation", GAP)


func show_hand(sim: Colony, width: float) -> void:
	Widgets.clear(self)
	buttons.clear()
	var each_width := (width - GAP * (sim.hand.size() - 1)) / maxi(1, sim.hand.size())
	for i in sim.hand.size():
		_add(int(sim.hand[i]["card"]), sim.hand[i]["name"], i, each_width, Repairs.can_break_down(sim))


func _add(card: int, person: String, place: int, width: float, has_shops: bool) -> void:
	var inside := width - PADDING * 2.0
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Widgets.box(Color(0.93, 0.87, 0.73), 1, int(PADDING)))
	frame.custom_minimum_size.x = width
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	frame.add_child(column)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 6)
	column.add_child(across)
	var face := Faces.of(card)
	if face != null:
		var likeness := Widgets.scene_picture(FACE)
		likeness.texture = face
		across.add_child(likeness)
	var picture := Widgets.scene_picture(Vector2(inside - (FACE.x + 6.0 if face != null else 0.0), FACE.y))
	picture.texture = Portrait.trader() if SAYS[card][2] == "" else Unlocked.building_picture.call(SAYS[card][2]) if Unlocked.building_picture.is_valid() else null
	across.add_child(picture)
	var heading := Widgets.label(Widgets.sentence(Cards.CARDS[card]["trade"]) if Cards.CARDS.has(card) else SAYS[card][0])
	heading.add_theme_font_size_override("font_size", 15)
	column.add_child(heading)
	var name_line := Widgets.label(person)
	Widgets.tint(name_line, Widgets.INK_FADED)
	column.add_child(name_line)
	var words := Widgets.paragraph(inside)
	words.text = SAYS[card][1] + (SHOP if has_shops and card in [Cards.Card.WHEELWRIGHT, Cards.Card.JOINER] else "")
	words.custom_minimum_size.y = LINES * LINE_HEIGHT
	column.add_child(words)
	var button := Widgets.button("Live with them" if card == Cards.Card.INTERPRETER else "Stay with us" if Cards.CARDS.has(card) else "Unload it" if card != Cards.Card.HANDS else "Let them ashore")
	button.theme_type_variation = "GoButton"
	button.pressed.connect(func() -> void: chosen.emit(place))
	column.add_child(button)
	buttons.append(button)
