extends VBoxContainer
## What is in a storehouse, at the landing place or by a cook fire, as a case of slots with a
## picture of each thing. Only for looking at: it sorts itself, tools first and then barrels.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const COLUMNS := 20
const FEW := 24  ## Slots, up to which a place gets a narrower case.
const FEW_COLUMNS := 12
const ROWS := 10  ## As many as show at once.
const SLOT := 25.0
const DETAIL := 3.0  ## Pixels for each unit of a picture. A slot is about that sharp.
const KEY_PICTURE := 22.0
const FRAME := Color(0.24, 0.16, 0.10)
const EMPTY := Color(0.36, 0.26, 0.17)
const FILLED := Color(0.47, 0.35, 0.23)
const ROTTEN := Color(0.32, 0.35, 0.18)
const IRON := Color(0.27, 0.28, 0.30)
const STEEL := Color(0.52, 0.55, 0.58)
const SHINE := Color(0.82, 0.84, 0.86)
const CORN := Color(0.93, 0.74, 0.22)
const FUR := Color(0.36, 0.29, 0.24)
const TAIL := Color(0.78, 0.55, 0.50)
const RATS_A_PICTURE := 14  ## Rats for each that is drawn among the barrels.
const FISH := Color(0.62, 0.72, 0.76)

## Every kind of thing, in the order they are shown, with what to call one and many.
const PEAS := Color(0.50, 0.68, 0.26)
const SQUASH := Color(0.88, 0.52, 0.16)
const WHEAT := Color(0.90, 0.76, 0.42)
const KINDS := {
	B.Good.AXE: ["axe", "axes"],
	B.Good.HOOKS: ["set of fish hooks", "sets of fish hooks"],
	B.Good.MUSKET: ["fowling piece", "fowling pieces"],
	B.Good.CATCH: ["barrel of fresh fish and meat", "barrels of fresh fish and meat"],
	B.Good.FOOD: ["barrel of provisions", "barrels of provisions"],
	B.Good.CORN: ["barrel of corn", "barrels of corn"],
	B.Good.VEGETABLES: ["barrel of vegetables", "barrels of vegetables"],
	B.Good.WHEAT: ["barrel of wheat", "barrels of wheat"],
	B.Good.SEED: ["barrel of seed corn", "barrels of seed corn"],
	B.Good.BAD_CATCH: ["barrel of rotten fish and meat", "barrels of rotten fish and meat"],
	B.Good.BAD: ["barrel of rotten provisions", "barrels of rotten provisions"],
	B.Good.BAD_CORN: ["barrel of rotten corn", "barrels of rotten corn"],
}

const PEAS_PICTURE := -1  ## Not a good, but what the pictures of crops are called here.
const SQUASH_PICTURE := -2
const LEAF_PICTURE := -3
const CROP_PICTURES := {Crops.Kind.MAIZE: B.Good.CORN, Crops.Kind.PEAS: PEAS_PICTURE, Crops.Kind.BEANS: SQUASH_PICTURE, Crops.Kind.WHEAT: B.Good.WHEAT, Crops.Kind.TOBACCO: LEAF_PICTURE}

static var _rat: Texture2D
static var _pictures: Dictionary[int, Texture2D] = {}

var slots: Case
var _scroll: ScrollContainer
var _key: HFlowContainer
var _entries: Dictionary[int, Dictionary] = {}


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	slots = Case.new()
	_scroll.add_child(slots)
	_key = HFlowContainer.new()
	_key.add_theme_constant_override("h_separation", 16)
	_key.add_theme_constant_override("v_separation", 4)
	add_child(_key)
	for good: int in KINDS:
		var entry := HBoxContainer.new()
		entry.add_theme_constant_override("separation", 5)
		_key.add_child(entry)
		var image := TextureRect.new()
		image.texture = picture(good)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.custom_minimum_size = Vector2.ONE * KEY_PICTURE
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		entry.add_child(image)
		var words := Widgets.label()
		entry.add_child(words)
		_entries[good] = {"entry": entry, "words": words}


func show_stock(building: Building) -> void:
	var inside: Array[int] = []
	for good: int in KINDS:
		var count := building.amount(good)
		_entries[good]["entry"].visible = count > 0
		_entries[good]["words"].text = words_for(good, count)
		for i in count:
			inside.append(good)
	slots.fill(inside, int(building.def()["slots"]))
	slots.show_rats(building.rats)
	_scroll.custom_minimum_size.y = minf(slots.custom_minimum_size.y, ROWS * SLOT)


