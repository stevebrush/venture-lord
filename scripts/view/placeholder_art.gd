extends RefCounted
## Stand-in art drawn by code until there are real sprites. Each picture is
## drawn once and kept.

const B := preload("res://scripts/sim/balance.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Iso := preload("res://scripts/view/iso.gd")
const Pen := preload("res://scripts/view/pen.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const TILE := Vector2i(64, 32)
const TILE_OVERLAP := 2  ## Tiles overlap slightly so no gaps show when zoomed.
const TILE_VARIANTS := 4

## Walls stand in from the edge of the footprint. A whole building sorts by its
## front corner, so this keeps the heads of people beside it clear of the walls.
const WALL_INSET := 0.22
const CAMP_STACKS := 3
const CAMP_STACK_LOGS := 6

const RIPPLE_PHASES := 12
const SHADOW := Color(0.05, 0.08, 0.05, 0.28)
const WOOD := Color(0.47, 0.34, 0.21)
const WOOD_DARK := Color(0.33, 0.23, 0.14)
const WOOD_LIGHT := Color(0.62, 0.47, 0.30)
const CUT_WOOD := Color(0.83, 0.70, 0.48)
const CANVAS := Color(0.86, 0.81, 0.69)

## How a building looks at each point in its construction.
enum Step { STAKES, FRAME_FLAT, FRAME_LOW, FRAME_HIGH, FRAME, WALLS, DONE }
const FRAME_HEIGHT := {
	Step.FRAME_FLAT: 0.08, Step.FRAME_LOW: 0.4, Step.FRAME_HIGH: 0.75, Step.FRAME: 1.0,
}
const HOUSES := {
	Defs.STOREHOUSE: {
		"eave": 28.0, "ridge": 54.0, "wall": Color(0.47, 0.34, 0.21),
		"gable": Color(0.62, 0.47, 0.30), "roof": Color(0.70, 0.58, 0.34),
	},
	Defs.CHURCH: {
		"eave": 26.0, "ridge": 50.0, "wall": Color(0.78, 0.74, 0.64),
		"gable": Color(0.86, 0.82, 0.72), "roof": Color(0.66, 0.56, 0.35),
	},
	Defs.COTTAGE: {
		"eave": 21.0, "ridge": 44.0, "wall": Color(0.74, 0.66, 0.51),
		"gable": Color(0.83, 0.76, 0.61), "roof": Color(0.62, 0.52, 0.33),
	},
}

const HOLLOW := 5  ## The tiles for a green hollow, which is grass to the sim.
const DARK_EARTH := 6  ## The same for dark earth.
const FERNS := 4
const GROUND := {
	WorldMap.Terrain.DEEP: Color(0.15, 0.29, 0.37),
	WorldMap.Terrain.SHALLOW: Color(0.25, 0.43, 0.47),
	WorldMap.Terrain.SAND: Color(0.77, 0.68, 0.48),
	WorldMap.Terrain.GRASS: Color(0.37, 0.48, 0.23),
	WorldMap.Terrain.MARSH: Color(0.33, 0.37, 0.24),
	HOLLOW: Color(0.30, 0.47, 0.20),
	DARK_EARTH: Color(0.29, 0.27, 0.15),
}
## What someone is dressed and equipped for.
enum Role { IDLE, WOODCUTTER, BUILDER, COOK, FISHER, FARMER, SICK }
const SHIRTS := {
	Role.IDLE: Color(0.72, 0.68, 0.58),
	Role.WOODCUTTER: Color(0.66, 0.24, 0.17),
	Role.BUILDER: Color(0.82, 0.58, 0.20),
	Role.COOK: Color(0.95, 0.93, 0.89),
	Role.FISHER: Color(0.23, 0.45, 0.56),
	Role.FARMER: Color(0.52, 0.36, 0.50),
	Role.SICK: Color(0.80, 0.80, 0.70),
}

var _iso: Iso
var _cache: Dictionary[String, Dictionary] = {}


func _init(iso: Iso) -> void:
	_iso = iso


## Points a sprite at a picture from this class.
static func apply(sprite: Sprite2D, art: Dictionary) -> void:
	sprite.texture = art["texture"]
	sprite.offset = art["offset"]
	sprite.centered = false
	sprite.scale = Vector2.ONE / Pen.DETAIL


static func tile_set() -> TileSet:
	var region := TILE + Vector2i.ONE * TILE_OVERLAP * 2
	var kinds := GROUND.size()
	var sheet := Image.create_empty(
		region.x * TILE_VARIANTS, region.y * kinds, false, Image.FORMAT_RGBA8
	)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for kind in kinds:
		for variant in TILE_VARIANTS:
			_draw_tile(sheet, Vector2i(variant, kind) * region, region, kind, rng)

	# Give the see-through corners the tile's colour, or its edges blend to black.
	sheet.fix_alpha_edges()

	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(sheet)
	source.texture_region_size = region
	for kind in kinds:
		for variant in TILE_VARIANTS:
			source.create_tile(Vector2i(variant, kind))
	var tiles := TileSet.new()
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	# Diamond layout makes grid x and y run along the two screen diagonals. The
	# default staggers the rows, which wouldn't match the sim's square grid.
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tiles.tile_size = TILE
	tiles.add_source(source, 0)
	return tiles


static func _draw_tile(
	sheet: Image, at: Vector2i, region: Vector2i, kind: int, rng: RandomNumberGenerator
) -> void:
	var base: Color = GROUND[kind].lightened(rng.randf_range(0.0, 0.035))
	var middle := Vector2(region) * 0.5
	for y in region.y:
		for x in region.x:
			var from_middle := (Vector2(x + 0.5, y + 0.5) - middle).abs() / middle
			if from_middle.x + from_middle.y > 1.0:
				continue
			var color := base.darkened(rng.randf_range(0.0, 0.07))
			if kind in [WorldMap.Terrain.GRASS, HOLLOW] and rng.randf() < (0.07 if kind != HOLLOW else 0.16):
				color = base.lightened(0.12)
			elif kind == DARK_EARTH and rng.randf() < 0.22:
				color = Color(0.31, 0.40, 0.18).darkened(rng.randf_range(0.0, 0.2))
			elif kind == WorldMap.Terrain.SAND and rng.randf() < 0.03:
				color = base.darkened(0.16)
			sheet.set_pixel(at.x + x, at.y + y, color)
	if kind == WorldMap.Terrain.GRASS:
		return
	# Streaks of reflected light on water, and standing pools in the marsh.
	var streaks := {
		WorldMap.Terrain.DEEP: [2, 9, base.lightened(0.09)],
		WorldMap.Terrain.SHALLOW: [3, 8, base.lightened(0.16)],
		WorldMap.Terrain.MARSH: [5, 10, Color(0.20, 0.28, 0.27)],
	}
	if not streaks.has(kind):
		return
	var streak: Array = streaks[kind]
	for i in int(streak[0]):
		var start := at + Vector2i(rng.randi_range(18, 38), rng.randi_range(10, 24))
		sheet.fill_rect(Rect2i(start, Vector2i(rng.randi_range(4, streak[1]), 1)), streak[2])
		if kind == WorldMap.Terrain.MARSH:
			sheet.fill_rect(Rect2i(start + Vector2i(1, 1), Vector2i(6, 1)), streak[2])


func _keep(key: String, draw: Callable) -> Dictionary:
	if not _cache.has(key):
		_cache[key] = draw.call()
	return _cache[key]


func tree(kind: int) -> Dictionary:
	return _keep("tree%d" % kind, _draw_pine if kind == 0 else (_draw_oak if kind == WorldMap.OAK else _draw_broadleaf.bind(kind)))


func _draw_pine() -> Dictionary:
	var pen := Pen.new(Vector2i(56, 76), Vector2(28, 68))
	pen.ellipse(Vector2(5, 0), Vector2(17, 6), SHADOW)
	pen.poly([Vector2(-2, 0), Vector2(2, 0), Vector2(1.5, -20), Vector2(-1.5, -20)], WOOD_DARK)
	var dark := Color(0.13, 0.25, 0.15)
	var light := Color(0.20, 0.35, 0.19)
	for layer in 4:
		var base := -9.0 - layer * 12.0
		var width := 16.0 - layer * 3.2
		var top := Vector2(0, base - 20.0)
		pen.poly([Vector2(-width, base), Vector2(0, base + 4), Vector2(width, base), top], dark)
		pen.poly([Vector2(-width, base), Vector2(-1, base + 3.5), top], light)
	return pen.finish()


## Wider and darker than the rest, on a thick trunk.
func _draw_oak() -> Dictionary:
	var pen := Pen.new(Vector2i(84, 84), Vector2(42, 74))
	pen.ellipse(Vector2(7, 0), Vector2(27, 9), SHADOW)
	pen.poly([Vector2(-5.5, 2), Vector2(5.5, 2), Vector2(3.5, -26), Vector2(-3.5, -26)], WOOD_DARK)
	pen.line(Vector2(0, -18), Vector2(-13, -32), 3.4, WOOD_DARK)
	pen.line(Vector2(0, -18), Vector2(14, -31), 3.4, WOOD_DARK)
	var base := Color(0.20, 0.32, 0.13)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var clumps: Array[Vector2] = [
		Vector2(-20, -28), Vector2(20, -29), Vector2(-7, -25), Vector2(8, -25),
		Vector2(-15, -41), Vector2(16, -42), Vector2(0, -38), Vector2(-6, -53), Vector2(8, -52),
	]
	for clump in clumps:
		pen.ellipse(clump, Vector2(14, 11.5), base.darkened(0.3))
	for clump in clumps:
		pen.ellipse(clump + Vector2(-2, -2), Vector2(11.5, 9), base)
	for i in 60:
		var spot := clumps[rng.randi_range(0, clumps.size() - 1)]
		spot += Vector2(rng.randf_range(-10, 6), rng.randf_range(-9, 3))
		pen.ellipse(spot, Vector2(2.5, 1.8), base.lightened(rng.randf_range(0.05, 0.2)))
	return pen.finish()


func _draw_broadleaf(kind: int) -> Dictionary:
	var pen := Pen.new(Vector2i(64, 68), Vector2(32, 60))
	pen.ellipse(Vector2(6, 0), Vector2(20, 7), SHADOW)
	pen.poly([Vector2(-3, 1), Vector2(3, 1), Vector2(2, -24), Vector2(-2, -24)], WOOD_DARK)
	var base := Color(0.25, 0.37, 0.15) if kind == 1 else Color(0.31, 0.40, 0.16)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + kind
	var clumps: Array[Vector2] = [
		Vector2(-10, -24), Vector2(11, -25), Vector2(0, -21),
		Vector2(-7, -36), Vector2(8, -37), Vector2(0, -44),
	]
	for clump in clumps:
		pen.ellipse(clump, Vector2(12.5, 10.5), base.darkened(0.28))
	for clump in clumps:
		pen.ellipse(clump + Vector2(-2, -2), Vector2(10, 8), base)
	for i in 34:
		var spot := clumps[rng.randi_range(0, clumps.size() - 1)]
		spot += Vector2(rng.randf_range(-9, 5), rng.randf_range(-8, 3))
		pen.ellipse(spot, Vector2(2.4, 1.7), base.lightened(rng.randf_range(0.04, 0.18)))
	return pen.finish()


func stump() -> Dictionary:
	return _keep("stump", func() -> Dictionary:
		var pen := Pen.new(Vector2i(24, 16), Vector2(12, 11))
		pen.ellipse(Vector2(2, 0), Vector2(7, 3), SHADOW)
		pen.poly([Vector2(-4, 0), Vector2(4, 0), Vector2(3.4, -5), Vector2(-3.4, -5)], WOOD_DARK)
		pen.ellipse(Vector2(0, -5), Vector2(3.5, 1.8), CUT_WOOD)
		return pen.finish()
	)


## The blaze cut on a tree that is to be felled.
func mark() -> Dictionary:
	return _keep("mark", func() -> Dictionary:
		var pen := Pen.new(Vector2i(20, 20), Vector2(10, 10))
		pen.ellipse(Vector2.ZERO, Vector2(8, 8), Color(0.25, 0.10, 0.06))
		pen.ellipse(Vector2.ZERO, Vector2(7, 7), Color(0.93, 0.85, 0.66))
		pen.line(Vector2(-3, 5), Vector2(1.5, -4), 1.8, WOOD_DARK)
		pen.poly(
			[Vector2(-1, -4.5), Vector2(4.5, -3.5), Vector2(4, 0.8), Vector2(0.4, -1.4)],
			Color(0.62, 0.17, 0.11)
		)
		return pen.finish()
	)


## Hangs over a site that has work and not enough people.
func needs_people() -> Dictionary:
	return _keep("needs_people", func() -> Dictionary:
		var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
		pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
		pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
		var ink := Color(0.58, 0.16, 0.11)
		pen.ellipse(Vector2(0, -3.4), Vector2(2.9, 3.2), ink)
		pen.ellipse(Vector2(0, -5.6), Vector2(5.4, 1.3), ink)
		pen.poly([Vector2(-5.5, 7.5), Vector2(-4, 0.8), Vector2(4, 0.8), Vector2(5.5, 7.5)], ink)
		return pen.finish()
	)


## Hangs over someone the player has picked out.
func pointer() -> Dictionary:
	return _keep("pointer", func() -> Dictionary:
		var pen := Pen.new(Vector2i(20, 20), Vector2(10, 19))
		pen.poly([Vector2(-8, -15), Vector2(8, -15), Vector2(0, -1)], Color(0.40, 0.09, 0.06))
		pen.poly([Vector2(-5.6, -13.6), Vector2(5.6, -13.6), Vector2(0, -3.8)], Color(0.98, 0.83, 0.42))
		return pen.finish()
	)


## Hangs over visitors who have come to trade.
func trade_sign() -> Dictionary:
	return _keep("trade_sign", func() -> Dictionary:
		var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
		pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.22, 0.30, 0.12))
		pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
		var leaf := Color(0.33, 0.46, 0.20)
		pen.ellipse(Vector2(0, -1.5), Vector2(3.6, 7.2), Color(0.91, 0.70, 0.20))
		for row in 5:
			pen.line(Vector2(-3.2, -5.6 + row * 2.2), Vector2(3.2, -5.6 + row * 2.2), 0.6, Color(0.70, 0.48, 0.12))
		pen.poly([Vector2(0, 8.5), Vector2(-6.4, -1.0), Vector2(-2.2, 2.0)], leaf)
		pen.poly([Vector2(0, 8.5), Vector2(6.4, -1.0), Vector2(2.2, 2.0)], leaf.darkened(0.15))
		return pen.finish()
	)


