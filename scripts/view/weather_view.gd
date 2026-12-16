extends CanvasLayer
## Draws the weather over the map and under the panels: a darker sky before
## rain, then the rain itself.

const Weather := preload("res://scripts/sim/weather.gd")

const DARKEST := Color(0.60, 0.67, 0.78)
const RAIN := Color(0.82, 0.89, 0.97, 0.42)
const COMING := 0.45  ## How dark the sky gets while rain is on its way.
const FADE_SPEED := 0.9  ## Part of the way from clear to dark, per second.
const DROPS := 420
const SLANT := 0.2  ## How far drops drift sideways as they fall.

var _sky := 0.0  ## 0 is clear, 1 is as dark as it gets.
var _wet := 0.0  ## How much of the rain is showing.
var _time := 0.0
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
func show_state(weather: Weather, delta: float, animation_delta: float) -> void:
	var dark := 1.0 if weather.raining else (COMING if weather.rain_coming() else 0.0)
	_sky = move_toward(_sky, dark, delta * FADE_SPEED)
	_wet = move_toward(_wet, float(weather.raining), delta * FADE_SPEED)
	_time += animation_delta
	_shade.visible = _sky > 0.0
	_shade.color = Color.WHITE.lerp(DARKEST, _sky)
	_rain.visible = _wet > 0.0
	if _rain.visible:
		_rain.queue_redraw()


func _draw_rain() -> void:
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