static func words_for(good: int, count: int) -> String:
	return "%d %s" % [count, KINDS[good][0 if count == 1 else 1]]


## Drawn once for each kind, about 24 units across.
static func picture(good: int) -> Texture2D:
	if not _pictures.has(good):
		var pen := Pen.new(Vector2i(24, 24), Vector2(12, 12), DETAIL)
		match good:
			B.Good.AXE:
				_draw_axe(pen)
			B.Good.HOOKS:
				_draw_hook(pen)
			B.Good.MUSKET:
				_draw_musket(pen)
			B.Good.CORN:
				_draw_barrel(pen, Color(0.62, 0.43, 0.25))
				for x: float in [-4.2, 0.0, 4.2]:
					pen.ellipse(Vector2(x, -8.6), Vector2(2.2, 3.0), CORN)
			B.Good.VEGETABLES, PEAS_PICTURE:  # Pods, and among all of them a squash.
				_draw_barrel(pen, Color(0.58, 0.42, 0.25))
				for x: float in [-4.4, 0.4, 4.6]:
					pen.ellipse(Vector2(x, -8.4), Vector2(2.6, 2.4), PEAS.darkened(0.25))
					pen.ellipse(Vector2(x, -8.8), Vector2(1.8, 1.6), PEAS)
				if good == B.Good.VEGETABLES:
					pen.ellipse(Vector2(1.6, -8.8), Vector2(3.0, 2.6), SQUASH)
			SQUASH_PICTURE:
				_draw_barrel(pen, Color(0.58, 0.42, 0.25))
				for x: float in [-3.6, 3.4]:
					pen.ellipse(Vector2(x, -8.6), Vector2(3.4, 3.0), SQUASH.darkened(0.25))
					pen.ellipse(Vector2(x, -8.8), Vector2(2.4, 2.4), SQUASH)
			LEAF_PICTURE:
				_draw_barrel(pen, Color(0.58, 0.42, 0.25))
				for x: float in [-4.0, 0.0, 4.0]:
					pen.poly([Vector2(x, -6.0), Vector2(x - 2.4, -9.0), Vector2(x, -12.0), Vector2(x + 2.4, -9.0)], Color(0.62, 0.45, 0.19).darkened(absf(x) * 0.04))
			B.Good.WHEAT:  # Ears of it, standing up.
				_draw_barrel(pen, Color(0.64, 0.46, 0.27))
				for x: float in [-4.6, -1.5, 1.5, 4.6]:
					pen.ellipse(Vector2(x, -9.0), Vector2(1.2, 3.0), WHEAT)
			B.Good.CATCH:  # A tail and a head over the edge.
				_draw_barrel(pen, Color(0.68, 0.47, 0.28))
				_draw_catch(pen, FISH)
			B.Good.SEED:
				_draw_sack(pen)
			B.Good.BAD:
				_draw_rotten(pen)
			B.Good.BAD_CATCH:
				_draw_rotten(pen)
				_draw_catch(pen, Color(0.60, 0.66, 0.42))
			B.Good.BAD_CORN:
				_draw_rotten(pen)
				for x: float in [-4.2, 0.0, 4.2]:
					pen.ellipse(Vector2(x, -8.6), Vector2(2.2, 3.0), Color(0.60, 0.50, 0.16))
			_:
				_draw_barrel(pen, Color(0.68, 0.47, 0.28))
		_pictures[good] = pen.finish()["texture"]
	return _pictures[good]


static func rat_picture() -> Texture2D:
	if _rat == null:
		var pen := Pen.new(Vector2i(24, 24), Vector2(12, 12), DETAIL)
		for look: Array in [[0.9, Color(0.10, 0.07, 0.05)], [0.0, FUR]]:  # The outline, then the rat.
			var edge: float = look[0]
			var color: Color = look[1]
			var tail: Color = color if edge > 0.0 else TAIL
			pen.line(Vector2(-6, 8), Vector2(-10, 6.4), 1.3 + edge, tail)
			pen.line(Vector2(-10, 6.4), Vector2(-10.6, 2.6), 1.1 + edge, tail)
			pen.ellipse(Vector2(-1.4, 6.0), Vector2(5.6, 4.2) + Vector2.ONE * edge, color)
			pen.ellipse(Vector2(5.0, 6.0), Vector2(3.6, 2.7) + Vector2.ONE * edge, color)
			pen.ellipse(Vector2(3.4, 3.0), Vector2(1.7, 1.7) + Vector2.ONE * edge, color)
		pen.ellipse(Vector2(3.4, 3.0), Vector2(1.0, 1.0), TAIL)
		pen.ellipse(Vector2(6.2, 5.2), Vector2(0.7, 0.7), Color(0.05, 0.04, 0.03))
		pen.ellipse(Vector2(8.7, 6.4), Vector2(0.7, 0.7), TAIL)
		_rat = pen.finish()["texture"]
	return _rat


