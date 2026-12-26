extends RefCounted
## How long a day lasts at normal speed. Only the view knows: the sim counts in ticks. The dev panel can change it
## to try others out, for as long as the game runs, and it isn't saved.

const B := preload("res://scripts/sim/balance.gd")

static var seconds_per_day := B.SECONDS_PER_DAY
static var work_speed := 100  ## What a new game starts with. See Colony.work_speed, which is saved.


static func ticks_per_second() -> float:
	return B.TICKS_PER_DAY / seconds_per_day