## Hangs over a lumber camp whose people have nothing left to cut.
func needs_trees() -> Dictionary:
	return _keep("needs_trees", func() -> Dictionary:
		var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
		pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
		pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
		var ink := Color(0.58, 0.16, 0.11)
		pen.line(Vector2(0, 3), Vector2(0, 8), 2.4, ink)
		for tier: Array in [[-8.5, 3.6], [-5.0, 5.0], [-1.0, 6.2]]:
			var top: float = tier[0]
			var wide: float = tier[1]
			pen.poly([Vector2(0, top), Vector2(wide, top + 5.5), Vector2(-wide, top + 5.5)], ink)
		return pen.finish()
	)


## Hangs over a field whose harvest is in, until the player has chosen about seed.
func choose_seed() -> Dictionary:
	return _keep("choose_seed", func() -> Dictionary:
		var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
		pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.25, 0.36, 0.12))
		pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
		var husk := Color(0.36, 0.50, 0.18)
		pen.ellipse(Vector2(0, -1.5), Vector2(3.6, 7.2), Color(0.80, 0.58, 0.14))
		for row in 5:
			for side: float in [-1.6, 0.0, 1.6]:
				pen.ellipse(Vector2(side, -6.0 + row * 2.2), Vector2(0.9, 0.9), Color(0.97, 0.82, 0.36))
		pen.poly([Vector2(0, 9), Vector2(-6.5, 0), Vector2(-2.2, 2.5)], husk)
		pen.poly([Vector2(0, 9), Vector2(6.5, 0), Vector2(2.2, 2.5)], husk.darkened(0.15))
		return pen.finish()
	)