## A tail and a head, over the edge of a barrel.
static func _draw_catch(pen: Pen, color: Color) -> void:
	pen.poly([Vector2(-5.2, -8.4), Vector2(-3.6, -8.4), Vector2(-3.2, -10), Vector2(-1.4, -11.8), Vector2(-4.4, -11.0), Vector2(-7.4, -11.8), Vector2(-5.6, -10)], color)
	pen.ellipse(Vector2(3.4, -9.4), Vector2(2.6, 2.6), color)
	pen.ellipse(Vector2(4.2, -10.0), Vector2(0.7, 0.7), IRON)


## A barrel gone green, with black spots.
static func _draw_rotten(pen: Pen) -> void:
	_draw_barrel(pen, Color(0.42, 0.45, 0.27))
	for spot: Array in [[Vector2(-3, -2), 1.9], [Vector2(3, 2.5), 2.2], [Vector2(-1.5, 6), 1.4], [Vector2(3.4, -4), 1.2]]:
		pen.ellipse(spot[0], Vector2.ONE * float(spot[1]), Color(0.17, 0.20, 0.10))


static func _draw_barrel(pen: Pen, wood: Color) -> void:
	pen.poly(_staves(0.0, 9.4), wood.darkened(0.45))
	pen.poly(_staves(0.8, 8.5), wood)
	pen.poly([Vector2(-5.0, -8), Vector2(-2.2, -8), Vector2(-2.6, 9.6), Vector2(-4.8, 9.6)], wood.lightened(0.2))
	pen.poly([Vector2(4.4, -8), Vector2(6.6, -8), Vector2(8.2, 0), Vector2(6.4, 9.6), Vector2(4.4, 9.6)], wood.darkened(0.16))
	for y: float in [-5.2, 5.4]:
		pen.line(Vector2(-8.9, y), Vector2(8.9, y), 2.0, IRON)
	pen.ellipse(Vector2(0, -9.0), Vector2(7.2, 2.4), wood.darkened(0.45))
	pen.ellipse(Vector2(0, -9.0), Vector2(6.2, 1.7), wood.lightened(0.12))


