extends CanvasLayer
## A handful of hearts that rise from the chapel when two people are married there, and from a homestead when a child is
## born, with its name. Drawn on the screen, like the signs.

const BuildingsView := preload("res://scripts/view/map/buildings_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")

const COUNT := 7
const APART := 0.55  ## Seconds between one and the next.
const RISES := 2.6  ## Seconds that each takes,
const HIGH := 78.0  ## and points that it goes up.
const WIDE := 20.0  ## Points to either side.
const LASTS := COUNT * APART + RISES
const SIZE := 9.0
const PINK := Color(0.95, 0.45, 0.62)  ## Red would be bad news.
const RIM := Color(1.0, 0.94, 0.90)

const CHAPEL_HIGH := 2.9  ## Over the middle of a chapel,
const HOUSE_HIGH := 1.7  ## and of a homestead.
const LETTERS := 20

## What is going on now, each with the "place" it is over, by id, how "high", for how long so far ("since") and a "name" to show, or "".
var shown: Array[Dictionary] = []
var _wed_on := -2  ## The day of the last wedding seen. -2 is before anything has been looked at.
var _child := 0  ## The next child to be born when last looked at.
var _paper := Node2D.new()


func _init() -> void:
	add_child(_paper)
	_paper.draw.connect(_draw_all)


func is_showing() -> bool:
	return not shown.is_empty()


func show_state(sim: Colony, camera: Camera3D, buildings: BuildingsView, delta: float) -> void:
	if _wed_on != -2:
		if sim.wed_on != _wed_on and sim.wed_on == sim.day():
			for each in sim.buildings:
				if each.kind == Defs.CHAPEL and each.done and not each.is_shut():
					_begin(each.id, CHAPEL_HIGH, "")
					break
		for child: Dictionary in sim.children:
			if int(child["id"]) >= _child:
				_begin(child["place"], HOUSE_HIGH, String(child["name"]).get_slice(" ", 0))
	_wed_on = sim.wed_on
	_child = sim.next_child_id
	if shown.is_empty():
		return
	for each in shown:
		each["since"] += delta
		var place := sim.building_by_id(each["place"])
		if place == null:
			each["since"] = LASTS
		else:
			each["at"] = camera.unproject_position(buildings.middle_of(place.rect()) + Vector3.UP * float(each["high"]))
	shown.assign(shown.filter(func(each: Dictionary) -> bool: return each["since"] < LASTS))
	_paper.queue_redraw()


func _begin(place: int, high: float, name: String) -> void:
	shown.append({"place": place, "high": high, "since": 0.0, "name": name, "at": Vector2.ZERO})


func _draw_all() -> void:
	for each in shown:
		_draw_hearts(each["at"], each["since"])
		if each["name"] != "":
			var seen := smoothstep(0.0, 0.4, each["since"]) * (1.0 - smoothstep(LASTS - 1.0, LASTS, each["since"]))
			var font := ThemeDB.fallback_font
			var at: Vector2 = each["at"] + Vector2(-font.get_string_size(each["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x / 2.0, 6.0)
			_paper.draw_string_outline(font, at, each["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, 6, Color(0.16, 0.09, 0.06, seen))
			_paper.draw_string(font, at, each["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS, Color(RIM, seen))


func _draw_hearts(from: Vector2, since: float) -> void:
	for i in COUNT:
		var part := (since - i * APART) / RISES
		if part < 0.0 or part > 1.0:
			continue
		var side := (i * 37 % 11 / 5.0 - 1.0) * WIDE
		var at := from + Vector2(side + sin(part * 7.0 + i) * 5.0, -HIGH * part)
		var big := SIZE * (0.75 + i * 5 % 4 * 0.15) * smoothstep(0.0, 0.15, part)
		var seen := 1.0 - smoothstep(0.65, 1.0, part)
		if big > 0.5:
			_paper.draw_colored_polygon(_heart(at, big * 1.22), Color(RIM, seen))
			_paper.draw_colored_polygon(_heart(at, big), Color(PINK, seen))


static func _heart(at: Vector2, big: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		points.append(at + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * big / 16.0)
	return points