func pile(good: int, count: int) -> Dictionary:
	var shown := mini(count, 6)
	return _keep("pile%d_%d" % [good, shown], _draw_pile.bind(good, shown))


func _draw_pile(good: int, count: int) -> Dictionary:
	var pen := Pen.new(Vector2i(56, 36), Vector2(28, 26))
	pen.ellipse(Vector2(2, 1), Vector2(17, 6), SHADOW)
	var left := count
	var row := 0
	while left > 0:
		var across := mini(3 - row, left) if row < 3 else left
		for i in across:
			var spot := Vector2((i - (across - 1) * 0.5) * 7.0, -row * 5.0)
			if good == B.Good.TIMBER:
				_draw_log(pen, spot)
			elif good == B.Good.CORN or good == B.Good.SEED:
				_draw_basket(pen, spot)
			else:
				_draw_barrel(pen, spot)
		left -= across
		row += 1
	return pen.finish()


static func _draw_log(pen: Pen, at: Vector2) -> void:
	var back := at + Vector2(9, -7)
	pen.line(at + Vector2(-6, 0), back, 5.6, WOOD_DARK)
	pen.line(at + Vector2(-6.6, -1), back + Vector2(-0.6, -1), 3.2, WOOD)
	pen.ellipse(at + Vector2(-6, 0), Vector2(2.8, 3), CUT_WOOD)
	pen.ellipse(at + Vector2(-6, 0), Vector2(1.2, 1.4), WOOD_LIGHT)


static func _draw_barrel(pen: Pen, at: Vector2) -> void:
	pen.ellipse(at, Vector2(4, 2), WOOD_DARK)
	pen.poly(
		[at + Vector2(-3.4, 0), at + Vector2(-4.4, -4.5), at + Vector2(-3.4, -9),
		at + Vector2(3.4, -9), at + Vector2(4.4, -4.5), at + Vector2(3.4, 0)], WOOD
	)
	pen.poly(
		[at + Vector2(-3.4, 0), at + Vector2(-4.4, -4.5), at + Vector2(-3.4, -9),
		at + Vector2(-1.4, -9), at + Vector2(-1.8, 0)], WOOD_LIGHT
	)
	pen.line(at + Vector2(-4.2, -2.6), at + Vector2(4.2, -2.6), 1.0, Color(0.23, 0.22, 0.22))
	pen.line(at + Vector2(-4.2, -6.6), at + Vector2(4.2, -6.6), 1.0, Color(0.23, 0.22, 0.22))
	pen.ellipse(at + Vector2(0, -9), Vector2(3.4, 1.6), CUT_WOOD.darkened(0.12))


## A basket heaped with ears of corn.
static func _draw_basket(pen: Pen, at: Vector2) -> void:
	pen.ellipse(at, Vector2(4.2, 2.1), WOOD_DARK)
	pen.poly(
		[at + Vector2(-3.6, 0), at + Vector2(-5.0, -6), at + Vector2(5.0, -6), at + Vector2(3.6, 0)],
		Color(0.72, 0.56, 0.32)
	)
	for y: float in [-1.8, -4.0]:
		pen.line(at + Vector2(-4.4, y), at + Vector2(4.4, y), 0.7, Color(0.50, 0.37, 0.20))
	for i in 5:
		var ear := at + Vector2(-3.4 + i * 1.7, -6.8 - (i % 2) * 1.3)
		pen.ellipse(ear, Vector2(1.5, 2.2), Color(0.93, 0.76, 0.28) if i % 3 != 1 else Color(0.80, 0.42, 0.22))


## One of the neighbors' trading party, with a basket of corn or without.
func visitor(which: int, loaded: bool) -> Dictionary:
	return _keep("visitor%d_%d" % [which, int(loaded)], _draw_visitor.bind(which, loaded))


func _draw_visitor(which: int, loaded: bool) -> Dictionary:
	var pen := Pen.new(Vector2i(36, 38), Vector2(18, 33))
	var skin := Color(0.62, 0.42, 0.29)
	var hide: Color = [Color(0.71, 0.53, 0.33), Color(0.60, 0.42, 0.26), Color(0.78, 0.62, 0.42)][which % 3]
	var hair := Color(0.11, 0.09, 0.08)
	pen.ellipse(Vector2(1.5, 0), Vector2(6, 2.4), SHADOW)
	if loaded and which > 0:
		_draw_basket(pen, Vector2(-5.5, -7))
	pen.line(Vector2(-1.6, 0), Vector2(-1.5, -7), 2.4, skin.darkened(0.1))
	pen.line(Vector2(1.7, 0), Vector2(1.5, -7), 2.4, skin.darkened(0.25))
	pen.line(Vector2(-1.6, 0.2), Vector2(-1.6, -3.2), 2.8, hide.darkened(0.2))
	pen.line(Vector2(1.7, 0.2), Vector2(1.7, -3.2), 2.8, hide.darkened(0.35))
	pen.poly([Vector2(-3.4, -5.4), Vector2(3.4, -5.4), Vector2(3.0, -14), Vector2(-3.0, -14)], skin)
	# A deerskin mantle over one shoulder, fringed at the hem.
	pen.poly([Vector2(-3.8, -4.6), Vector2(3.6, -5.6), Vector2(1.2, -14.4), Vector2(-3.4, -14)], hide)
	pen.poly([Vector2(0.6, -5.2), Vector2(3.6, -5.6), Vector2(1.2, -14.4)], hide.darkened(0.2))
	for i in 5:
		pen.line(Vector2(-3.6 + i * 1.7, -5.0), Vector2(-3.8 + i * 1.7, -3.2), 0.8, hide.darkened(0.15))
	pen.line(Vector2(-2.2, -13.6), Vector2(1.8, -12.8), 0.9, Color(0.91, 0.90, 0.86))  # Shell beads.
	pen.ellipse(Vector2(0, -17), Vector2(2.6, 3.0), skin)
	pen.ellipse(Vector2(-0.4, -18.7), Vector2(2.9, 2.1), hair)
	pen.poly([Vector2(-3.2, -18.6), Vector2(-1.4, -18.6), Vector2(-1.8, -13.6), Vector2(-3.0, -14)], hair)
	if which == 0:  # Whoever leads them wears copper.
		pen.ellipse(Vector2(0.6, -11.4), Vector2(1.5, 1.5), Color(0.82, 0.45, 0.22))
		pen.ellipse(Vector2(2.4, -16.4), Vector2(0.8, 0.8), Color(0.82, 0.45, 0.22))
	return pen.finish()


func settler(role: Role, carrying: int, eating: bool) -> Dictionary:
	return _keep(
		"settler%d_%d_%d" % [role, carrying, int(eating)],
		_draw_settler.bind(role, carrying, eating)
	)


