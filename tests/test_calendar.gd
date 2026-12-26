extends "res://tests/test_case.gd"

const Calendar := preload("res://scripts/sim/calendar.gd")


func test_dates() -> void:
	check_eq(Calendar.text(0), "14 May 1607", "landing day")
	check_eq(Calendar.text(17), "31 May 1607", "last day of May")
	check_eq(Calendar.text(18), "1 June 1607", "first day of June")
	check_eq(Calendar.text(232), "1 January 1608", "new year")
	check_eq(Calendar.text(291), "29 February 1608", "leap day")
	check_eq(Calendar.text(292), "1 March 1608", "after the leap day")
	check_eq(Calendar.text(353), "1 May 1608", "a year on, nearly")


func test_seasons() -> void:
	check_eq(Calendar.season(0), "Spring", "May")
	check_eq(Calendar.season(18), "Summer", "June")
	check_eq(Calendar.season(110), "Autumn", "September")
	check_eq(Calendar.season(201), "Winter", "December")
