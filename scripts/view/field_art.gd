extends RefCounted
## Draws corn fields: the hills of earth, and the corn on them as it grows. More
## placeholder art, made the same way as the rest.

const Building := preload("res://scripts/sim/building.gd")
const B := preload("res://scripts/sim/balance.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Iso := preload("res://scripts/view/iso.gd")
const Pen := preload("res://scripts/view/pen.gd")

## How the corn on one tile looks.
enum Look { BARE, SPROUTS, KNEE_HIGH, TALL, TASSELS, RIPE, STUBBLE }
## How tall it stands.
const HEIGHT := {
	Look.SPROUTS: 4.5, Look.KNEE_HIGH: 11.0, Look.TALL: 18.0, Look.TASSELS: 23.0,
	Look.RIPE: 22.0, Look.STUBBLE: 3.5,
}
## Days of growing before it looks like this.
const GROWN := {
	Look.TASSELS: 70, Look.TALL: 42, Look.KNEE_HIGH: 18, Look.SPROUTS: 4,
}
const WEEDY := 70  ## Hoeing this poor lets the weeds show.
const HILLS: Array[Vector2] = [
	Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25),
]
const EARTH := Color(0.44, 0.33, 0.21)
const HILL := Color(0.54, 0.41, 0.27)
const GREEN := Color(0.36, 0.54, 0.20)
const STRAW := Color(0.80, 0.68, 0.38)
const EAR := Color(0.93, 0.74, 0.25)
const WEED := Color(0.27, 0.42, 0.17)

var _iso: Iso
var _cache: Dictionary[String, Dictionary] = {}


func _init(iso: Iso) -> void:
	_iso = iso


## How the corn looks on each tile of a field, a row at a time.
static func looks(field: Building) -> Array[Look]:
	var tiles := field.rect().get_area()
	var all: Array[Look] = []
	var look := Look.BARE
	var crop := field.crop
	if crop.state == Crop.State.GROWING:
		for each: Look in GROWN:
			if look == Look.BARE and crop.days >= GROWN[each]:
				look = each
	var standing := 0
	if crop.state == Crop.State.RIPE:
		standing = ceili(crop.left * tiles / float(maxi(1, crop.size)))
		look = Look.STUBBLE
	for i in tiles:
		all.append(Look.RIPE if i >= tiles - standing else look)
	return all


static func is_weedy(field: Building) -> bool:
	return field.crop.state in [Crop.State.GROWING, Crop.State.RIPE] and field.crop.care() < WEEDY


## The ground, dug as far as `dug` goes from 0 to 1, with stakes round it until
## it is done.
func ground(size: Vector2i, dug: float) -> Dictionary:
	var tiles := floori(dug * size.x * size.y)
	var key := "ground%dx%d_%d" % [size.x, size.y, tiles]
	if not _cache.has(key):
		_cache[key] = _draw_ground(size, tiles)
	return _cache[key]


func corn(look: Look, weedy: bool, variant: int) -> Dictionary:
	var key := "corn%d_%d_%d" % [look, int(weedy), variant]
	if not _cache.has(key):
		_cache[key] = _draw_corn(look, weedy, variant)
	return _cache[key]