func _draw_settler(role: Role, carrying: int, eating: bool) -> Dictionary:
	var pen := Pen.new(Vector2i(32, 36), Vector2(16, 31))
	var shirt: Color = SHIRTS[role]
	var skin := Color(0.85, 0.66, 0.51) if role != Role.SICK else Color(0.74, 0.76, 0.56)
	var breeches := Color(0.30, 0.25, 0.21)
	pen.ellipse(Vector2(1.5, 0), Vector2(6, 2.4), SHADOW)
	pen.line(Vector2(-1.6, 0), Vector2(-1.5, -7), 2.4, breeches)
	pen.line(Vector2(1.7, 0), Vector2(1.5, -7), 2.4, breeches.darkened(0.2))
	pen.poly(
		[Vector2(-3.4, -6), Vector2(3.4, -6), Vector2(3.0, -14), Vector2(-3.0, -14)], shirt
	)
	pen.poly(
		[Vector2(1.0, -6), Vector2(3.4, -6), Vector2(3.0, -14), Vector2(1.2, -14)],
		shirt.darkened(0.25)
	)
	pen.poly([Vector2(-2.4, -14.5), Vector2(2.4, -14.5), Vector2(0, -12)], Color(0.94, 0.92, 0.86))
	pen.ellipse(Vector2(0, -16.6), Vector2(2.5, 2.9), skin)
	pen.ellipse(Vector2(0, -18.4), Vector2(4.6, 1.4), Color(0.20, 0.16, 0.13))
	pen.poly(
		[Vector2(-2.3, -18.4), Vector2(2.3, -18.4), Vector2(1.8, -22.4), Vector2(-1.8, -22.4)],
		Color(0.26, 0.21, 0.17)
	)
	if carrying == B.Good.TIMBER:
		pen.line(Vector2(-10, -12.5), Vector2(10, -16.5), 4.2, WOOD_DARK)
		pen.line(Vector2(-10, -13.3), Vector2(10, -17.3), 2.2, WOOD_LIGHT)
		pen.ellipse(Vector2(-10, -12.5), Vector2(1.6, 2.1), CUT_WOOD)
	elif carrying == B.Good.FOOD:
		_draw_barrel(pen, Vector2(4, -5.5))
	elif carrying == B.Good.CORN or carrying == B.Good.SEED:
		_draw_basket(pen, Vector2(4, -6.5))
	elif carrying == B.Good.WATER:  # Two pails on a yoke.
		pen.line(Vector2(-10, -13.5), Vector2(10, -13.5), 1.6, WOOD_LIGHT)
		for x: float in [-9.0, 9.0]:
			pen.line(Vector2(x, -13.5), Vector2(x, -6), 0.6, WOOD_DARK)
			pen.poly([Vector2(x - 3, -6.5), Vector2(x + 3, -6.5), Vector2(x + 2.3, -1), Vector2(x - 2.3, -1)], WOOD)
			pen.ellipse(Vector2(x, -6.5), Vector2(3, 1.2), Color(0.45, 0.64, 0.70))
	elif eating:
		pen.ellipse(Vector2(4.5, -9.5), Vector2(3.4, 1.8), WOOD_DARK)
		pen.ellipse(Vector2(4.5, -10.1), Vector2(2.8, 1.2), Color(0.83, 0.64, 0.36))
	elif role == Role.COOK:
		pen.line(Vector2(3.2, -8), Vector2(7.5, -15), 1.2, WOOD_LIGHT)
		pen.ellipse(Vector2(7.8, -15.6), Vector2(1.9, 1.5), WOOD_LIGHT)
	elif role == Role.FISHER:
		pen.line(Vector2(3.2, -7), Vector2(11, -25), 1.0, WOOD_LIGHT)
		pen.line(Vector2(11, -25), Vector2(13.5, -8), 0.5, Color(0.90, 0.90, 0.86))
	elif role == Role.WOODCUTTER:
		pen.line(Vector2(3.4, -5), Vector2(8, -17), 1.2, WOOD_LIGHT)
		pen.poly(
			[Vector2(7.2, -18), Vector2(11.2, -17), Vector2(10.2, -13.4), Vector2(6.6, -14.8)],
			Color(0.62, 0.64, 0.66)
		)
	elif role == Role.FARMER:  # With a hoe.
		pen.line(Vector2(2.6, -10), Vector2(10.5, -1.5), 1.2, WOOD_LIGHT)
		pen.line(Vector2(10.8, -2.4), Vector2(8.2, 0.6), 2.6, Color(0.42, 0.42, 0.44))
	elif role == Role.BUILDER:
		pen.line(Vector2(3.4, -6), Vector2(7, -13), 1.2, WOOD_LIGHT)
		pen.line(Vector2(5, -14), Vector2(9.4, -12.2), 2.4, Color(0.42, 0.42, 0.44))
	return pen.finish()


## The trodden earth under a building. Drawn beneath everything else.
func plot(size: Vector2i) -> Dictionary:
	return _keep("plot%dx%d" % [size.x, size.y], func() -> Dictionary:
		var pen := Pen.new(Vector2i.ONE * (size.x + size.y) * 32, Vector2(size.x * 32, (size.x + size.y) * 16))
		var corners: Array[Vector2] = []
		for corner: Vector2 in [Vector2(0, 0), Vector2(size.x, 0), Vector2(size), Vector2(0, size.y)]:
			corners.append(_iso.offset(corner - Vector2(size)))
		pen.poly(corners, Color(0.49, 0.41, 0.28))
		return pen.finish()
	)


## Barrels under a canvas sheet, fewer as the stores are carried off.
func landing(size: Vector2i, food: int) -> Dictionary:
	var rows := clampi(ceili(food / 45.0), 0, 4)
	return _keep("landing%d" % rows, _draw_landing.bind(size, rows))


func _draw_landing(size: Vector2i, rows: int) -> Dictionary:
	var pen := Pen.new(Vector2i(136, 110), Vector2(68, 100))
	var at := func(x: float, y: float, height := 0.0) -> Vector2:
		return _iso.offset(Vector2(x, y) - Vector2(size)) - Vector2(0, height)
	for row in rows:
		for i in 4:
			_draw_barrel(pen, at.call(0.4 + row * 0.4, 0.45 + i * 0.4))
	for post: Vector2 in [Vector2(0.15, 0.15), Vector2(1.1, 0.15), Vector2(0.15, 1.75), Vector2(1.1, 1.75)]:
		pen.line(at.call(post.x, post.y), at.call(post.x, post.y, 27), 2.0, WOOD_DARK)
	pen.poly([at.call(0.05, 0.05, 24), at.call(0.62, 0.05, 37), at.call(0.62, 1.95, 37), at.call(0.05, 1.95, 24)], CANVAS.darkened(0.2))
	pen.poly([at.call(0.62, 0.05, 37), at.call(1.2, 0.05, 24), at.call(1.2, 1.95, 24), at.call(0.62, 1.95, 37)], CANVAS)
	pen.poly([at.call(0.05, 1.95, 24), at.call(0.62, 1.95, 37), at.call(1.2, 1.95, 24)], CANVAS.darkened(0.32))
	return pen.finish()


## An iron pot over a ring of stones, with logs to sit on. Burning if `lit`.
func cook_fire(size: Vector2i, done: bool, lit: bool, barrels: int) -> Dictionary:
	var shown := mini(ceili(barrels / 3.0), 4)
	return _keep(
		"fire%d_%d_%d" % [int(done), int(lit), shown],
		_draw_cook_fire.bind(size, done, lit, shown)
	)


func _draw_cook_fire(size: Vector2i, done: bool, lit: bool, barrels: int) -> Dictionary:
	var pen := Pen.new(Vector2i(152, 124), Vector2(76, 112))
	var at := func(x: float, y: float, height := 0.0) -> Vector2:
		return _iso.offset(Vector2(x, y) - Vector2(size)) - Vector2(0, height)
	if not done:
		for stake: Vector2 in [Vector2(0.4, 0.4), Vector2(1.6, 0.4), Vector2(0.4, 1.6), Vector2(1.6, 1.6)]:
			pen.line(at.call(stake.x, stake.y), at.call(stake.x, stake.y, 9), 2.0, CUT_WOOD)
		return pen.finish()
	var iron := Color(0.17, 0.17, 0.18)
	for i in barrels:
		_draw_barrel(pen, at.call(0.2, 0.35 + i * 0.36))
	for bench: Array in [[Vector2(0.5, 0.25), Vector2(1.6, 0.25)], [Vector2(0.35, 1.8), Vector2(1.4, 1.8)]]:
		var near: Vector2 = at.call(bench[0].x, bench[0].y, 3)
		var far: Vector2 = at.call(bench[1].x, bench[1].y, 3)
		pen.line(near, far, 6.0, WOOD_DARK)
		pen.line(near + Vector2(0, -1.2), far + Vector2(0, -1.2), 3.2, WOOD)
		pen.ellipse(far, Vector2(2.8, 3.1), CUT_WOOD)
	var middle: Vector2 = at.call(1.05, 1.05)
	pen.ellipse(middle, Vector2(17, 8.5), Color(0.20, 0.17, 0.14))
	for i in 11:  # The stones.
		var spot := middle + Vector2.from_angle(TAU * i / 11.0) * Vector2(16, 8)
		var gray := 0.46 + (i % 3) * 0.06
		pen.ellipse(spot, Vector2(4.0, 2.9), Color(gray, gray * 0.97, gray * 0.92))
	pen.line(middle + Vector2(-8, 1), middle + Vector2(8, -2), 3.0, WOOD_DARK)
	pen.line(middle + Vector2(-7, -2), middle + Vector2(8, 2), 3.0, WOOD)
	if lit:
		for flame: Array in [[13.0, 18.0, Color(0.86, 0.34, 0.12)], [9.0, 13.0, Color(0.96, 0.62, 0.18)], [5.0, 8.0, Color(1.0, 0.89, 0.50)]]:
			var w: float = flame[0] * 0.5
			var h: float = flame[1]
			pen.poly(
				[middle + Vector2(-w, 1), middle + Vector2(-w * 0.9, -h * 0.5), middle + Vector2(-w * 0.2, -h * 0.4),
				middle + Vector2(0, -h), middle + Vector2(w * 0.5, -h * 0.45), middle + Vector2(w, -h * 0.6), middle + Vector2(w, 1)],
				flame[2]
			)
	# Three poles, a chain and the pot.
	var top := middle + Vector2(0, -46)
	pen.line(middle + Vector2(2, -11), top, 2.2, WOOD_DARK)
	pen.line(top, top + Vector2(0, 18), 1.0, iron)
	pen.ellipse(middle + Vector2(0, -21), Vector2(9, 7.5), iron)
	pen.ellipse(middle + Vector2(0, -26), Vector2(9, 3), Color(0.30, 0.30, 0.31))
	pen.ellipse(middle + Vector2(0, -26), Vector2(7.2, 2.1), Color(0.62, 0.45, 0.24))
	pen.line(middle + Vector2(-19, 5), top, 2.4, WOOD)
	pen.line(middle + Vector2(19, 5), top, 2.4, WOOD_LIGHT)
	return pen.finish()


