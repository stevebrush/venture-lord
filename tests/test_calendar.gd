extends "res://tests/test_case.gd"

const Calendar := preload("res://scripts/sim/calendar.gd")


func test_dates() -> void:
	check_eq(Calendar.text(0), "1 May 1607", "landing day")
	check_eq(Calendar.text(30), "31 May 1607", "last day of May")
	check_eq(Calendar.text(31), "1 June 1607", "first day of June")
	check_eq(Calendar.text(245), "1 January 1608", "new year")
	check_eq(Calendar.text(304), "29 February 1608", "leap day")
	check_eq(Calendar.text(305), "1 March 1608", "after the leap day")
	check_eq(Calendar.text(366), "1 May 1608", "one year on")


func test_seasons() -> void:
	check_eq(Calendar.season(0), "Spring", "May")
	check_eq(Calendar.season(31), "Summer", "June")
	check_eq(Calendar.season(123), "Autumn", "September")
	check_eq(Calendar.season(214), "Winter", "December")
