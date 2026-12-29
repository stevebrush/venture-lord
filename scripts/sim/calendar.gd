extends RefCounted
## Turns a count of days since the landing into a date.

const B := preload("res://scripts/sim/balance.gd")

const MONTHS := [
	"January", "February", "March", "April", "May", "June", "July",
	"August", "September", "October", "November", "December",
]
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]


static func days_in_month(month: int, year: int) -> int:
	# England kept the Julian calendar, where every fourth year is a leap year.
	if month == 2 and year % 4 == 0:
		return 29
	return MONTH_DAYS[month - 1]


const SUNDAY := 0
const FIRST_WEEKDAY := 4  ## The first day of the game, 14 May 1607, was a Thursday.


## The day of the week, from SUNDAY to 6 for Saturday.
static func weekday(days_since_start: int) -> int:
	return (FIRST_WEEKDAY + days_since_start) % 7


## Returns {"day", "month", "year"}, with months counted from 1.
static func date(days_since_start: int) -> Dictionary:
	var day := B.START_DAY + days_since_start
	var month := B.START_MONTH
	var year := B.START_YEAR
	while day > days_in_month(month, year):
		day -= days_in_month(month, year)
		month += 1
		if month > 12:
			month = 1
			year += 1
	return {"day": day, "month": month, "year": year}


## Days from the landing to a (month, day) of some year, which is less than 0 before it.
static func day_of(year: int, when: Vector2i) -> int:
	var days := when.y - B.START_DAY
	for month in range(1, when.x):
		days += days_in_month(month, year)
	for month in range(1, B.START_MONTH):
		days -= days_in_month(month, B.START_YEAR)
	for each in range(B.START_YEAR, year):
		days += 366 if days_in_month(2, each) == 29 else 365
	for each in range(year, B.START_YEAR):
		days -= 366 if days_in_month(2, each) == 29 else 365
	return days


## Whether a day falls between two dates, each given as (month, day). Both count.
static func is_between(days_since_start: int, from: Vector2i, to: Vector2i) -> bool:
	var now := date(days_since_start)
	var today := Vector2i(now["month"], now["day"])
	return today >= from and today <= to


## The same for a season that may go on past the end of the year. The last day doesn't count.
static func is_in_season(days_since_start: int, from: Vector2i, until: Vector2i) -> bool:
	var now := date(days_since_start)
	var today := Vector2i(now["month"], now["day"])
	return today >= from and today < until if from < until else today >= from or today < until


static func is_on(days_since_start: int, when: Vector2i) -> bool:
	return is_between(days_since_start, when, when)


## Days until the next time this (month, day) comes round, or 0 if it is today.
static func days_until(days_since_start: int, when: Vector2i) -> int:
	var now := date(days_since_start)
	var month: int = now["month"]
	var year: int = now["year"]
	var left: int = when.y - now["day"]
	while month != when.x or left < 0:
		left += days_in_month(month, year)
		month += 1
		if month > 12:
			month = 1
			year += 1
	return left


## "15 June".
static func day_text(when: Vector2i) -> String:
	return "%d %s" % [when.y, MONTHS[when.x - 1]]


static func text(days_since_start: int) -> String:
	var d := date(days_since_start)
	return "%d %s %d" % [d["day"], MONTHS[int(d["month"]) - 1], d["year"]]


## "early December", "mid-December" or "late December".
static func about(days_since_start: int) -> String:
	var d := date(days_since_start)
	var part := "early " if d["day"] <= 10 else ("mid-" if d["day"] <= 20 else "late ")
	return part + MONTHS[int(d["month"]) - 1]


static func season(days_since_start: int) -> String:
	var month: int = date(days_since_start)["month"]
	if month >= 3 and month <= 5:
		return "Spring"
	if month >= 6 and month <= 8:
		return "Summer"
	if month >= 9 and month <= 11:
		return "Autumn"
	return "Winter"