## Planks on posts reaching out over the water, with racks of drying fish.
## `built` is how much of it is there, from 0 to 1.
## A ship of about a hundred tons, seen from the side with its bow to the left. With
## its sails furled it is lying at anchor.
func ship(under_sail: bool) -> Dictionary:
	return _keep("ship%d" % int(under_sail), _draw_ship.bind(under_sail))


func _draw_ship(under_sail: bool) -> Dictionary:
	var pen := Pen.new(Vector2i(250, 220), Vector2(125, 196))
	var hull := Color(0.36, 0.24, 0.14)
	var sail := Color(0.90, 0.86, 0.75)
	pen.ellipse(Vector2(4, 4), Vector2(92, 13), Color(0.05, 0.10, 0.14, 0.30))
	pen.poly([
		Vector2(-84, -32), Vector2(-60, -24), Vector2(-20, -18), Vector2(40, -20), Vector2(72, -44),
		Vector2(86, -48), Vector2(80, -8), Vector2(64, 4), Vector2(-52, 4), Vector2(-70, -8),
	], hull)
	pen.poly([
		Vector2(-70, -8), Vector2(80, -8), Vector2(64, 4), Vector2(-52, 4)
	], hull.darkened(0.35))
	for y: float in [-13.0, -17.0]:
		pen.line(Vector2(-68, y - 4), Vector2(80, y - 2), 1.3, Color(0.62, 0.47, 0.22))
	pen.poly([Vector2(-84, -32), Vector2(-56, -25), Vector2(-56, -40), Vector2(-82, -43)], hull.lightened(0.10))
	pen.poly([Vector2(46, -22), Vector2(72, -44), Vector2(86, -48), Vector2(84, -60), Vector2(46, -42)], hull.lightened(0.10))
	for x: float in [56.0, 65.0, 74.0]:
		pen.poly([Vector2(x, -36), Vector2(x + 5, -38), Vector2(x + 5, -45), Vector2(x, -43)], Color(0.94, 0.80, 0.45))
	for x in range(-40, 44, 16):
		pen.ellipse(Vector2(x, -13), Vector2(2.4, 2.2), Color(0.12, 0.09, 0.07))
	pen.line(Vector2(-80, -38), Vector2(-116, -62), 3.0, WOOD_DARK)
	# Three masts with their yards: how tall, how wide the sails, and where.
	for mast: Array in [[-48.0, 112.0, 25.0], [0.0, 140.0, 33.0], [52.0, 100.0, 19.0]]:
		var x: float = mast[0]
		var top: float = -mast[1]
		var wide: float = mast[2]
		pen.line(Vector2(x, -20), Vector2(x, top), 3.4, WOOD_DARK)
		for tier: Array in [[0.38, 1.0, 0.34], [0.80, 0.66, 0.24]]:
			var yard := lerpf(-24.0, top, float(tier[0]) + float(tier[2]) * 0.5)
			var half: float = wide * tier[1]
			pen.line(Vector2(x - half, yard), Vector2(x + half, yard), 2.2, WOOD_DARK)
			if under_sail:
				var foot: float = yard - top * tier[2]
				pen.poly([
					Vector2(x - half, yard), Vector2(x + half, yard), Vector2(x + half * 1.06 - 6, foot),
					Vector2(x - half * 0.1 - 9, foot + 4), Vector2(x - half * 1.06 - 5, foot),
				], sail)
				pen.poly([
					Vector2(x + half * 0.35, yard), Vector2(x + half, yard), Vector2(x + half * 1.06 - 6, foot),
					Vector2(x + half * 0.3 - 7, foot + 3),
				], sail.darkened(0.10))
			else:
				pen.line(Vector2(x - half + 2, yard + 2), Vector2(x + half - 2, yard + 2), 4.0, sail.darkened(0.06))
		pen.poly([Vector2(x, top), Vector2(x + 17, top + 3), Vector2(x, top + 8)], Color(0.94, 0.93, 0.90))
		pen.line(Vector2(x, top + 4), Vector2(x + 13, top + 4), 1.8, Color(0.72, 0.16, 0.12))
	return pen.finish()


## Ferns and rushes, for a green hollow.
func fern(kind: int) -> Dictionary:
	return _keep("fern%d" % kind, _draw_fern.bind(kind))


func _draw_fern(kind: int) -> Dictionary:
	var pen := Pen.new(Vector2i(40, 30), Vector2(20, 24))
	var rng := RandomNumberGenerator.new()
	rng.seed = kind + 40
	for clump in 2 + kind % 2:
		var root := Vector2(rng.randf_range(-9, 9), rng.randf_range(-3, 3))
		for i in 7:
			var lean := -1.0 + i / 3.0
			var tip := root + Vector2(lean * 7.0, -9.0 - rng.randf_range(0, 4) + absf(lean) * 4.0)
			var green := Color(0.34, 0.60, 0.22).darkened(rng.randf_range(0.0, 0.35))
			pen.line(root, root.lerp(tip, 0.6) + Vector2(0, -1.5), 1.7, green)
			pen.line(root.lerp(tip, 0.6) + Vector2(0, -1.5), tip, 1.1, green.lightened(0.12))
	if kind % 2 == 0:
		for x: float in [-3.0, 0.5, 3.5]:
			pen.line(Vector2(x, 0), Vector2(x * 1.3, -17), 0.8, Color(0.45, 0.55, 0.27))
			pen.ellipse(Vector2(x * 1.3, -16), Vector2(1.0, 2.6), Color(0.42, 0.27, 0.15))
	return pen.finish()


## A well, or the hole for one, with the earth from it heaped up beside.
func well(size: Vector2i, built: float) -> Dictionary:
	var step := 4 if built >= 1.0 else int(built * 4.0)
	return _keep("well%d" % step, _draw_well.bind(size, step))


