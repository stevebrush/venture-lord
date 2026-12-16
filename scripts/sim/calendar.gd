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


static func text(days_since_start: int) -> String:
	var d := date(days_since_start)
	return "%d %s %d" % [d["day"], MONTHS[int(d["month"]) - 1], d["year"]]


static func season(days_since_start: int) -> String:
	var month: int = date(days_since_start)["month"]
	if month >= 3 and month <= 5:
		return "Spring"
	if month >= 6 and month <= 8:
		return "Summer"
	if month >= 9 and month <= 11:
		return "Autumn"
	return "Winter"
