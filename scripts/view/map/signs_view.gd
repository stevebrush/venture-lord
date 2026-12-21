extends CanvasLayer
## Signs that hang over things on the map. They are drawn on the screen and not in the
## world, so nothing hides them and they are always the same size.

const Signs := preload("res://scripts/view/map/signs.gd")
const Pen := preload("res://scripts/view/pen.gd")

const BOBS := 3.0  ## Points up and down, to catch the eye.

var _signs: Dictionary[String, Sprite2D] = {}
var _wanted: Dictionary[String, bool] = {}


## Call for each sign there should be, then finish().
func hang(what: String, kind: Signs.Kind, camera: Camera3D, over: Vector3, strength := 1.0) -> void:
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
	var bob := 0.0 if kind == Signs.Kind.MARK else sin(Time.get_ticks_msec() * 0.004) * BOBS
	_signs[what].position = camera.unproject_position(over) - Vector2(0, bob)


## Takes down whatever wasn't asked for this time.
func finish() -> void:
	for what: String in _signs.keys():
		if not _wanted.has(what):
			_signs[what].queue_free()
			_signs.erase(what)
	_wanted.clear()


func has(what: String) -> bool:
	return _signs.has(what)


## How many there are whose name starts this way.
func count(start: String) -> int:
	return _signs.keys().filter(func(what: String) -> bool: return what.begins_with(start)).size()


func strength_of(what: String) -> float:
	return _signs[what].modulate.a if _signs.has(what) else 0.0