func _draw_ground(size: Vector2i, tiles: int) -> Dictionary:
	var pen := Pen.new(
		Vector2i((size.x + size.y) * 32 + 8, (size.x + size.y) * 16 + 20),
		Vector2(size.y * 32 + 4, (size.x + size.y) * 16 + 14)
	)
	var at := func(x: float, y: float) -> Vector2: return _iso.offset(Vector2(x, y) - Vector2(size))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var done := tiles >= size.x * size.y
	if not done:  # Trodden grass, where it has yet to be dug.
		pen.poly([at.call(0, 0), at.call(size.x, 0), at.call(size.x, size.y), at.call(0, size.y)], Color(0.45, 0.50, 0.27))
	for i in tiles:
		var x := i % size.x
		var y := i / size.x
		pen.poly([at.call(x, y), at.call(x + 1, y), at.call(x + 1, y + 1), at.call(x, y + 1)], EARTH)
	for i in tiles:
		for hill in HILLS:
			var middle: Vector2 = at.call(i % size.x + 0.5 + hill.x, i / size.x + 0.5 + hill.y)
			middle += Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6))
			pen.ellipse(middle + Vector2(1.2, 1.2), Vector2(8.0, 3.8), EARTH.darkened(0.22))
			pen.ellipse(middle, Vector2(7.2, 3.3), HILL)
			pen.ellipse(middle + Vector2(-1.2, -0.8), Vector2(4.0, 1.6), HILL.lightened(0.12))
	if not done:
		var corners: Array[Vector2] = [at.call(0, 0), at.call(size.x, 0), at.call(size.x, size.y), at.call(0, size.y)]
		for i in 4:
			pen.line(corners[i] - Vector2(0, 7), corners[(i + 1) % 4] - Vector2(0, 7), 0.7, Color(0.88, 0.83, 0.70))
			pen.line(corners[i], corners[i] - Vector2(0, 9), 2.0, Color(0.50, 0.36, 0.22))
	return pen.finish()


func _draw_corn(look: Look, weedy: bool, variant: int) -> Dictionary:
	var pen := Pen.new(Vector2i(60, 56), Vector2(30, 44))
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	for hill in HILLS:
		var foot := _iso.offset(hill)
		if weedy:
			for i in 7:
				var from := foot + Vector2(rng.randf_range(-12, 12), rng.randf_range(-3, 4))
				var tip := from + Vector2(rng.randf_range(-3, 3), rng.randf_range(-8, -4))
				pen.line(from, tip, 1.5, WEED.lightened(rng.randf_range(0.0, 0.22)))
		if look != Look.BARE:
			for stalk in (1 if look == Look.SPROUTS else 2):
				var lean := rng.randf_range(-1.0, 1.0)
				_draw_stalk(pen, foot + Vector2(stalk * 4.6 - 2.3, stalk * 0.8 - 0.4), look, lean, rng)
	return pen.finish()


func _draw_stalk(pen: Pen, foot: Vector2, look: Look, lean: float, rng: RandomNumberGenerator) -> void:
	var tall: float = HEIGHT[look] * rng.randf_range(0.9, 1.08)
	var top := foot + Vector2(lean * tall * 0.08, -tall)
	var color := GREEN.lightened(rng.randf_range(0.0, 0.10))
	if look == Look.RIPE or look == Look.STUBBLE:
		color = STRAW.darkened(rng.randf_range(0.0, 0.14))
	pen.line(foot, top, 1.7, color.darkened(0.20))
	if look == Look.STUBBLE:
		return
	var leaves := 2 if look == Look.SPROUTS else (4 if look == Look.KNEE_HIGH else 6)
	for i in leaves:
		var side := -1.0 if i % 2 == 0 else 1.0
		var from := foot.lerp(top, 0.18 + 0.72 * i / leaves)
		var reach := 2.6 if look == Look.SPROUTS else rng.randf_range(5.0, 7.0)
		var bend := from + Vector2(side * reach * 0.55, -reach * 0.55)
		var tip := from + Vector2(side * reach, -reach * 0.10)
		var shade := color if side < 0 else color.darkened(0.13)
		pen.line(from, bend, 1.9, shade)
		pen.line(bend, tip, 1.3, shade.lightened(0.07))
	if look == Look.TASSELS or look == Look.RIPE:
		for spread: float in [-2.2, 0.0, 2.2]:
			pen.line(top, top + Vector2(spread, -4.2 + absf(spread) * 0.5), 1.0, STRAW.lightened(0.15))
	if look == Look.RIPE:
		pen.ellipse(foot.lerp(top, 0.52) + Vector2(1.6, 0), Vector2(1.9, 3.6), EAR)
