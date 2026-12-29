extends RefCounted
## Names for invented settlers: names in use in England around 1600.

## First names with how often each should come up. A handful of names really did
## cover most men of the time.
const FIRST := {
	"John": 16, "Thomas": 14, "William": 14, "Richard": 9, "Robert": 8,
	"Edward": 5, "Henry": 5, "George": 5, "James": 4, "Nicholas": 4,
	"Francis": 4, "Anthony": 3, "Christopher": 3, "Ralph": 3, "Roger": 3,
	"Walter": 2, "Hugh": 2, "Humphrey": 2, "Edmund": 2, "Matthew": 2,
	"Stephen": 2, "Peter": 2, "Andrew": 2, "Lawrence": 2, "Simon": 2,
	"Philip": 1, "Giles": 1, "Gilbert": 1, "Ambrose": 1, "Gabriel": 1,
	"Samuel": 1, "Nathaniel": 1, "Rowland": 1, "Miles": 1, "Leonard": 1,
	"Martin": 1, "Bartholomew": 1, "Cuthbert": 1, "Barnaby": 1, "Tobias": 1,
	"Jeremy": 1, "Josias": 1, "Marmaduke": 1, "Valentine": 1,
}
const WOMEN: Array[String] = [
	"Elizabeth", "Anne", "Joan", "Margaret", "Alice", "Mary", "Agnes", "Katherine", "Jane", "Dorothy",
	"Isabel", "Ellen", "Susan", "Frances", "Bridget", "Temperance", "Cicely", "Martha",
]
const LAST: Array[String] = [
	"Adams", "Allen", "Andrews", "Archer", "Atkinson", "Baker", "Barlow",
	"Barnes", "Bennett", "Bishop", "Brooke", "Browne", "Burton", "Butler",
	"Carter", "Clarke", "Coles", "Collins", "Cooke", "Cooper", "Cox", "Davies",
	"Dawson", "Dixon", "Edwards", "Ellis", "Evans", "Fisher", "Fletcher",
	"Foster", "Fowler", "Gardiner", "Garrett", "Gibson", "Goodwin", "Gray",
	"Greene", "Hall", "Harding", "Harris", "Hart", "Hawkins", "Hayward",
	"Holland", "Holmes", "Hopkins", "Howe", "Hughes", "Hunt", "Jackson",
	"Jenkins", "Johnson", "Jones", "Kemp", "Knight", "Lambert", "Lawson",
	"Lewis", "Long", "Marshall", "Mason", "Mills", "Moore", "Morris", "Newman",
	"Norton", "Osborne", "Page", "Palmer", "Parker", "Payne", "Pearce",
	"Perkins", "Phillips", "Poole", "Potter", "Powell", "Price", "Reynolds",
	"Rogers", "Russell", "Saunders", "Shaw", "Shepherd", "Skinner", "Smith",
	"Spencer", "Stevens", "Stone", "Symonds", "Taylor", "Thompson", "Tucker",
	"Turner", "Walker", "Waller", "Ward", "Warren", "Watson", "Webb", "Wells",
	"Wheeler", "White", "Whitlock", "Wilkinson", "Williams", "Wilson", "Wood",
	"Wright", "Yates", "Young",
]
## Too famous for an invented colony.
const AVOID: Array[String] = ["John Smith"]


## This many names, all different.
static func pick(rng: RandomNumberGenerator, count: int, taken: Array[String] = []) -> Array[String]:
	var total := 0
	for weight: int in FIRST.values():
		total += weight
	var names: Array[String] = []
	while names.size() < count:
		var roll := rng.randi_range(1, total)
		var first := ""
		for name: String in FIRST:
			roll -= FIRST[name]
			if roll <= 0:
				first = name
				break
		var full := "%s %s" % [first, LAST[rng.randi_range(0, LAST.size() - 1)]]
		if not names.has(full) and not AVOID.has(full) and not taken.has(full):
			names.append(full)
	return names


## One for a woman who comes by herself.
static func of_a_woman(rng: RandomNumberGenerator, taken: Array[String]) -> String:
	while true:
		var full := "%s %s" % [WOMEN[rng.randi_range(0, WOMEN.size() - 1)], LAST[rng.randi_range(0, LAST.size() - 1)]]
		if not taken.has(full):
			return full
	return ""


## One for a child, with the father's last name, that nobody has yet.
static func of_a_child(rng: RandomNumberGenerator, father: String, is_girl: bool, taken: Array[String]) -> String:
	var last := father.get_slice(" ", 1)
	var firsts: Array = WOMEN if is_girl else FIRST.keys()
	var from := rng.randi_range(0, firsts.size() - 1)
	for i in firsts.size():
		var full := "%s %s" % [firsts[(from + i) % firsts.size()], last]
		if not taken.has(full) and not AVOID.has(full):
			return full
	return "%s %s" % [firsts[from], last]


## A name for the wife of someone with this one.
static func wife_of(rng: RandomNumberGenerator, husband: String, taken: Array[String]) -> String:
	var last := husband.get_slice(" ", 1)
	var from := rng.randi_range(0, WOMEN.size() - 1)
	for i in WOMEN.size():
		var full := "%s %s" % [WOMEN[(from + i) % WOMEN.size()], last]
		if not taken.has(full):
			return full
	return "%s %s" % [WOMEN[from], last]
