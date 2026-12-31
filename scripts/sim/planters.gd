extends RefCounted
## The people who really came to Jamestown in the first year, as far as their names are known,
## with their trades. The rest, whom the lists leave out as "divers others", get made-up names.
##
## Those of 1607 are from John Smith's Generall Historie (1624) and the Park Service's list,
## which adds a few from the Proceedings of 1612. Left out are Edward Maria Wingfield, the first
## president, as the player has his place; Edward Brookes, who died on the way; and the second
## of two Anthony Gosnolds. The spelling is the usual one now, or else one of the lists'.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Settler := preload("res://scripts/sim/settler.gd")

## Those of each trade, the same list for everyone who came together. "" is for those whose
## trade nobody wrote down.
const LANDED := {
	"captain": ["Bartholomew Gosnold", "John Smith", "John Ratcliffe", "John Martin", "George Kendall", "Gabriel Archer"],
	"gentleman": [
		"George Percy", "Henry Adling", "Jeremy Alicock", "Benjamin Best", "Robert Beheathland", "John Brookes",
		"Edward Browne", "William Brewster", "Eustace Clovill", "Roger Cooke", "Richard Crofts", "Richard Dixon",
		"Robert Fenton", "George Flower", "Robert Ford", "Richard Frith", "Stephen Galthrope", "Anthony Gosnold",
		"Thomas Gower", "Edward Harrington", "Nicholas Houlgrave", "Ellis Kingston", "John Martin Junior",
		"George Martin", "Francis Midwinter", "Edward Morish", "Thomas Mouton", "Robert Penington", "Drue Pickhouse",
		"Nathaniel Powell", "John Robinson", "Thomas Sands", "John Short", "Richard Simons", "William Smethes",
		"Francis Snarsbrough", "John Stevenson", "William Tankard", "Kellam Throgmorton", "John Waller",
		"George Walker", "Thomas Webbe",
	],
	"merchant": ["Thomas Studley"],
	"carpenter": ["William Laxton", "Edward Pising", "Thomas Emry", "Robert Small", "John Capper"],
	"bricklayer": ["William Garrett", "John Herd"],
	"mason": ["Edward Brinto"],
	"blacksmith": ["James Read"],
	"surgeon": ["William Wilkinson", "Thomas Wotton"],
	"barber": ["Thomas Cowper"],
	"tailor": ["William Love"],
	"drummer": ["Nicholas Scot"],
	"sergeant": ["Thomas Jacob"],
	"soldier": ["Anas Todkill"],
	"fisherman": ["Jonas Profit"],
	"sailor": ["Matthew Morton"],
	"boy": ["Samuel Collier", "Nathaniel Peacock", "James Brumfield", "Richard Mutton"],
	"laborer": [
		"John Laydon", "George Cassen", "Thomas Cassen", "William Cassen", "John Dods", "Old Edward", "George Golding",
		"William Johnson", "Thomas Mounslie", "William Rodes", "Edward Short", "Henry Tavin", "William Unger", "William White",
	],
	"": ["John Asbie"],
}
## The first supply is one list, in Smith and since, and doesn't say who came with Newport in
## January 1608 and who in the Phoenix that April. Those who looked for gold came with him.
## Otherwise it is the game that parts them. A second William Johnson, a refiner, is left out.
const FIRST_SUPPLY := {
	"councillor": ["Matthew Scrivener"],
	"gentleman": [
		"Michael Phettiplace", "William Phettiplace", "Robert Barnes", "William Cantrell", "Robert Cutler", "George Forest",
		"John Harper", "Timothy Leeds", "Ralph Morton", "John Nichols", "Peter Pory", "Richard Pots", "George Pretty",
		"John Taverner", "Richard Worley", "Edward Gurganay",
	],
	"refiner": ["Richard Belfield", "William Dawson", "Abraham Ransack"],
	"jeweler": ["Daniel Stalling"],
	"blacksmith": ["Richard Dole"],
	"apothecary": ["Thomas Field"],
	"gunner": ["Peter Keffer"],
	"cooper": ["John Lewis"],
	"tailor": ["Thomas Hope", "John Powell", "William Beckwith"],
	"perfumer": ["Robert Alberton"],
	"boy": ["Thomas Savage"],
	"laborer": [
		"Francis Perkins", "William Bentley", "John Booth", "Richard Brislow", "Raymond Goodyson", "Richard Gradon",
		"William May", "Rowland Nelstrop", "Richard Savage", "William Simons",
	],
	"": ["James Burne", "Francisco Maguel"],
}
const PHOENIX := {
	"doctor": ["Walter Russell"],
	"gentleman": [
		"Jeffrey Abbot", "William Bayley", "Nathaniel Causey", "Thomas Coe", "William Grevill", "George Hill",
		"Richard Killingbeck", "Richard Molineux", "Richard Prodger", "Michael Sicklemore", "Richard Wyffin",
	],
	"surgeon": ["Post Gittnat"],
	"apothecary": ["John Harford"],
	"pipe maker": ["Robert Cotton"],
	"tailor": ["Laurence Towtales", "William Ward", "William Young"],
	"laborer": [
		"William Burket", "Richard Miller", "William Pierce", "John Speareman", "William Spence", "Nicholas Ven", "Bishop Wyles",
	],
	"": ["Richard Fetherstone", "Christopher Rodes", "James Watkins"],
}
const SHIPS: Array[Dictionary] = [FIRST_SUPPLY, PHOENIX]  ## In the order they come. See voyages.gd.

