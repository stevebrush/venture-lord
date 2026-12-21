extends RefCounted
## Draws smooth filled shapes into a texture. Used only for placeholder art.
##
## Coordinates are in world units around an anchor point, which is where the
## finished sprite touches the ground.

const DETAIL := 2.0  ## Texture pixels per world unit, so zooming in stays sharp.
const SMOOTHING := 3.0  ## Drawn this much larger, then shrunk.

var _image: Image
var _anchor: Vector2
var _detail: float
var _scale: float


func _init(size: Vector2i, anchor: Vector2, detail := DETAIL) -> void:
	_anchor = anchor
	_detail = detail
	_scale = detail * SMOOTHING
	_image = Image.create_empty(
		int(size.x * _scale), int(size.y * _scale), false, Image.FORMAT_RGBA8
	)


func poly(points: Array[Vector2], color: Color) -> void:
	var low := INF
	var high := -INF
	var pixels: Array[Vector2] = []
	for point in points:
		var pixel := (point + _anchor) * _scale
		pixels.append(pixel)
		low = minf(low, pixel.y)
		high = maxf(high, pixel.y)
	for row in range(maxi(0, floori(low)), mini(_image.get_height(), ceili(high))):
		var y := row + 0.5
		var crossings: Array[float] = []
		for i in pixels.size():
			var a := pixels[i]
			var b := pixels[(i + 1) % pixels.size()]
			if (a.y <= y) != (b.y <= y):
				crossings.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		crossings.sort()
		for i in range(0, crossings.size() - 1, 2):
			_span(row, crossings[i], crossings[i + 1], color)


func ellipse(middle: Vector2, radius: Vector2, color: Color) -> void:
	var points: Array[Vector2] = []
	for i in 28:
		points.append(middle + Vector2.from_angle(TAU * i / 28.0) * radius)
	poly(points, color)


func line(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var side := (to - from).orthogonal().normalized() * width * 0.5
	poly([from + side, to + side, to - side, from - side], color)


## Returns a sprite that sits with its anchor at its own position.
func finish() -> Dictionary:
	_image.fix_alpha_edges()
	_image.resize(
		int(_image.get_width() / SMOOTHING), int(_image.get_height() / SMOOTHING),
		Image.INTERPOLATE_LANCZOS
	)
	return {"texture": ImageTexture.create_from_image(_image), "offset": -_anchor * _detail}


func _span(row: int, from: float, to: float, color: Color) -> void:
	var left := maxi(0, roundi(from))
	var right := mini(_image.get_width(), roundi(to))
	if right > left:
		_image.fill_rect(Rect2i(left, row, right - left, 1), color)