## The outline of a barrel, widest in the middle.
static func _staves(inset: float, belly: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var t := i / 4.0 - 1.0
			var y := t * side * -1.0 * (10.6 - inset)
			points.append(Vector2(side * (belly - 2.0 * t * t), y))
	return points


static func _draw_axe(pen: Pen) -> void:
	pen.line(Vector2(-7.5, 9), Vector2(5, -8), 2.4, Color(0.40, 0.26, 0.14))
	pen.line(Vector2(-7.3, 8.4), Vector2(4.6, -7.6), 1.2, Color(0.72, 0.52, 0.32))
	pen.poly([Vector2(1.4, -8.6), Vector2(5.6, -5.2), Vector2(8.6, 2.6), Vector2(10.6, -2.2), Vector2(10, -7), Vector2(6.8, -10)], STEEL)
	pen.poly([Vector2(8.6, 2.6), Vector2(10.6, -2.2), Vector2(10, -7), Vector2(9.0, -6.4), Vector2(9.2, -2.4)], SHINE)


static func _draw_musket(pen: Pen) -> void:
	pen.line(Vector2(-10, 7), Vector2(10, -8), 1.6, STEEL)  # The barrel.
	pen.poly([Vector2(-11, 5.4), Vector2(-3, -0.6), Vector2(-1.2, 1.8), Vector2(-7.4, 9.6), Vector2(-10.6, 9.4)], Color(0.40, 0.26, 0.14))
	pen.line(Vector2(-3.6, 0.8), Vector2(5, -5.6), 1.6, Color(0.50, 0.33, 0.18))
	pen.ellipse(Vector2(-3.2, 2.6), Vector2(1.3, 1.3), STEEL)


static func _draw_hook(pen: Pen) -> void:
	for look: Array in [[1.6, IRON], [0.0, SHINE]]:  # The outline, then the hooks.
		var edge: float = look[0]
		var color: Color = look[1]
		for at: Array in [[Vector2(-3.4, 0), 0.8], [Vector2(5.0, 1.4), 0.7]]:
			var from: Vector2 = at[0]
			var s: float = at[1]
			var points: Array[Vector2] = [Vector2(4, -10), Vector2(4, 4)]
			for i in range(1, 9):
				points.append(Vector2(0, 4) + Vector2.from_angle(PI * i / 8.0) * 4.0)
			points.append(Vector2(-4, 0.5))
			for i in points.size() - 1:
				pen.line(from + points[i] * s, from + points[i + 1] * s, 1.7 + edge, color)
			pen.line(from + Vector2(-4, 0.5) * s, from + Vector2(-1.6, 3.2) * s, 1.4 + edge, color)
			pen.ellipse(from + Vector2(4, -10) * s, Vector2.ONE * (1.7 + edge / 2.0), color)


static func _draw_sack(pen: Pen) -> void:
	var cloth := Color(0.78, 0.68, 0.48)
	pen.ellipse(Vector2(0, 3), Vector2(8.2, 7.4), cloth.darkened(0.35))
	pen.ellipse(Vector2(0, 2.8), Vector2(7.3, 6.6), cloth)
	pen.poly([Vector2(-4, -3), Vector2(-5, -9.6), Vector2(5, -9.6), Vector2(4, -3)], cloth)
	pen.line(Vector2(-3.8, -5), Vector2(3.8, -5), 1.8, Color(0.42, 0.28, 0.15))
	for at: Vector2 in [Vector2(-2.6, 3), Vector2(2.6, 3), Vector2(0, 6), Vector2(0, 0.4)]:
		pen.ellipse(at, Vector2(1.5, 1.9), CORN.darkened(0.12))


## The slots themselves.
class Case extends Control:
	var inside: Array[int] = []  ## What is in each, from the first.
	var count := 0  ## How many there are, filled or not.
	var rats := 0  ## How many are drawn.
	var columns := COLUMNS

	func _init() -> void:
		custom_minimum_size.x = COLUMNS * SLOT

	## `most` is how many slots the place has, or less than 0 for as many as it needs.
	func fill(goods: Array[int], most: int) -> void:
		var needed := maxi(most, goods.size())
		if most < 0:  # Always whole rows, and never fewer than a case that has a limit shows.
			needed = maxi(ROWS, ceili(goods.size() / float(COLUMNS))) * COLUMNS
		if inside == goods and count == needed:
			return
		inside = goods
		count = needed
		columns = FEW_COLUMNS if most > 0 and most <= FEW else COLUMNS
		custom_minimum_size.y = ceili(count / float(columns)) * SLOT
		queue_redraw()

	func show_rats(living: int) -> void:
		var wanted := ceili(living / float(RATS_A_PICTURE))
		if wanted != rats:
			rats = wanted
			queue_redraw()

	## The good in the slot at a point, or NONE.
	func good_at(at: Vector2) -> int:
		var column := floori(at.x / SLOT)
		var index := floori(at.y / SLOT) * columns + column
		if column < 0 or column >= columns or index < 0 or index >= inside.size():
			return B.Good.NONE
		return inside[index]

	func _get_tooltip(at: Vector2) -> String:
		var good := good_at(at)
		return "" if good == B.Good.NONE else Widgets.sentence(KINDS[good][0])

	func _draw() -> void:
		draw_rect(Rect2(0, 0, columns * SLOT, custom_minimum_size.y), FRAME)
		for i in count:
			var slot := Rect2(Vector2(i % columns, i / columns) * SLOT, Vector2.ONE * SLOT)
			var good := inside[i] if i < inside.size() else B.Good.NONE
			var color := EMPTY if good == B.Good.NONE else (ROTTEN if good in B.FOODS and good not in B.FRESH else FILLED)
			draw_rect(slot.grow(-0.75), color)
			if good != B.Good.NONE:
				draw_texture_rect(InventoryView.picture(good), slot.grow(-0.5), false)
		var food: Array[int] = []
		for i in inside.size():
			if inside[i] in B.FOODS:
				food.append(i)
		for i in mini(rats, food.size()):  # Spread evenly among the barrels.
			var at := food[i * food.size() / rats if rats <= food.size() else i]
			draw_texture_rect(InventoryView.rat_picture(), Rect2(Vector2(at % columns, at / columns) * SLOT, Vector2.ONE * SLOT), false)