func _draw_well(size: Vector2i, step: int) -> Dictionary:
	var pen := Pen.new(Vector2i(140, 110), Vector2(70, 98))
	var at := func(x: float, y: float, height := 0.0) -> Vector2:
		return _iso.offset(Vector2(x, y) - Vector2(size)) - Vector2(0, height)
	var middle: Vector2 = at.call(1.0, 1.0)
	if step < 4:
		for stake: Vector2 in [Vector2(0.3, 0.3), Vector2(1.7, 0.3), Vector2(0.3, 1.7), Vector2(1.7, 1.7)]:
			pen.line(at.call(stake.x, stake.y), at.call(stake.x, stake.y, 9), 2.0, CUT_WOOD)
		if step > 0:
			var heap: Vector2 = at.call(0.5, 1.45)
			pen.ellipse(middle, Vector2(17, 8.5), Color(0.36, 0.26, 0.17))
			pen.ellipse(middle + Vector2(0, 1), Vector2(13, 6), Color(0.13, 0.10, 0.08))
			pen.ellipse(heap, Vector2(7 + step * 3, 3.5 + step), Color(0.40, 0.29, 0.19))
			pen.ellipse(heap + Vector2(-1, -step * 2.0), Vector2(4 + step * 2, 3 + step * 0.8), Color(0.50, 0.37, 0.24))
		return pen.finish()
	pen.ellipse(middle + Vector2(3, 2), Vector2(22, 10), SHADOW)
	for row in 3:
		for i in 14:
			var turn := TAU * (i + row * 0.5) / 14.0
			var gray := 0.50 + ((i * 5 + row * 3) % 4) * 0.045
			var spot := middle + Vector2.from_angle(turn) * Vector2(16, 8) - Vector2(0, row * 4.5)
			pen.ellipse(spot, Vector2(4.4, 3.2), Color(gray, gray * 0.97, gray * 0.90))
	pen.ellipse(middle - Vector2(0, 10.5), Vector2(12.5, 5.6), Color(0.10, 0.12, 0.13))
	pen.ellipse(middle - Vector2(0, 8.8), Vector2(9.5, 3.4), Color(0.25, 0.42, 0.47))
	# Two posts, a roller with the rope, and a little roof over it.
	for x: float in [-16.0, 16.0]:
		pen.line(middle + Vector2(x, -4), middle + Vector2(x, -42), 3.0, WOOD_DARK)
		pen.line(middle + Vector2(x - 0.8, -4), middle + Vector2(x - 0.8, -42), 1.2, WOOD)
	pen.line(middle + Vector2(-18, -30), middle + Vector2(20, -30), 3.4, WOOD_LIGHT)
	pen.line(middle + Vector2(0, -30), middle + Vector2(0, -17), 1.0, CUT_WOOD)
	pen.poly([middle + Vector2(-4, -18), middle + Vector2(4, -18), middle + Vector2(3, -11), middle + Vector2(-3, -11)], WOOD)
	pen.poly([middle + Vector2(-23, -39), middle + Vector2(23, -39), middle + Vector2(16, -54), middle + Vector2(-16, -54)], Color(0.60, 0.49, 0.30))
	pen.poly([middle + Vector2(-23, -39), middle + Vector2(23, -39), middle + Vector2(22, -41.5), middle + Vector2(-22, -41.5)], Color(0.45, 0.35, 0.21))
	return pen.finish()


func fishing_stage(size: Vector2i, built: float, barrels: int) -> Dictionary:
	var step := 0 if built <= 0.0 else (1 if built < 0.5 else (2 if built < 1.0 else 3))
	var shown := mini(ceili(barrels / 5.0), 4)
	return _keep("stage%d_%d" % [step, shown], _draw_fishing_stage.bind(size, step, shown))


func _draw_fishing_stage(size: Vector2i, step: int, barrels: int) -> Dictionary:
	var pen := Pen.new(Vector2i(190, 140), Vector2(78, 110))
	var at := func(x: float, y: float, height := 0.0) -> Vector2:
		return _iso.offset(Vector2(x, y) - Vector2(size)) - Vector2(0, height)
	var deck := 7.0
	var out := 3.2  # It goes this far, past its own ground and over the water.
	if step == 0:
		for stake: Vector2 in [Vector2(0.15, 0.15), Vector2(1.85, 0.15), Vector2(0.15, 1.85), Vector2(1.85, 1.85)]:
			pen.line(at.call(stake.x, stake.y), at.call(stake.x, stake.y, 9), 2.0, CUT_WOOD)
		return pen.finish()
	for x: float in [0.2, 1.2, 2.2, out - 0.05]:
		for y: float in [0.25, 1.75]:
			pen.line(at.call(x, y, -5), at.call(x, y, deck), 3.0, WOOD_DARK)
	for y: float in [0.25, 1.75]:
		pen.line(at.call(0.1, y, deck), at.call(out, y, deck), 2.6, WOOD_DARK)
	if step == 1:
		return pen.finish()
	var planks := 16 if step == 3 else 8
	for i in planks:
		var x := 0.1 + i * (out - 0.1) / 16.0
		var wide := (out - 0.1) / 16.0
		var shade := WOOD_LIGHT if i % 2 == 0 else WOOD_LIGHT.darkened(0.12)
		pen.poly([at.call(x, 0.15, deck), at.call(x + wide, 0.15, deck), at.call(x + wide, 1.85, deck), at.call(x, 1.85, deck)], shade)
	if step == 2:
		return pen.finish()
	pen.poly([at.call(0.1, 1.85, deck), at.call(out, 1.85, deck), at.call(out, 1.85, deck - 3), at.call(0.1, 1.85, deck - 3)], WOOD_DARK)
	pen.poly([at.call(out, 0.15, deck), at.call(out, 1.85, deck), at.call(out, 1.85, deck - 3), at.call(out, 0.15, deck - 3)], WOOD)
	for rack: float in [0.5, 1.0]:  # Fish hung up to dry.
		for x: float in [0.35, 1.75]:
			pen.line(at.call(x, rack, deck), at.call(x, rack, deck + 20), 1.8, WOOD_DARK)
		pen.line(at.call(0.25, rack, deck + 19), at.call(1.85, rack, deck + 19), 1.6, WOOD)
		for i in 6:
			var hook: Vector2 = at.call(0.5 + i * 0.22, rack, deck + 18)
			pen.ellipse(hook + Vector2(0, 4.5), Vector2(1.7, 4.2), Color(0.66, 0.70, 0.72))
			pen.poly([hook + Vector2(0, 8), hook + Vector2(2, 11), hook + Vector2(-2, 11)], Color(0.55, 0.59, 0.62))
	for i in barrels:
		_draw_barrel(pen, at.call(0.4 + i * 0.42, 1.55, deck))
	return pen.finish()


## An open-fronted shelter with a counter, and goods hung up to be seen.
func trading_post(size: Vector2i, built: float, corn: int) -> Dictionary:
	var step := 0 if built <= 0.0 else (1 if built < 0.4 else (2 if built < 1.0 else 3))
	var shown := mini(corn, 4)
	return _keep("post%d_%d" % [step, shown], _draw_trading_post.bind(size, step, shown))


