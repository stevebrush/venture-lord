extends VBoxContainer
## What London weighs, a line for each thing with how much it counts for or against. Used
## by the letter with each ship, and at the governor's desk for how things stand now.

const Standing := preload("res://scripts/sim/standing.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const Matter := Standing.Matter
const WORDS := {
	Standing.Standing.RECALLED: "Lost confidence", Standing.Standing.WARNED: "Ill content",
	Standing.Standing.DOUBTED: "Undecided", Standing.Standing.TRUSTED: "Trusting",
	Standing.Standing.FAVORED: "Delighted",
}

var _width: float
var _is_letter: bool  ## Whether it is London that is speaking.
var _shown := ""


func _init(width: float, is_letter := false) -> void:
	_width = width
	_is_letter = is_letter
	add_theme_constant_override("separation", 4)


## `matters` is as Standing.weigh() gives them. Only made again when something changes.
func show_matters(matters: Array) -> void:
	if str(matters) == _shown:
		return
	_shown = str(matters)
	Widgets.clear(self)
	for matter: Array in matters:
		var line := HBoxContainer.new()
		add_child(line)
		var text := Widgets.label(_in_words(matter[0], matter[1], matter[2]))
		text.custom_minimum_size.x = _width - 50.0
		line.add_child(text)
		var count := Widgets.label("%s%d" % ["+" if matter[1] > 0 else "−", absi(matter[1])])
		count.custom_minimum_size.x = 40.0
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		Widgets.tint(count, Widgets.LEAF if matter[1] > 0 else Widgets.WAX)
		line.add_child(count)


static func word_for(reputation: int) -> String:
	return WORDS[Standing.standing_at(reputation)]


## How a bar of it should be colored. See Widgets.fill_bar().
static func state_of(reputation: int) -> int:
	match Standing.standing_at(reputation):
		Standing.Standing.FAVORED, Standing.Standing.TRUSTED:
			return 0
		Standing.Standing.DOUBTED:
			return 1
	return 2


func _in_words(matter: int, change: int, number: int) -> String:
	var our := "our" if _is_letter else "their"
	match matter:
		Matter.MEMORY:
			if change > 0:
				return "Old faults weigh less with time"
			return "What pleased us last time, we now expect" if _is_letter else "What pleased them last time, they now expect"
		Matter.ORDERS_DONE:
			return "%d of %s orders carried out" % [number, our]
		Matter.ORDERS_MISSED:
			return "%d of %s orders not carried out" % [number, our]
		Matter.PROGRESS:
			return "The colony has got further since the last ship"
		Matter.NO_PROGRESS:
			return "Nothing new to show since the last ship"
		Matter.DEATHS:
			return "Nobody has died" if number == 0 else "%s dead" % Widgets.people(number)
		Matter.STORES:
			return "Food in store for %s" % Widgets.days(number)
		Matter.NEIGHBORS:
			return "Good friends with the people of the country" if change > 0 else "On bad terms with the people of the country"
		Matter.SPIRITS:
			return "The settlers are in good heart" if change > 0 else "The settlers are wretched"
		Matter.DIRT:
			return "The gold you sent home was dirt"
		Matter.LUMBER:
			return "The wood you sent home sold well"
		Matter.HURRIED:
			return "You sent Captain Newport home before his time"
		Matter.SEARCHED:
			return "Your own council wrote that they searched your house for food"
		Matter.CEDAR:
			return "%d loads of cedar, by the Phoenix" % number
		Matter.BONUS:
			return "%d loads of clapboard as well" % number
		Matter.BURNED:
			return "You burned the town of the people of the country"
		Matter.DESERTED:
			return "%s ran off to the people of the country" % Widgets.people(number)
	return "%s of corn brought in" % Widgets.barrels(number)
