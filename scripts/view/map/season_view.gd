extends RefCounted
## The time of year as it shows on the land: leaves that turn, fall and come back, grass that
## fades, snow that lies and ice along the shore. The shaders of the ground, the trees and
## the buildings all read it from the same few numbers, set here (see shader_globals in
## project.godot).

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Winter := preload("res://scripts/sim/winter.gd")

## How the land looks on some days of the year, given as (month, day), and in between it is
## in between: how far the leaves have turned, how many have fallen, how faded the grass is
## and how fresh everything green is. The game opens on 14 May.
const YEAR := [
	[Vector2i(1, 1), 1.0, 1.0, 1.0, 0.0],
	[Vector2i(2, 20), 1.0, 1.0, 0.95, 0.0],
	[Vector2i(3, 12), 0.0, 1.0, 0.75, 0.5],
	[Vector2i(4, 8), 0.0, 0.45, 0.30, 0.9],
	[Vector2i(4, 28), 0.0, 0.0, 0.0, 0.35],
	[Vector2i(6, 1), 0.0, 0.0, 0.0, 0.0],
	[Vector2i(7, 20), 0.0, 0.0, 0.08, 0.0],
	[Vector2i(9, 1), 0.0, 0.0, 0.35, 0.0],
	[Vector2i(9, 25), 0.08, 0.0, 0.35, 0.0],
	[Vector2i(10, 22), 0.85, 0.05, 0.45, 0.0],
	[Vector2i(11, 8), 1.0, 0.35, 0.62, 0.0],
	[Vector2i(12, 1), 1.0, 0.95, 0.88, 0.0],
	[Vector2i(12, 31), 1.0, 1.0, 1.0, 0.0],
]
const NAMES: Array[StringName] = [&"season_turned", &"season_fallen", &"season_faded", &"season_fresh"]
const FREEZES := 0.35  ## How much of the way ice comes or goes in a second.

var snow := 0.0  ## How much of the ground it covers.
var faded := 0.0
var _ice := -1.0


func show_state(sim: Colony, delta: float) -> void:
	var look := at(sim.day())
	faded = look[2]
	snow = sqrt(sim.weather.snow / float(B.SNOW_DEEP))
	var frozen := float(Winter.is_frost(sim))
	_ice = frozen if _ice < 0.0 else move_toward(_ice, frozen, delta * FREEZES)
	for i in NAMES.size():
		RenderingServer.global_shader_parameter_set(NAMES[i], look[i])
	RenderingServer.global_shader_parameter_set(&"season_snow", snow)
	RenderingServer.global_shader_parameter_set(&"season_ice", _ice)


## The four numbers of YEAR for a day.
static func at(day: int) -> Array[float]:
	var date := Calendar.date(day)
	var now := _of_year(Vector2i(date["month"], date["day"]))
	var look: Array[float] = []
	for i in YEAR.size() - 1:
		var from := _of_year(YEAR[i][0])
		var to := _of_year(YEAR[i + 1][0])
		if now >= from and now <= to:
			for j in NAMES.size():
				look.append(lerpf(YEAR[i][j + 1], YEAR[i + 1][j + 1], (now - from) / float(to - from)))
			break
	return look


static func _of_year(date: Vector2i) -> int:
	var days := date.y
	for month in date.x - 1:
		days += Calendar.MONTH_DAYS[month]
	return mini(days, 365)
