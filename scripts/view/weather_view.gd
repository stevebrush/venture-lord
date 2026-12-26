extends CanvasLayer
## Draws the weather over the map and under the panels: a darker sky before
## rain or snow, then what falls.

const Weather := preload("res://scripts/sim/weather.gd")

const DARKEST := Color(0.60, 0.67, 0.78)
const DARKEST_SNOW := Color(0.90, 0.92, 0.95)
const SNOW := Color(0.97, 0.98, 1.0, 0.85)
const FLAKES := 900
const RAIN := Color(0.82, 0.89, 0.97, 0.42)
const COMING := 0.45  ## How dark the sky gets while rain is on its way.
const FADE_SPEED := 0.9  ## Part of the way from clear to dark, per second.
const DROPS := 420
const SLANT := 0.2  ## How far drops drift sideways as they fall.

var _sky := 0.0  ## 0 is clear, 1 is as dark as it gets.
var _wet := 0.0  ## How much of the rain is showing.
var _time := 0.0
var _is_snow := false  ## Whether it was snow that fell last.
var _shade: ColorRect
var _rain: Control


func _ready() -> void:
	_shade = ColorRect.new()
	_shade.material = CanvasItemMaterial.new()
	_shade.material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_rain = Control.new()
	_rain.draw.connect(_draw_rain)
	for layer: Control in [_shade, _rain]:
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)


## The sky changes even while the game is paused. The drops hang in the air, like
## everything else.
func show_state(weather: Weather, is_snow: bool, delta: float, animation_delta: float) -> void:
	var dark := 1.0 if weather.raining else (COMING if weather.rain_coming() else 0.0)
	_sky = move_toward(_sky, dark, delta * FADE_SPEED)
	_wet = move_toward(_wet, float(weather.raining), delta * FADE_SPEED)
	_time += animation_delta
	_is_snow = is_snow or (_is_snow and not weather.raining)
	_shade.visible = _sky > 0.0
	_shade.color = Color.WHITE.lerp(DARKEST_SNOW if _is_snow else DARKEST, _sky)
	_rain.visible = _wet > 0.0
	if _rain.visible:
		_rain.queue_redraw()


func _draw_rain() -> void:
	if _is_snow:
		_draw_snow()
		return
	var screen := _rain.size
	var lines := PackedVector2Array()
	for i in int(DROPS * _wet):
		# Each drop keeps its own place, speed and length. Faster looks nearer.
		var chance := absi(hash(i * 7919))
		var near := (chance % 100) / 100.0
		var length := lerpf(9.0, 22.0, near)
		var fall := screen.y + length
		var y := fposmod((chance / 100) % 4096 + _time * lerpf(520.0, 900.0, near), fall)
		var x := (chance / 409600) % 4096 / 4096.0 * (screen.x + fall * SLANT) - y * SLANT
		lines.append(Vector2(x, y - length))
		lines.append(Vector2(x - length * SLANT, y))
	if not lines.is_empty():
		_rain.draw_multiline(lines, RAIN, 1.2)


## Flakes, blown along as they come down, and swinging a little.
func _draw_snow() -> void:
	const MARGIN := 40.0
	var screen := _rain.size + Vector2(MARGIN, MARGIN) * 2.0
	for size: float in [1.5, 2.3, 3.3]:  # Those of one size in one go.
		var spots := PackedVector2Array()
		for i in int(FLAKES * _wet * (0.5 if size > 2.0 else 1.0) / 2.0):
			var chance := absi(hash(i * 7919 + int(size * 10.0)))
			var pace := size * lerpf(24.0, 38.0, (chance % 97) / 97.0)
			var y := fposmod((chance / 100) % 4096 + _time * pace, screen.y)
			var x := (chance / 409600) % 4096 / 4096.0 * screen.x + _time * pace * 0.55 + sin(_time * 1.3 + chance % 628 * 0.01) * 7.0
			var at := Vector2(fposmod(x, screen.x), y) - Vector2(MARGIN, MARGIN)
			spots.append(at)
			spots.append(at + Vector2(size, 0))
		if not spots.is_empty():
			_rain.draw_multiline(spots, SNOW, size)