## Those who offer to stay off a ship where people choose their own work (see cards.gd), by what they do, with the
## first ship they can come off. Thomas Savage was left with Powhatan as a boy, to learn the language.
const ON_CARDS := {"interpreter": ["Thomas Savage", 1], "gunner": ["Peter Keffer", 1], "surgeon": ["Post Gittnat", 2]}

## The trades that make someone good at something here. Laborers fell trees, if any are to be
## good at that. Nobody else gets one of these skills with a real name.
const SKILLS := {
	"carpenter": B.Skill.CARPENTER, "bricklayer": B.Skill.CARPENTER, "mason": B.Skill.CARPENTER,
	"cooper": B.Skill.COOPER, "laborer": B.Skill.WOODSMAN,
}
const FIRST_SINGLE := "Anne Burras"  ## Mistress Forrest's maid, who married John Laydon.
const OUTDOORS := "laborer"
const IDLE_HANDS := "gentleman"  ## Who never held an axe, and are the last sent to hard labor.


## Those the next ship brings, if this many have come.
static func aboard(landed: int) -> Dictionary:
	return SHIPS[landed] if landed < SHIPS.size() else {}


## Who it really was that did this at Jamestown, or "".
static func who_is(sim: Colony, trade: String) -> String:
	if not sim.ship.is_real or not ON_CARDS.has(trade) or sim.ship.landings.size() < int(ON_CARDS[trade][1]):
		return ""
	var name: String = ON_CARDS[trade][0]
	var is_here := sim.settlers.any(func(each: Settler) -> bool: return each.name == name) or sim.dead.any(func(who: Dictionary) -> bool: return who["name"] == name)
	return "" if is_here else name


## The same list, without those who are to offer to stay.
static func without_cards(list: Dictionary) -> Dictionary:
	var left := {}
	var those := ON_CARDS.values().map(func(each: Array) -> String: return each[0])
	for trade: String in list:
		left[trade] = list[trade].filter(func(name: String) -> bool: return not those.has(name))
	return left


## Every name here, which nobody with a made-up one may have.
static func names() -> Array[String]:
	var all: Array[String] = []
	for list: Dictionary in [LANDED] + SHIPS:
		for trade: String in list:
			all.append_array(list[trade])
	return all


## Gives real names and trades to people who have just come, by what they are good at already,
## so that it changes nothing else. The proud ones are gentlemen as far as they go. Whoever is
## left over keeps the name they have.
static func name_them(group: Array[Settler], list: Dictionary) -> void:
	var order: Array[Settler] = group.filter(func(each: Settler) -> bool: return each.demeanor == B.Demeanor.PROUD)
	order.append_array(group.filter(func(each: Settler) -> bool: return each.demeanor != B.Demeanor.PROUD))
	var waiting := []
	for trade: String in list:
		for name: String in list[trade]:
			waiting.append([name, trade])
	for skilled: bool in [true, false]:
		for settler in order:
			if (settler.skill != B.Skill.NONE) != skilled:
				continue
			for each: Array in waiting:
				var skill: B.Skill = SKILLS.get(each[1], B.Skill.NONE)
				if skill == settler.skill or (not skilled and each[1] == OUTDOORS):
					settler.name = each[0]
					settler.trade = each[1]
					waiting.erase(each)
					break
