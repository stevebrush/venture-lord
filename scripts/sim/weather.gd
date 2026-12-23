extends RefCounted
## The weather: dry spells broken by rain, or by snow in the depth of winter. Building goes slower in the rain.

const B := preload("res://scripts/sim/balance.gd")

## Keeps the weather as it is, for testing.
enum Hold { NONE, DRY, RAIN, FROST }

var raining := false
var ticks_left := 0  ## Until the weather changes, unless it is being held.
var hold := Hold.NONE
var snow := 0  ## How deep it lies, up to Balance.SNOW_DEEP. See winter.gd.
## Percent of the usual rain that falls here: dry spells last longer where it is less.
var rainfall := 100


func setup(rng: RandomNumberGenerator) -> void:
	_start(false, rng)


func tick(rng: RandomNumberGenerator) -> void:
	if hold != Hold.NONE:
		return
	ticks_left -= 1
	if ticks_left <= 0:
		_start(not raining, rng)


## Whether the sky is warning of rain.
func rain_coming() -> bool:
	return not raining and hold == Hold.NONE and ticks_left <= B.RAIN_WARNING


## Letting go of the weather starts a fresh spell of whatever it is now.
func set_hold(wanted: Hold, rng: RandomNumberGenerator) -> void:
	hold = wanted
	match wanted:
		Hold.NONE:
			_start(raining, rng)
		Hold.DRY:
			raining = false
		Hold.RAIN, Hold.FROST:  # What falls in a frost is snow.
			raining = true


## Clears up now, with rain to come once the sky has given its warning.
func bring_rain() -> void:
	hold = Hold.NONE
	raining = false
	ticks_left = B.RAIN_WARNING


func _start(rain: bool, rng: RandomNumberGenerator) -> void:
	raining = rain
	var days := B.RAIN_DAYS if rain else B.DRY_DAYS
	ticks_left = rng.randi_range(days.x * B.TICKS_PER_DAY, days.y * B.TICKS_PER_DAY)
	if not rain:
		ticks_left = ticks_left * 100 / rainfall


func to_dict() -> Dictionary:
	return {"raining": raining, "ticks_left": ticks_left, "hold": hold, "rainfall": rainfall, "snow": snow}


func from_dict(data: Dictionary) -> void:
	raining = data["raining"]
	ticks_left = int(data["ticks_left"])
	hold = int(data["hold"]) as Hold
	rainfall = int(data["rainfall"])
	snow = int(data["snow"])