func _draw_trading_post(size: Vector2i, step: int, corn: int) -> Dictionary:
	var pen := Pen.new(Vector2i(160, 132), Vector2(80, 118))
	var at := func(x: float, y: float, height := 0.0) -> Vector2:
		return _iso.offset(Vector2(x, y) - Vector2(size)) - Vector2(0, height)
	var posts: Array[Vector2] = [Vector2(0.2, 0.25), Vector2(1.7, 0.25), Vector2(0.2, 1.35), Vector2(1.7, 1.35)]
	if step == 0:
		for post in posts:
			pen.line(at.call(post.x, post.y), at.call(post.x, post.y, 9), 2.0, CUT_WOOD)
		return pen.finish()
	var back := 34.0
	var front := 25.0
	for post in posts:
		var tall := back if post.y < 1.0 else front
		pen.line(at.call(post.x, post.y), at.call(post.x, post.y, tall), 2.8, WOOD_DARK)
	if step == 1:
		return pen.finish()
	for x: float in [0.2, 1.7]:
		pen.line(at.call(x, 0.25, back), at.call(x, 1.35, front), 2.4, WOOD)
	pen.line(at.call(0.2, 1.35, front), at.call(1.7, 1.35, front), 2.4, WOOD_LIGHT)
	pen.line(at.call(0.2, 0.25, back), at.call(1.7, 0.25, back), 2.4, WOOD_DARK)
	if step == 2:
		return pen.finish()
	# The back wall, with blankets over a rail.
	pen.poly([at.call(0.2, 0.3), at.call(1.7, 0.3), at.call(1.7, 0.3, back - 3), at.call(0.2, 0.3, back - 3)], WOOD.darkened(0.25))
	for i in 5:
		pen.line(at.call(0.2, 0.3, 5 + i * 5), at.call(1.7, 0.3, 5 + i * 5), 0.7, WOOD_DARK)
	for cloth: Array in [[0.35, Color(0.62, 0.16, 0.14)], [0.75, Color(0.20, 0.32, 0.52)]]:
		var x: float = cloth[0]
		pen.poly([at.call(x, 0.42, 9), at.call(x + 0.3, 0.42, 9), at.call(x + 0.3, 0.42, 24), at.call(x, 0.42, 24)], cloth[1])
	# The counter, with copper on it.
	pen.poly([at.call(0.2, 1.2, 11), at.call(1.7, 1.2, 11), at.call(1.7, 1.5, 11), at.call(0.2, 1.5, 11)], WOOD_LIGHT)
	pen.poly([at.call(0.2, 1.5), at.call(1.7, 1.5), at.call(1.7, 1.5, 11), at.call(0.2, 1.5, 11)], WOOD)
	pen.poly([at.call(1.7, 1.2), at.call(1.7, 1.5), at.call(1.7, 1.5, 11), at.call(1.7, 1.2, 11)], WOOD.darkened(0.2))
	var metal := Color(0.82, 0.45, 0.22)
	for x: float in [0.5, 0.85]:
		pen.ellipse(at.call(x, 1.34, 14), Vector2(3.6, 3.0), metal.darkened(0.15))
		pen.ellipse(at.call(x, 1.34, 16.4), Vector2(3.4, 1.4), metal.lightened(0.2))
	pen.ellipse(at.call(1.25, 1.36, 12.4), Vector2(4.6, 1.8), Color(0.35, 0.52, 0.72))
	# Thatch, sloping to the front.
	var roof := Color(0.72, 0.60, 0.36)
	pen.poly([at.call(0.0, 0.1, back + 3), at.call(1.9, 0.1, back + 3), at.call(1.9, 1.55, front + 1), at.call(0.0, 1.55, front + 1)], roof)
	pen.poly([at.call(0.0, 1.55, front + 1), at.call(1.9, 1.55, front + 1), at.call(1.9, 1.55, front - 2), at.call(0.0, 1.55, front - 2)], roof.darkened(0.3))
	pen.poly([at.call(1.9, 0.1, back + 3), at.call(1.9, 1.55, front + 1), at.call(1.9, 1.55, front - 2), at.call(1.9, 0.1, back)], roof.darkened(0.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 34:
		var x := rng.randf_range(0.05, 1.8)
		var y := rng.randf_range(0.15, 1.2)
		var down := func(t: float) -> float: return lerpf(back + 3, front + 1, (t - 0.1) / 1.45)
		var shade := roof.darkened(0.15) if i % 2 == 0 else roof.lightened(0.13)
		pen.line(at.call(x, y, down.call(y)), at.call(x, y + 0.28, down.call(y + 0.28)), 0.9, shade)
	for i in corn:
		_draw_basket(pen, at.call(0.35 + i * 0.36, 1.82))
	return pen.finish()


## Rings on the water over a shoal. `phase` runs from 0 up to RIPPLE_PHASES, and
## `fish` is how many show under the surface.
func ripples(phase: int, fish: int) -> Dictionary:
	return _keep("ripples%d_%d" % [phase, fish], _draw_ripples.bind(phase, fish))


func _draw_ripples(phase: int, fish: int) -> Dictionary:
	var pen := Pen.new(Vector2i(84, 48), Vector2(42, 24))
	var water: Color = GROUND[WorldMap.Terrain.SHALLOW]
	pen.ellipse(Vector2.ZERO, Vector2(30, 14), water.darkened(0.22))
	for i in fish:
		# Each circles at its own distance, a little further round each time.
		var turn := TAU * (i / float(maxi(1, fish)) + phase / float(RIPPLE_PHASES) / maxi(1, fish))
		var reach := Vector2(19, 8.5) if i % 2 == 0 else Vector2(11, 5)
		var at := Vector2.from_angle(turn) * reach
		var ahead := (Vector2.from_angle(turn + 0.3) * reach - at).normalized()
		pen.line(at - ahead * 4.0, at + ahead * 4.0, 3.2, water.darkened(0.55))
		pen.line(at - ahead * 7.0, at - ahead * 4.0, 1.6, water.darkened(0.55))
	var light := Color(0.86, 0.94, 0.96)
	for ring in 3:
		var grown := fposmod(ring / 3.0 + phase / float(RIPPLE_PHASES) / 3.0, 1.0)
		var radius := Vector2(8, 3.7).lerp(Vector2(37, 17.5), grown)
		var last := Vector2.ZERO
		for i in 33:
			var at := Vector2.from_angle(TAU * i / 32.0) * radius
			if i > 0 and i % 8 != 0:
				pen.line(last, at, 1.3 * (1.0 - grown * 0.55), light)
			last = at
	return pen.finish()


## Hangs over a fishing spot while the player is placing a stage.
func fish_sign() -> Dictionary:
	return _keep("fish_sign", func() -> Dictionary:
		var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
		pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.12, 0.27, 0.34))
		pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
		var ink := Color(0.14, 0.34, 0.42)
		pen.ellipse(Vector2(-1.5, 0), Vector2(6.4, 3.6), ink)
		pen.poly([Vector2(3.5, 0), Vector2(9, -4), Vector2(9, 4)], ink)
		pen.ellipse(Vector2(-5, -0.8), Vector2(0.9, 0.9), Color(0.95, 0.88, 0.71))
		return pen.finish()
	)


## A patch of ground staked out for dropping timber, with up to this many logs.
func lumber_camp(size: Vector2i, done: bool, logs: int) -> Dictionary:
	var shown := clampi(logs, 0, CAMP_STACKS * CAMP_STACK_LOGS)
	return _keep("camp%d_%d" % [int(done), shown], _draw_lumber_camp.bind(size, done, shown))


func _draw_lumber_camp(size: Vector2i, done: bool, logs: int) -> Dictionary:
	var pen := Pen.new(Vector2i(152, 104), Vector2(76, 92))
	var at := func(x: float, y: float, height := 0.0) -> Vector2:
		return _iso.offset(Vector2(x, y) - Vector2(size)) - Vector2(0, height)
	var stakes: Array[Vector2] = [
		Vector2(0.15, 0.15), Vector2(1.85, 0.15), Vector2(0.15, 1.85), Vector2(1.85, 1.85),
	]
	for stake in stakes:
		pen.line(at.call(stake.x, stake.y), at.call(stake.x, stake.y, 9), 2.0, CUT_WOOD)
	if not done:
		return pen.finish()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 26:  # Bark and chips trodden into the ground.
		var chip: Vector2 = at.call(rng.randf_range(0.2, 1.8), rng.randf_range(0.2, 1.8))
		pen.ellipse(chip, Vector2(1.6, 0.8), WOOD_LIGHT if i % 2 == 0 else WOOD_DARK)
	# Stacks side by side, three logs wide at the bottom, furthest one first.
	for stack in CAMP_STACKS:
		var left := clampi(logs - stack * CAMP_STACK_LOGS, 0, CAMP_STACK_LOGS)
		for row in 3:
			for i in mini(left, 3 - row):
				var y := 0.28 + stack * 0.56 + (row * 0.5 + i) * 0.17
				var near: Vector2 = at.call(1.66, y, 3.0 + row * 5.0)
				var far: Vector2 = at.call(0.4, y, 3.0 + row * 5.0)
				pen.line(near, far, 6.0, WOOD_DARK)
				pen.line(near + Vector2(0, -1.2), far + Vector2(0, -1.2), 3.2, WOOD)
				pen.ellipse(near, Vector2(2.9, 3.1), CUT_WOOD)
				pen.ellipse(near, Vector2(1.2, 1.4), WOOD_LIGHT)
			left = maxi(0, left - (3 - row))
	return pen.finish()


func house(kind: String, size: Vector2i, step: Step) -> Dictionary:
	return _keep("%s%d" % [kind, step], _draw_house.bind(kind, size, step))


