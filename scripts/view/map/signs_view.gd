extends CanvasLayer
## Signs that hang over things on the map. They are drawn on the screen and not in the
## world, so nothing hides them and they are always the same size.

const Signs := preload("res://scripts/view/map/signs.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const BOBS := 3.0  ## Points up and down, to catch the eye.
## How far in from each side of the screen a sign stops, when what it hangs over is out of
## sight: left, top, right and bottom, clear of the bars.
const EDGES := [24.0, 88.0, 24.0, 74.0]
const HELD_AT := 60.0  ## Points under a hand of signs, where they would be held,
const CLOSED := 0.26  ## and the angle between two of them, held together,
const OPEN := 0.62  ## or spread out.
const APART := 34.0  ## Points between those along an edge.
const CLICKED_WITHIN := 18.0
## Those that still hang while the map shows where something reaches, or a place for something is being looked for.
const SAID_IN_QUIET: Array[String] = ["gap", "earth", "green", "spring", "sick", "rounds"]

var is_quiet := false

var _signs: Dictionary[String, Sprite2D] = {}
var avoid := Rect2()  ## The small map in the corner, which signs at the edge keep clear of.

var _wanted: Dictionary[String, bool] = {}
var _pinned: Dictionary[String, Vector2] = {}  ## Where those at the edge of the screen are.
var _held: Dictionary[String, bool] = {}  ## Those that are one of several over a building.
var _arrows: Dictionary[String, Polygon2D] = {}


## Call for each sign there should be, then finish(). One that `stays` keeps to the edge of
## the screen when what it hangs over is out of sight, pointing the way. A `number` stands at its corner.
## Several over one building are held like a hand of cards: `card` is which this is, from the top, out of `cards`, and `spread`, from 0 to
## 1, how far they are fanned out.
func hang(what: String, kind: Signs.Kind, camera: Camera3D, over: Vector3, strength := 1.0, stays := false, number := 0, card := 0, cards := 1, spread := 0.0) -> void:
	if is_quiet and what.get_slice(" ", 0) not in SAID_IN_QUIET:
		return
	_wanted[what] = true
	if not _signs.has(what):
		var art := Signs.of(kind)
		var sign := Sprite2D.new()
		sign.texture = art["texture"]
		sign.offset = art["offset"]
		sign.centered = false
		sign.scale = Vector2.ONE / Pen.DETAIL
		add_child(sign)
		_signs[what] = sign
	_signs[what].modulate.a = strength
	if number > 0:
		_show_number(_signs[what], str(number), card == 0 or spread > 0.5)
	var bob := 0.0 if kind == Signs.Kind.MARK else sin(Time.get_ticks_msec() * 0.004) * BOBS
	var at := camera.unproject_position(over)
	_pinned.erase(what)
	if stays:
		var shown := get_viewport().get_visible_rect().grow_individual(-EDGES[0], -EDGES[1], -EDGES[2], -EDGES[3])
		if not shown.has_point(at):
			_pinned[what] = _place_at_edge(at, shown)
			_point(what, (at - _pinned[what]).angle(), Signs.color_of(kind))
			at = _pinned[what]
			bob = 0.0
	if not _pinned.has(what) and _arrows.has(what):
		_arrows[what].hide()
	_signs[what].position = at - Vector2(0, bob)
	_signs[what].rotation = 0.0
	_signs[what].z_index = cards - card
	_held.erase(what)
	if cards > 1 and not _pinned.has(what):
		var turn := _turn(card, cards, spread)
		_held[what] = true
		_signs[what].rotation = turn * lerpf(1.0, 0.25, spread)
		_signs[what].position = at - Vector2(0, bob) + Vector2(0, HELD_AT) + Vector2(0, -HELD_AT).rotated(turn)


## How far round a card is turned. The top one stays in the middle while they are held together, and the others show on either side.
static func _turn(card: int, cards: int, spread: float) -> float:
	var place := (card + 1) / 2 * (1 if card % 2 == 1 else -1)  # 0, and then right and left by turns.
	var middle := 0.5 if cards % 2 == 0 else 0.0
	return lerpf(place * CLOSED, (place - middle) * OPEN, spread)


func _show_number(sign: Sprite2D, number: String, is_seen: bool) -> void:
	var label: Label = sign.get_node_or_null("Number")
	if label == null:
		label = Label.new()
		label.name = "Number"
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Widgets.INK)
		var look := StyleBoxFlat.new()
		look.set_corner_radius_all(7)
		look.bg_color = Widgets.PARCHMENT
		look.content_margin_left = 5
		look.content_margin_right = 5
		label.add_theme_stylebox_override("normal", look)
		label.scale = Vector2.ONE * Pen.DETAIL  # The sign itself is shrunk.
		label.position = Vector2(5, 2) * Pen.DETAIL
		sign.add_child(label)
	label.visible = is_seen
	if label.text != number:
		label.text = number
		label.reset_size()


## The closest place inside the edge, clear of the other signs there.
func _place_at_edge(at: Vector2, shown: Rect2) -> Vector2:
	var found := at.clamp(shown.position, shown.end)
	var corner := avoid.grow(20.0)
	if avoid.has_area() and corner.has_point(found):  # By whichever way out of it is shorter.
		if found.x - corner.position.x > found.y - corner.position.y:
			found.y = corner.position.y
		else:
			found.x = corner.position.x
	var is_side := is_equal_approx(found.x, shown.position.x) or is_equal_approx(found.x, shown.end.x)
	var along := Vector2.DOWN if is_side else Vector2.RIGHT
	if (shown.get_center() - found).dot(along) < 0.0:
		along = -along
	for i in _pinned.size():
		if not _pinned.values().any(func(other: Vector2) -> bool: return other.distance_to(found) < APART):
			break
		found += along * APART
	return found


func _point(what: String, angle: float, color: Color) -> void:
	if not _arrows.has(what):
		var arrow := Polygon2D.new()
		arrow.polygon = PackedVector2Array([Vector2(23, 0), Vector2(14, -6), Vector2(14, 6)])
		arrow.color = color
		arrow.scale = Vector2.ONE * Pen.DETAIL  # The sign itself is shrunk.
		_signs[what].add_child(arrow)
		_arrows[what] = arrow
	_arrows[what].rotation = angle
	_arrows[what].show()


## The name of the sign at the edge of the screen that was clicked, or "".
func clicked(at: Vector2) -> String:
	for what in _pinned:
		if _pinned[what].distance_to(at) <= CLICKED_WITHIN:
			return what
	return ""


## The building whose hand of signs is here, or 0.
func hand_at(at: Vector2) -> int:
	for what in _held:
		if _signs[what].position.distance_to(at) <= CLICKED_WITHIN:
			return what.get_slice(" ", 1).to_int()
	return 0


func is_pinned(what: String) -> bool:
	return _pinned.has(what)


## Takes down whatever wasn't asked for this time.
func finish() -> void:
	for what: String in _signs.keys():
		if not _wanted.has(what):
			_signs[what].queue_free()
			_signs.erase(what)
			_arrows.erase(what)
			_pinned.erase(what)
			_held.erase(what)
	_wanted.clear()


## Whether it has been asked for since the last finish().
func is_wanted(what: String) -> bool:
	return _wanted.has(what)


func has(what: String) -> bool:
	return _signs.has(what)


## How many there are whose name starts this way.
func count(start: String) -> int:
	return _signs.keys().filter(func(what: String) -> bool: return what.begins_with(start)).size()


func strength_of(what: String) -> float:
	return _signs[what].modulate.a if _signs.has(what) else 0.0
