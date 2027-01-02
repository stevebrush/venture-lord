extends PanelContainer
## What can be added to a building, in a dark box at the top of the first page of its window: a picture to click, and beside it
## its name, what it costs in smaller letters, and in a few words what it does. Once it is begun, a bar shows how far along it is instead of the
## cost, with a × to stop it.

## Something for the sim to do. See Colony.apply_command().
signal ordered(command: Dictionary)

const Prices := preload("res://scripts/sim/prices.gd")
const Training := preload("res://scripts/sim/training.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Weirs := preload("res://scripts/sim/weirs.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const Pen := preload("res://scripts/view/pen.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const NOT_BEGUN := -1.0
const SIDE := 48.0  ## Of a picture.
const PAD := 12
const SAYS := 340.0  ## How wide the words may be, before they take another line.
const COSTS := 11  ## How big the letters of the cost are.
const BAR := Vector2(130, 14)
const ARROW := 22.0
const WOOD := Color(0.47, 0.32, 0.18)
const PALE := Color(0.80, 0.63, 0.41)
const IRON := Color(0.25, 0.25, 0.27)
const STONE := Color(0.60, 0.59, 0.56)
const BRICK := Color(0.64, 0.29, 0.19)
const BRONZE := Color(0.72, 0.52, 0.20)
const THATCH := Color(0.78, 0.64, 0.36)

static var _pictures: Dictionary[String, Texture2D] = {}

var buttons: Dictionary[String, Button] = {}  ## By the name of what each adds.
var bars: Dictionary[String, ProgressBar] = {}
var _lines: Dictionary[String, Dictionary] = {}
var _list := VBoxContainer.new()
var _arrow := TextureRect.new()  ## The sign that hangs over the building on the map.


func _init() -> void:
	var dark := Widgets.box(Widgets.PARCHMENT_DARK.darkened(0.1), 1, PAD)
	dark.content_margin_top = PAD
	dark.content_margin_bottom = PAD
	add_theme_stylebox_override("panel", dark)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	column.add_child(heading)
	_arrow.custom_minimum_size = Vector2.ONE * ARROW
	_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_arrow.texture = Signs.of(Signs.Kind.UPGRADE)["texture"]
	heading.add_child(_arrow)
	heading.add_child(Widgets.label("Upgrades"))
	_list.add_theme_constant_override("separation", 12)
	column.add_child(_list)


## Everything that can be added to a building now, or is being. Each has a "name", a "picture", its "price" (see prices.gd), or what it "costs" in words if that is something else, what it "does",
## the "command" that begins or stops it, how far along it is as a "part" of 1, and "why" it can't be begun, or "".
static func offers(sim: Colony, building: Building) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not building.done or building.dismantling or building.is_ruin():
		return found
	if building.carting or Carts.may_build(sim, building):
		found.append({
			"name": "Handcarts", "picture": "carts", "price": {"lumber": Carts.COST}, "does": "Everyone here brings in %d loads at a time." % Carts.HOLDS,
			"part": building.making / float(Carts.TICKS) if building.carting else NOT_BEGUN, "why": Carts.problem(sim, building),
			"command": {"type": "build_carts"},
		})
	if building.staking or Weirs.may_build(sim, building):
		found.append({
			"name": "Fish weir", "picture": "weir", "price": Weirs.PRICE, "does": "Fish swim into it. %d people catch what %d do with a net." % [B.WEIR_HANDS, B.WEIR_HANDS * B.WEIR_TIMES],
			"part": building.making / float(Weirs.TICKS) if building.staking else NOT_BEGUN, "why": Weirs.problem(sim, building),
			"command": {"type": "build_weir"},
		})
	if building.training or Training.may_begin(sim, building):
		found.append({
			"name": "Train the men", "picture": "target", "price": Training.PRICE, "does": "Whoever serves here loads faster, shoots straighter and is hit less.",
			"part": building.making / float(Training.TICKS) if building.training else NOT_BEGUN, "why": Training.problem(sim, building),
			"command": {"type": "train"},
		})
	if building.is_farm():
		for of: int in [Fittings.Of.FIRST, Fittings.Of.SCARECROW, Fittings.Of.DOG]:
			if building.fitting and building.fit_of == of or Fittings.may_fit(sim, building, of):
				found.append(_field_fitting(sim, building, of))
	elif building.fitting or Fittings.may_fit(sim, building):
		found.append(_fitting(sim, building))
	if building.upgrading or Upgrades.may_begin(sim, building):
		var into: String = Defs.BECOMES[building.kind]
		found.append({
			"name": Defs.DEFS[into]["name"], "picture": into, "price": Upgrades.price(building),
			"does": {
				Defs.KITCHEN: "Ovens make better meals, which lift spirits. Nobody can cook here until it is done.",
				Defs.SICK_HOUSE: "%d beds, and nurses. Fewer of the sick die. Nobody can lie here until it is done." % Needs.SEATS[Defs.SICK_HOUSE],
				Defs.CHAPEL: "It reaches twice as far, and people can marry in it. Nobody can pray here until it is done.",
			}[into],
			"part": Upgrades.progress(building) if building.upgrading else NOT_BEGUN, "why": Upgrades.problem(sim, building),
			"command": {"type": "upgrade"},
		})
	if building.boarding or Clapboard.may_board(sim, building):
		found.append({
			"name": "Brick walls" if building.boarded else "Clapboard walls", "picture": "brick" if building.boarded else "boards", "price": Clapboard.price(building) if sim.picks_work else {}, "costs": "" if sim.picks_work else "%d clapboard" % B.WALL_BOARDS,
			"does": "Far fewer fall sick in winter, it burns half the wood of mud walls, and no fire can take it." if building.boarded else "Fewer fall sick in winter, and it burns less wood.",
			"part": building.making / float(Clapboard.TICKS[building.kind]) if building.boarding else NOT_BEGUN, "why": Clapboard.walls_problem(sim, building),
			"command": {"type": "board_walls"},
		})
	return found


## Whether something new could be added, even if there isn't the lumber for it yet. A cannon that would only be moved is nothing new, and
## a field where something grows can wait.
static func is_offered(sim: Colony, building: Building) -> bool:
	var is_moved := building.kind == Defs.BULWARK and not Fittings.has_cannon_to_spare(sim)
	return offers(sim, building).any(func(offer: Dictionary) -> bool: return offer["part"] == NOT_BEGUN and not (building.is_farm() and building.crop.state != Crop.State.NONE) and not (is_moved and offer["command"]["type"] == "fit"))


static func _field_fitting(sim: Colony, field: Building, of: int) -> Dictionary:
	return {
		"name": ["Corn hills", "Scarecrow", "Dog"][of], "picture": ["hills", "scarecrow", "dog"][of],
		"price": Fittings.price(sim, field, of), "costs": "",
		"does": [
			"Beans and squash among the corn, as the neighbors plant. Corn gives a fifth more here, for less hoeing.",
			"It keeps the crows off. Food crops here give a tenth more.",
			"It keeps the deer off. Food crops here give a tenth more.",
		][of],
		"part": field.making / float(Fittings.ticks(field)) if field.fitting and field.fit_of == of else NOT_BEGUN, "why": Fittings.problem(sim, field, of),
		"command": {"type": "fit", "of": of},
	}


static func _fitting(sim: Colony, building: Building) -> Dictionary:
	var kind := building.kind
	var is_moved := kind == Defs.BULWARK and not Fittings.has_cannon_to_spare(sim)
	return {
		"name": {Defs.STOREHOUSE: "Tight casks and cats", Defs.WELL: "Stone lining", Defs.BULWARK: "Move the cannon here" if is_moved else "Cannon", Defs.CHAPEL: "Keep the Sabbath"}.get(kind, "Cabin"),
		"picture": {Defs.STOREHOUSE: "casks", Defs.WELL: "stone", Defs.BULWARK: "cannon", Defs.CHAPEL: "bell"}.get(kind, "cabin"),
		"price": Fittings.price(sim, building), "costs": "Nothing, but it can't be fired meanwhile" if is_moved else "",
		"does": {
			Defs.STOREHOUSE: "Half as much food spoils, and rats eat half as much.", Defs.WELL: "The water is better in summer, and the well lasts twice as long.",
			Defs.BULWARK: "It breaks up big raids. It takes %d men to fire, and the neighbors won't like it." % W.CANNON_CREW,
			Defs.CHAPEL: "Hang bells. Those who work near this chapel rest on Sundays, work faster all week and steal less.",
		}.get(kind, "Its crew sleep here, warm, and need no other bed near."),
		"part": building.making / float(Fittings.TICKS[kind]) if building.fitting else NOT_BEGUN, "why": Fittings.problem(sim, building),
		"command": {"type": "fit"},
	}


func show_state(sim: Colony, building: Building) -> void:
	var now := offers(sim, building)  # There are none for what is only planned.
	visible = not now.is_empty()
	_arrow.modulate.a = 1.0 if is_offered(sim, building) else 0.0  # It keeps its place, so that nothing moves.
	for each in _lines:  # Never one that is about to be shown again: hiding a button while it is held down undoes the click.
		if not now.any(func(offer: Dictionary) -> bool: return offer["name"] == each):
			_lines[each]["line"].hide()
	for offer in now:
		var key: String = offer["name"]
		if not _lines.has(key):
			_add_line(key, offer["picture"])
		var line := _lines[key]
		var is_begun: bool = offer["part"] != NOT_BEGUN
		line["line"].show()
		line["command"] = offer["command"].merged({"id": building.id, "on": not is_begun})
		buttons[key].visible = not is_begun
		buttons[key].disabled = offer["why"] != ""
		buttons[key].mouse_default_cursor_shape = Control.CURSOR_ARROW if buttons[key].disabled else Control.CURSOR_POINTING_HAND
		buttons[key].modulate.a = 0.5 if buttons[key].disabled else 1.0
		buttons[key].tooltip_text = offer["why"] if buttons[key].disabled else ""
		line["does"].text = offer["does"]
		var is_short: bool = offer["why"] != ""
		_show_price(sim, line["costs"], offer, is_short)
		line["costs"].visible = not is_begun
		line["working"].visible = is_begun
		bars[key].value = clampf(offer["part"], 0.0, 1.0) * 100.0


## What there is too little of is in red. If something else is in the way, that is said in place of the price.
func _show_price(sim: Colony, costs: HBoxContainer, offer: Dictionary, is_short: bool) -> void:
	var price: Dictionary = offer["price"]
	var is_in_the_way := is_short and Prices.problem(sim, price) == ""
	var wanted := Prices.KINDS.filter(func(kind: String) -> bool: return price.get(kind, 0) > 0)
	if is_in_the_way:
		wanted = []
	for i in costs.get_child_count():
		var part: Label = costs.get_child(i)
		part.visible = i < maxi(1, wanted.size())
		if i < wanted.size():
			part.text = "%d %s%s" % [price[wanted[i]], wanted[i], "," if i < wanted.size() - 1 else ""]
			Widgets.tint(part, Widgets.WAX if Prices.is_short(sim, price, wanted[i]) else Widgets.INK)
		elif i == 0:
			part.text = offer["why"] if is_in_the_way else offer["costs"]
			Widgets.tint(part, Widgets.WAX if is_short else Widgets.INK)


func _add_line(key: String, picture_of: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(row)
	var button := Widgets.button("")
	button.icon = picture(picture_of)
	button.expand_icon = true
	button.theme_type_variation = "UpgradeButton"
	button.custom_minimum_size = Vector2.ONE * SIDE
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(func() -> void: ordered.emit(_lines[key]["command"]))
	row.add_child(button)
	var said := VBoxContainer.new()
	said.add_theme_constant_override("separation", 2)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(said)
	var title := Widgets.label()
	title.text = key
	said.add_child(title)
	var costs := HBoxContainer.new()
	costs.add_theme_constant_override("separation", 4)
	for i in Prices.KINDS.size():
		var part := Widgets.label()
		part.add_theme_font_size_override("font_size", COSTS)
		costs.add_child(part)
	said.add_child(costs)
	var working := HBoxContainer.new()
	said.add_child(working)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = BAR
	bar.show_percentage = false
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	working.add_child(bar)
	var stop := Widgets.button("×")
	stop.tooltip_text = "Stop, and have the lumber back"
	stop.pressed.connect(func() -> void: ordered.emit(_lines[key]["command"]))
	working.add_child(stop)
	var does := Widgets.paragraph(SAYS)
	said.add_child(does)
	buttons[key] = button
	bars[key] = bar
	_lines[key] = {"line": row, "costs": costs, "does": does, "working": working, "command": {}, "stop": stop}


# --- The pictures -------------------------------------------------------------


static func picture(of: String) -> Texture2D:
	if not _pictures.has(of):
		var pen := Pen.new(Vector2i(24, 24), Vector2(12, 12), 4.0)
		match of:
			"carts":
				pen.line(Vector2(-11, 3), Vector2(4, -1), 1.4, WOOD)
				pen.poly([Vector2(-5, -6), Vector2(10, -6), Vector2(8, 3), Vector2(-3, 3)], PALE)
				pen.line(Vector2(-4.4, -3), Vector2(9.4, -3), 0.6, WOOD)
				_wheel(pen, Vector2(3, 5), 5.0)
			"weir":
				for i in 6:
					for side: float in [-1.0, 1.0]:
						pen.line(Vector2(-10 + i * 2.6, side * (9 - i * 1.4) - 3), Vector2(-10 + i * 2.6, side * (9 - i * 1.4) + 3), 1.3, WOOD)
				for side: float in [-1.0, 1.0]:
					pen.line(Vector2(-10, side * 9), Vector2(3, side * 2), 1.1, PALE)
				for i in 8:
					var at := Vector2(7, 0) + Vector2.from_angle(TAU * i / 8.0) * 4.6
					pen.line(at - Vector2(0, 2.4), at + Vector2(0, 2.4), 1.3, WOOD)
			"casks":
				_cask(pen, Vector2(-5, 2))
				_cask(pen, Vector2(5, 2))
			"stone", "brick":
				_courses(pen, STONE if of == "stone" else BRICK)
			"boards":
				for i in 5:
					pen.poly([Vector2(-10, -9 + i * 4), Vector2(10, -9 + i * 4), Vector2(10, -5.6 + i * 4), Vector2(-10, -5.6 + i * 4)], PALE.darkened(0.06 * (i % 2)))
					pen.line(Vector2(-10, -5.4 + i * 4), Vector2(10, -5.4 + i * 4), 0.7, WOOD)
			"hills":  # A mound with corn on it, and a bean up the stalk.
				pen.ellipse(Vector2(0, 9), Vector2(10.0, 4.0), WOOD)
				pen.line(Vector2(0, 8), Vector2(0, -10), 1.6, Color(0.45, 0.58, 0.20))
				for leaf: Array in [[Vector2(0, 2), Vector2(-9, -3)], [Vector2(0, -1), Vector2(9, -6)], [Vector2(0, -5), Vector2(-7, -10)]]:
					pen.line(leaf[0], leaf[1], 1.5, Color(0.45, 0.58, 0.20))
				pen.ellipse(Vector2(2.4, -3), Vector2(1.9, 4.2), Color(0.93, 0.76, 0.25))
				pen.ellipse(Vector2(-6, 6), Vector2(3.4, 2.6), Color(0.87, 0.52, 0.16))
			"scarecrow":
				pen.line(Vector2(0, 11), Vector2(0, -6), 1.5, WOOD)
				pen.line(Vector2(-11, -2), Vector2(11, -2), 1.5, WOOD)
				pen.poly([Vector2(-8, -4), Vector2(8, -4), Vector2(8, 0), Vector2(4, 0), Vector2(5, 7), Vector2(-5, 7), Vector2(-4, 0), Vector2(-8, 0)], BRICK)
				pen.ellipse(Vector2(0, -7), Vector2(2.8, 3.0), PALE)
				pen.poly([Vector2(-6, -8.4), Vector2(6, -8.4), Vector2(6, -9.8), Vector2(3, -9.8), Vector2(2, -12), Vector2(-2, -12), Vector2(-3, -9.8), Vector2(-6, -9.8)], IRON)
			"dog":
				var tan_coat := Color(0.80, 0.60, 0.34)
				pen.poly([Vector2(-8, -1), Vector2(5, -2), Vector2(5, 4), Vector2(-8, 4)], tan_coat)
				for x: float in [-7.0, -4.6, 2.0, 4.2]:
					pen.line(Vector2(x, 3), Vector2(x, 10), 1.5, tan_coat)
				pen.line(Vector2(-8, 0), Vector2(-11, -6), 1.3, tan_coat)
				pen.poly([Vector2(3, -2), Vector2(4, -9), Vector2(9, -9), Vector2(9, -3), Vector2(5, 1)], tan_coat)
				pen.poly([Vector2(8, -7), Vector2(12, -6), Vector2(12, -3), Vector2(8, -3)], IRON)
				pen.poly([Vector2(3.4, -9.4), Vector2(6, -9), Vector2(4.4, -4.4)], IRON)
			"target":
				pen.line(Vector2(0, -2), Vector2(0, 11), 1.8, WOOD)
				for ring: Array in [[8.0, PALE], [5.4, BRICK], [2.6, PALE]]:
					pen.ellipse(Vector2(0, -3), Vector2.ONE * ring[0], ring[1])
				pen.ellipse(Vector2(0, -3), Vector2.ONE * 1.1, IRON)
			"bell":
				pen.poly([Vector2(-10, -11), Vector2(10, -11), Vector2(10, -8), Vector2(-10, -8)], WOOD)
				pen.poly([Vector2(-3, -7), Vector2(3, -7), Vector2(5, 1), Vector2(8, 6), Vector2(-8, 6), Vector2(-5, 1)], BRONZE)
				pen.ellipse(Vector2(0, 8), Vector2(2.0, 2.0), IRON)
			"cannon":
				pen.poly([Vector2(-10, -4), Vector2(9, -7), Vector2(9, -3), Vector2(-10, 2)], IRON)
				pen.ellipse(Vector2(-10, -1), Vector2(2.0, 3.0), IRON)
				pen.poly([Vector2(-9, 2), Vector2(3, 0), Vector2(5, 5), Vector2(-9, 5)], WOOD)
				_wheel(pen, Vector2(-1, 5), 4.4)
			"kitchen":
				pen.poly([Vector2(-10, 9), Vector2(-10, -2), Vector2(-6, -8), Vector2(6, -8), Vector2(10, -2), Vector2(10, 9)], BRICK)
				pen.ellipse(Vector2(0, 5), Vector2(5.6, 6.4), IRON)
				pen.poly([Vector2(-4, 9), Vector2(0, 0), Vector2(4, 9)], Color(0.93, 0.55, 0.17))
				pen.poly([Vector2(-2, 9), Vector2(0, 4), Vector2(2, 9)], Color(1.0, 0.82, 0.36))
				pen.poly([Vector2(-12, 9), Vector2(12, 9), Vector2(12, 12), Vector2(-12, 12)], STONE)
			"sick_house":  # A bed.
				pen.poly([Vector2(-11, -8), Vector2(-9, -8), Vector2(-9, 9), Vector2(-11, 9)], WOOD)
				pen.poly([Vector2(9, -2), Vector2(11, -2), Vector2(11, 9), Vector2(9, 9)], WOOD)
				pen.poly([Vector2(-9, 1), Vector2(9, 1), Vector2(9, 5), Vector2(-9, 5)], PALE)
				pen.ellipse(Vector2(-5.5, -1), Vector2(3.0, 2.2), Color(0.95, 0.93, 0.88))
				pen.poly([Vector2(-2, -2), Vector2(9, -2), Vector2(9, 3), Vector2(-2, 3)], BRICK)
			"chapel":  # Two bells in a frame on the end of its roof.
				pen.poly([Vector2(-10, 10), Vector2(-10, 1), Vector2(10, 1), Vector2(10, 10)], PALE)
				pen.poly([Vector2(-12, 2), Vector2(-9, -5), Vector2(9, -5), Vector2(12, 2)], THATCH)
				for x: float in [-9.0, 0.0]:
					pen.line(Vector2(x, -5), Vector2(x, -11), 1.2, WOOD)
				pen.line(Vector2(-10.5, -11), Vector2(1.5, -11), 1.6, WOOD)
				for x: float in [-6.4, -2.6]:
					pen.ellipse(Vector2(x, -7.8), Vector2(1.5, 2.0), IRON)
				for x: float in [-7.0, 4.0]:
					pen.poly([Vector2(x, 7), Vector2(x, 4), Vector2(x + 3, 4), Vector2(x + 3, 7)], IRON)
				pen.poly([Vector2(-1.8, 10), Vector2(-1.8, 4), Vector2(1.8, 4), Vector2(1.8, 10)], WOOD)
			_:  # A cabin.
				pen.poly([Vector2(-8, 9), Vector2(-8, -1), Vector2(8, -1), Vector2(8, 9)], PALE)
				pen.poly([Vector2(-11, 0), Vector2(0, -10), Vector2(11, 0)], THATCH)
				pen.poly([Vector2(-2, 9), Vector2(-2, 2), Vector2(2, 2), Vector2(2, 9)], WOOD)
		_pictures[of] = pen.finish()["texture"]
	return _pictures[of]


static func _wheel(pen: Pen, at: Vector2, wide: float) -> void:
	pen.ellipse(at, Vector2.ONE * wide, WOOD)
	pen.ellipse(at, Vector2.ONE * wide * 0.72, PALE)
	for i in 3:
		var spoke := Vector2.from_angle(PI * i / 3.0) * wide * 0.8
		pen.line(at - spoke, at + spoke, 0.9, WOOD)


static func _cask(pen: Pen, at: Vector2) -> void:
	pen.poly([at + Vector2(-3.6, -9), at + Vector2(3.6, -9), at + Vector2(4.8, -1), at + Vector2(3.6, 7), at + Vector2(-3.6, 7), at + Vector2(-4.8, -1)], WOOD.lightened(0.15))
	for y: float in [-6.0, 4.0]:
		pen.line(at + Vector2(-4.4, y), at + Vector2(4.4, y), 1.5, IRON)


static func _courses(pen: Pen, color: Color) -> void:
	pen.poly([Vector2(-10, -9), Vector2(10, -9), Vector2(10, 9), Vector2(-10, 9)], color.darkened(0.45))
	for row in 4:
		var from := -10.0 - (4.0 if row % 2 == 1 else 0.0)
		for i in 4:
			var left := maxf(-10.0, from + i * 7.0) + 0.4
			var right := minf(10.0, from + i * 7.0 + 6.4)
			if right > left + 0.6:
				pen.poly([Vector2(left, -8.6 + row * 4.5), Vector2(right, -8.6 + row * 4.5), Vector2(right, -4.9 + row * 4.5), Vector2(left, -4.9 + row * 4.5)], color.lightened(0.07 * ((row + i) % 3)))