func _draw_house(kind: String, size: Vector2i, step: Step) -> Dictionary:
	var look: Dictionary = HOUSES[kind]
	var pen := Pen.new(
		Vector2i((size.x + size.y) * 32 + 30, (size.x + size.y) * 16 + 70),
		Vector2(size.x * 32 + 12, (size.x + size.y) * 16 + 60)
	)
	var at := func(x: float, y: float, height := 0.0) -> Vector2:
		return _iso.offset(Vector2(x, y) - Vector2(size)) - Vector2(0, height)
	var x0 := WALL_INSET
	var x1 := size.x - WALL_INSET
	var y0 := WALL_INSET
	var y1 := size.y - WALL_INSET
	var mid := size.y * 0.5
	var eave: float = look["eave"]
	var ridge: float = look["ridge"]

	if step == Step.STAKES:
		for corner: Vector2 in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x0, y1), Vector2(x1, y1)]:
			pen.line(at.call(corner.x, corner.y), at.call(corner.x, corner.y, 8), 1.8, CUT_WOOD)
		return pen.finish()

	if step <= Step.FRAME:
		var top: float = eave * FRAME_HEIGHT[step]
		for x: float in [x0, size.x * 0.5, x1]:
			pen.line(at.call(x, y0), at.call(x, y0, top), 2.6, WOOD_DARK)
		pen.line(at.call(x0, y0, top), at.call(x1, y0, top), 2.4, WOOD_DARK)
		pen.line(at.call(x0, y0, top), at.call(x0, y1, top), 2.4, WOOD)
		for x: float in [x0, size.x * 0.5, x1]:
			pen.line(at.call(x, y1), at.call(x, y1, top), 2.6, WOOD)
		pen.line(at.call(x0, y1, top), at.call(x1, y1, top), 2.4, WOOD_LIGHT)
		pen.line(at.call(x1, y0, top), at.call(x1, y1, top), 2.4, WOOD_LIGHT)
		return pen.finish()

	# The long wall, then the gable end.
	var wall: Color = look["wall"]
	var gable: Color = look["gable"]
	pen.poly([at.call(x0, y1), at.call(x1, y1), at.call(x1, y1, eave), at.call(x0, y1, eave)], wall)
	pen.poly([at.call(x1, y0), at.call(x1, y1), at.call(x1, y1, eave), at.call(x1, y0, eave)], gable.darkened(0.06))
	if kind == Defs.COTTAGE:
		_draw_mud_and_stud(pen, at, x0, x1, y0, y1, eave)
	else:
		for i in range(1, 5):
			var height := eave * i / 5.0
			pen.line(at.call(x0, y1, height), at.call(x1, y1, height), 0.7, wall.darkened(0.3))
			pen.line(at.call(x1, y0, height), at.call(x1, y1, height), 0.7, gable.darkened(0.25))
		pen.poly([at.call(x1, mid - 0.36), at.call(x1, mid + 0.36), at.call(x1, mid + 0.36, 20), at.call(x1, mid - 0.36, 20)], WOOD_DARK.darkened(0.35))

	if step == Step.WALLS:
		for x: float in [x0, size.x * 0.5, x1]:
			pen.line(at.call(x, y0, eave), at.call(x, mid, ridge), 2.2, WOOD_DARK)
			pen.line(at.call(x, y1, eave), at.call(x, mid, ridge), 2.2, WOOD)
		pen.line(at.call(x0, mid, ridge), at.call(x1, mid, ridge), 2.4, WOOD_LIGHT)
		return pen.finish()

	var roof: Color = look["roof"]
	pen.poly([at.call(x1, y0, eave), at.call(x1, y1, eave), at.call(x1, mid, ridge)], gable)
	if kind == Defs.COTTAGE:
		pen.line(at.call(x1, mid, eave), at.call(x1, mid, ridge - 3), 1.4, WOOD_DARK)
		pen.line(at.call(x1, y0, eave), at.call(x1, y1, eave), 1.4, WOOD_DARK)
	var low := Vector2(y1 + 0.2, eave - 5.0)
	pen.poly([at.call(x1 + 0.12, y0 - 0.2, eave - 5), at.call(x1 + 0.12, mid, ridge), at.call(x0 - 0.12, mid, ridge), at.call(x0 - 0.12, y0 - 0.2, eave - 5)], roof.darkened(0.3))
	pen.poly([at.call(x0 - 0.12, low.x, low.y), at.call(x1 + 0.12, low.x, low.y), at.call(x1 + 0.12, mid, ridge), at.call(x0 - 0.12, mid, ridge)], roof)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in size.x * 20:
		var x := rng.randf_range(x0 - 0.1, x1 + 0.05)
		var t := rng.randf_range(0.0, 0.8)
		var from := Vector2(lerpf(low.x, mid, t), lerpf(low.y, ridge, t))
		var to := Vector2(lerpf(low.x, mid, t + 0.18), lerpf(low.y, ridge, t + 0.18))
		var shade := roof.darkened(0.16) if i % 2 == 0 else roof.lightened(0.14)
		pen.line(at.call(x, from.x, from.y), at.call(x, to.x, to.y), 0.9, shade)
	pen.line(at.call(x0 - 0.12, mid, ridge), at.call(x1 + 0.12, mid, ridge), 2.6, roof.darkened(0.25))
	if kind == Defs.CHURCH:
		# A little bell-cote over the near gable, with a cross on it.
		var top: Vector2 = at.call(x1 - 0.3, mid, ridge - 2)
		var white: Color = look["gable"]
		pen.poly([top + Vector2(-8, 4), top + Vector2(8, 4), top + Vector2(8, -20), top + Vector2(-8, -20)], white)
		pen.poly([top + Vector2(2, 4), top + Vector2(8, 4), top + Vector2(8, -20), top + Vector2(2, -20)], white.darkened(0.12))
		pen.poly([top + Vector2(-4, -5), top + Vector2(4, -5), top + Vector2(4, -15), top + Vector2(-4, -15)], Color(0.16, 0.13, 0.11))
		pen.ellipse(top + Vector2(0, -8), Vector2(2.4, 3.0), Color(0.66, 0.52, 0.22))
		pen.poly([top + Vector2(-11, -20), top + Vector2(11, -20), top + Vector2(0, -34)], look["roof"].darkened(0.2))
		pen.line(top + Vector2(0, -34), top + Vector2(0, -50), 2.2, WOOD_DARK)
		pen.line(top + Vector2(-5.5, -44), top + Vector2(5.5, -44), 2.2, WOOD_DARK)
	if kind == Defs.COTTAGE:
		# A clay chimney near the far end.
		var foot: Vector2 = at.call(x0 + 0.35, mid, ridge - 4)
		pen.poly([foot + Vector2(-4, 3), foot + Vector2(4, 3), foot + Vector2(3.4, -12), foot + Vector2(-3.4, -12)], Color(0.58, 0.47, 0.36))
		pen.poly([foot + Vector2(1, 3), foot + Vector2(4, 3), foot + Vector2(3.4, -12), foot + Vector2(1, -12)], Color(0.44, 0.35, 0.27))
		pen.ellipse(foot + Vector2(0, -12), Vector2(3.4, 1.4), Color(0.16, 0.13, 0.11))
	return pen.finish()


## Clay walls between upright timbers, with a door and a small window.
static func _draw_mud_and_stud(
	pen: Pen, at: Callable, x0: float, x1: float, y0: float, y1: float, eave: float
) -> void:
	for i in 5:
		var x := lerpf(x0, x1, i / 4.0)
		pen.line(at.call(x, y1), at.call(x, y1, eave), 1.5, WOOD_DARK)
	for i in 4:
		var y := lerpf(y0, y1, i / 3.0)
		pen.line(at.call(x1, y), at.call(x1, y, eave), 1.5, WOOD_DARK)
	var dark := WOOD_DARK.darkened(0.35)
	var a := lerpf(x0, x1, 0.5)
	var b := lerpf(x0, x1, 0.75)
	pen.poly([at.call(a, y1), at.call(b, y1), at.call(b, y1, 15), at.call(a, y1, 15)], dark)
	a = lerpf(y0, y1, 0.36)
	b = lerpf(y0, y1, 0.64)
	pen.poly([at.call(x1, a, 8), at.call(x1, b, 8), at.call(x1, b, 14), at.call(x1, a, 14)], dark)
