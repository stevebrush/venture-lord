extends RefCounted
## The news in words: what the bar at the foot of the screen says as it happens, and the desk afterwards.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Crime := preload("res://scripts/sim/crime.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Food := preload("res://scripts/sim/food.gd")
const Research := preload("res://scripts/sim/research.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Story := preload("res://scripts/sim/story.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

## What the foot of the screen says where people choose their own work: only what has just happened, that the player should do something
## about, and that no sign on the map says already. Everything else is only on the desk's Messages page. With each is how many days
## must pass before the same thing is said again. See "Telling the player" in CLAUDE.md.
const MESSAGES := {
	"raid": 0,  ## They are here.
	"peace_over": 0,  ## Pay for more of it.
	"well_bad": 0,  ## Dig another.
	"staff_unpaid": 0, "staff_lost": 0,  ## Hire someone.
	"theft": 20, "vandals": 20,  ## Hire a watchman, or another.
	"sick": 20,  ## Something new makes people sick, and can be put right.
	"hard_frost": 0,  ## Only if anyone is without a roof or a fire.
	"fished_out": 0, "hunted_out": 0,  ## Move them.
	"catch_bad": 60,  ## A smokehouse, or fewer people fishing.
	"can_build": 0,  ## A new building, where no window says so.
	"far_smoke": 0,  ## Somewhere new to go.
}


## News from the fields, and whether it is bad.
const FIELD_NEWS := {
	"plant": false, "plant_soon": true, "plant_late": true, "ripe": false, "harvest": false,
	"sow": false, "sow_missed": true, "frost_soon": true, "frost": true,
}


## What a thief who was caught had to say.
const WHY_STOLEN := {
	Crime.Why.NEED: " Hunger and misery drove them to it.", Crime.Why.DRINK: " They were drunk.",
	Crime.Why.IDLE: " They have had no work for days.", Crime.Why.CHANCE: " They thought nobody was looking.",
}


## Each thing told, in order: its "text", the "day", whether it is "bad", and the "item" itself. Those who died of one thing on one day are told of together.
static func of(sim: Colony, items: Array[Dictionary]) -> Array[Dictionary]:
	var told: Array[Dictionary] = []
	var died: Dictionary[String, Dictionary] = {}  ## By the day, and what of.
	for item in items:
		var on := int(item.get("day", 0))
		if item["kind"] == "death":
			var key := "%d %s" % [on, item["of"]]
			if died.has(key):
				died[key]["more"] += 1
				died[key]["text"] = "%s and %d more have died of %s." % [died[key]["item"]["name"], died[key]["more"], item["of"]]
			else:
				died[key] = {"text": "%s has died of %s." % [item["name"], item["of"]], "day": on, "bad": true, "item": item, "more": 0}
				told.append(died[key])
			continue
		var bad := [false]
		for line in _lines(sim, item, bad):
			told.append({"text": line, "day": on, "bad": bad[0], "item": item})
	return told


## Whether to say something at the foot of the screen, given the day that each kind was last said.
static func is_message(sim: Colony, item: Dictionary, said_on: Dictionary[String, int]) -> bool:
	var kind: String = item["kind"]
	if not sim.picks_work:
		return true
	if not MESSAGES.has(kind) or kind == "hard_frost" and item["exposed"] == 0 or kind == "sick" and int(item["of"]) == Settler.Cause.CHANCE:
		return false
	return not said_on.has(kind) or MESSAGES[kind] == 0 or sim.day() - said_on[kind] >= MESSAGES[kind]


## Whether there is still something to show the player.
static func can_show(sim: Colony, entry: Dictionary) -> bool:
	var item: Dictionary = entry["item"]
	if item["kind"] == "raid":
		return sim.war.battle != null
	if item["kind"] in ["far_smoke", "can_build"] or item.has("x"):
		return true
	return item.has("id") and sim.building_by_id(item["id"]) != null or item.has("who") and sim.settler_by_id(item["who"]) != null


## `is_bad` has one thing in it, for whether it is.
static func _lines(sim: Colony, item: Dictionary, is_bad: Array) -> Array[String]:
	var lines: Array[String] = []
	var bad := false
	if item["kind"] == "sick":
		lines.append("%s has fallen sick from %s. The sick get little done." % [item["name"], Widgets.CAUSES[item["of"]]])
		bad = true
	elif item["kind"] == "sniped":
		lines.append(WarWords.sniped(item))
		bad = true
	elif item["kind"] == "raid":
		lines.append(WarWords.raid(sim))
		bad = true
	elif item["kind"] == "raided":
		lines.append(WarWords.raided(sim, item["result"]))
		bad = true
	elif item["kind"] == "peace":
		lines.append("There is peace again with the %s." % item["name"])
	elif item["kind"] == "peace_over":
		lines.append("The peace that you paid the %s for has run out." % item["name"])
	elif item["kind"] == "word_kept":
		lines.append(WarWords.word_kept(item))
	elif item["kind"] == "town_rebuilt":
		lines.append("There is smoke again where the town of the %s was. They have built it up." % item["name"])
	elif item["kind"] == "boat":
		lines.append("The shallop is put together, and lies by the landing place. It can go along the shore, or up a river.")
	elif item["kind"] == "theft":
		lines.append("A barrel of food has gone from the %s. Nobody saw who took it." % item["store"].to_lower())
		bad = true
	elif item["kind"] == "vandals":
		lines.append("Somebody has smashed up the %s in the night. Nobody saw who." % item["name"].to_lower())
		bad = true
	elif item["kind"] == "caught":
		lines.append("The watch caught %s %s the %s, and had them whipped.%s" % [item["name"], "smashing up" if item.get("smashed", false) else "stealing from", item["store"].to_lower(), WHY_STOLEN.get(int(item.get("why", -1)), "")])
	elif item["kind"] == "deserted":
		var took: String = {B.Good.AXE: ", taking an axe", B.Good.MUSKET: ", taking a fowling piece", B.Good.HOOKS: ", taking fish hooks"}.get(item["took"], "")
		lines.append("%s has run off to the %s%s. They will hear how things are with us." % [item["name"], item["to"], took])
		bad = true
	elif item["kind"] == "fished_out":
		lines.append("The fish at the %s are gone, and its people are idle. They will come back in time." % item["name"].to_lower())
		bad = true
	elif item["kind"] == "hard_frost":
		lines.append("A hard frost has set in, with snow.")
		if item["exposed"] > 0:
			lines[-1] += " %s with no roof or no fire tonight." % ("One person is" if item["exposed"] == 1 else "%d people are" % item["exposed"])
			bad = true
	elif item["kind"] == "fish_found":
		lines.append("There are fish in the water out there. A new fishing spot is on the map." if item["count"] == 1 else "There are fish in the water out there. %d new fishing spots are on the map." % item["count"])
	elif item["kind"] == "run_begins":
		lines.append([
			"A few sturgeon have come in this year, not many.", "The river is full of sturgeon." if not sim.picks_work else "The sturgeon are running.",
			"The water is alive with sturgeon, more than anyone has ever seen.",
		][item["size"]])
	elif item["kind"] == "run_ends":
		lines.append("The sturgeon have gone. Your fishers are back to their usual catch.")
	elif item["kind"] == "fish_leave":
		lines.append("The fish have gone, and your fishers are idle.")
		bad = true
	elif item["kind"] == "fish_return":
		lines.append("The fish are back. Your seine landings can be worked again.")
	elif item["kind"] == "fowl_come":
		lines.append([
			"A few geese and ducks have come down on the marshes and creeks. There are not many this year.",
			"Geese and ducks have come down on the marshes and creeks, thousands of them.",
			"Geese and ducks darken the sky, and cover every marsh and creek. Nobody has seen so many.",
		][item["size"]])
	elif item["kind"] == "short_handed":
		lines.append("The %s has %s, and nobody idle will take the places of the dead." % [String(item["name"]).to_lower(), "nobody left" if item["left"] == 0 else "only %d of its %d people left" % [item["left"], item["of"]]])
		bad = true
	elif item["kind"] == "graves_full":
		lines.append("The graveyard is full. Its crew are idle.")
	elif item["kind"] == "fowl_leave":
		lines.append("The geese are flying north, and the marshes are quiet.")
	elif item["kind"] == "catch_bad":
		lines.append("More fish and venison is coming in than your cooks can use, and it is going bad. %s" % ("The smokehouse can't keep up." if item["has_smokehouse"] else ("A smokehouse would keep it." if Research.is_known(sim, Defs.SMOKEHOUSE) else "")))
		bad = true
	elif item["kind"] == "rats":
		lines.append("The %s is infested with rats. They eat %s.%s" % [item["name"].to_lower(), Widgets.weekly(item["weekly"]), " Only another storehouse, to share the food with, will thin them out." if sim.picks_work else ""])
		bad = true
	elif item["kind"] == "hunted_out":
		lines.append("There are no deer left near the %s, and its hunters are idle." % item["name"].to_lower())
		bad = true
	elif item["kind"] == "saw_dead":
		lines.append("The %s saw your dead lying unburied, and think you the weaker for it." % item["name"])
		bad = true
	elif item["kind"] == "going_round":
		var where := "camped by the %s" if item["is_out"] else "in the %s"
		lines.append("%s has caught it from the sick %s. It is going round." % [item["name"], where % item["home"].to_lower()])
		bad = true
	elif item["kind"] == "set_upon":
		lines.append("The party on its way to explore was set upon, and %s died." % ("someone" if item["lost"] == 1 else "%d people" % item["lost"]))
		bad = true
	elif item["kind"] == "told":
		var places: Array[String] = []
		if item["fields"] > 0:
			places.append("black earth for corn in %s" % ("1 place" if item["fields"] == 1 else "%d places" % item["fields"]))
		if item["greens"] > 0:
			places.append("a green hollow, where a well is always sweet" if item["greens"] == 1 else "%d green hollows, where a well is always sweet" % item["greens"])
		lines.append("The %s have told you of %s. Look for the signs on the map." % [sim.neighbors.people()["name"], " and ".join(places)])
	elif item["kind"] == "food_bad":
		lines.append("Food has begun to go bad at the %s. People throw out what they find." % String(item["at"]).to_lower())
		bad = true
	elif item["kind"] == "well":
		lines.append("The well is dug. %s" % ("The water is cold and clear." if item["sweet"] or sim.picks_work else "The water is good enough."))
		if item["is_first"] and sim.picks_work and Cards.has(sim, Cards.Card.BAKER):
			lines.append("A cook fire within %d feet of a well can be made into a kitchen." % (B.WELL_SERVES * B.FEET))
		elif item["is_first"] and not sim.picks_work and Research.is_known(sim, Defs.KITCHEN):
			lines.append("You can build a kitchen near it now.")
	elif item["kind"] == "traded":
		var bought: Array[String] = []
		if item["seed"] > 0:
			bought.append(("seed for %d fields of corn, and %d of beans and squash" % [item["seed"], item["seed"]]) if sim.picks_work else "%s of seed corn" % Widgets.barrels(item["seed"]))
		if item["food"] > 0:
			bought.append("%s of corn" % Widgets.barrels(item["food"]))
		lines.append("%s from the %s." % [Widgets.sentence(" and ".join(bought)), sim.neighbors.people()["name"]])
	elif item["kind"] == "armed_men":
		lines.append("Men are coming out of the woods, a hundred of them, and every one has a bow.")
		bad = true
	elif item["kind"] == "far_smoke":
		lines.append("There is smoke far up the %s. A party could go to see whose it is." % (sim.map.river_name if Exploring.knows_river(sim) else "smaller river"))
	elif item["kind"] == "copper_falls":
		lines.append("The sailors are trading copper with the %s as they please. Yours will buy less." % sim.neighbors.people()["name"])
		bad = true
	elif item["kind"] == "hog_gone":
		lines.append("%s %s" % ["Somebody has killed a hog in the night, and eaten it." if item["why"] == "stolen" else "A hog has wandered off into the woods, as there is no pen.", "That was the last." if item["left"] == 0 else "%d left." % item["left"]])
		bad = true
	elif item["kind"] == "hogs_done":
		lines.append("The hogs have come home. %s as good as dark earth now." % ("The field they were in is" if item["is_field"] else "The ground they were on is"))
	elif item["kind"] == "wedding":
		lines.append("%s and %s were married in the chapel this morning." % [item["wife"], item["husband"]])
	elif item["kind"] == "birth":
		lines.append("A %s is born! %s and his wife have named %s %s." % ["girl" if item["is_girl"] else "boy", item["father"], "her" if item["is_girl"] else "him", String(item["name"]).get_slice(" ", 0)])
	elif item["kind"] == "grown":
		lines.append("%s has grown up on a homestead, and comes to work in the town." % item["name"])
	elif item["kind"] == "homestead_sends":
		lines.append("Your homesteads have sent in %s of corn that they had left over." % Widgets.barrels(item["count"]))
	elif item["kind"] == "homestead_burned":
		lines.append("The %s has burned to the ground. Its couple will build it again." % item["name"].to_lower())
		bad = true
	elif item["kind"] == "homestead_left":
		lines.append("%s is alone now, and has left the %s for the town." % [item["name"], item["place"].to_lower()])
		bad = true
	elif item["kind"] == "sailors_had":
		lines.append("The sailors have had %s more from your people, for %s of food." % ["a tool" if item["tools"] == 1 else "%d tools" % item["tools"], Widgets.barrels(item["food"])])
		bad = true
	elif item["kind"] == "river_fresh":
		lines.append("The river tastes sweet again.")
	elif item["kind"] == "river_salt":
		lines.append("The river is starting to taste of salt.")
		bad = true
	elif item["kind"] == "can_build":
		var names: Array = item["kinds"].map(func(kind: String) -> String: return String(Defs.DEFS[kind]["name"]).to_lower())
		lines.append("New to build: %s." % ", ".join(names))
	elif item["kind"] == "unlocked":
		lines.append("You have seed corn. Now you can dig corn fields and plant it.")
	elif item["kind"] == "families":
		lines.append("The first families are here. A woman with no other work keeps the house she lives in, and those in it are the healthier for it.")
	elif FIELD_NEWS.has(item["kind"]):
		lines.append(_of_fields(item, sim.picks_work))
		bad = bad or FIELD_NEWS[item["kind"]]
	elif item["kind"] == "ship_due":
		lines.append("There is talk of a ship. It might come %s." % Widgets.between(item["from"], item["to"]))
	elif item["kind"] == "sail":
		lines.append("A sail! A ship from England is coming in.")
	elif item["kind"] == "ship_full":
		lines.append("The ship's hold is full, and her sailors will live on their own stores." if Story.is_told(sim) else "The ship's hold is full, and she will sail for home.")
	elif item["kind"] == "burned":
		var gone := (("The fire is out. Carpenters will have to fix %s" if Repairs.breaks_down(sim) else "The fire is out. You will have to rebuild %s") if item["can_be_fixed"] else "The fire has burned itself out. It took %s") % ("1 building" if item["lost"] == 1 else "%d buildings" % item["lost"])
		if item["food"] > 0:
			gone += ", with %s of food" % Widgets.barrels(item["food"])
		if item["tools"] > 0:
			gone += " and %s" % ("a tool" if item["tools"] == 1 else "%d tools" % item["tools"])
		lines.append(gone + ".")
		if item["pulled"] > 0:
			lines[-1] += " %s pulled down in its way." % ("1 was" if item["pulled"] == 1 else "%d were" % item["pulled"])
		if item["homeless"] > 0:
			lines[-1] += " %s lost the roof over them." % Widgets.sentence(Widgets.people(item["homeless"])).trim_suffix(".")
		bad = true
	elif item["kind"] == "sailors_built":
		lines.append("Newport's sailors have finished the %s." % String(Defs.DEFS[item["building"]]["name"]).to_lower())
	elif item["kind"] == "well_bad":
		lines.append(("The %s has gone bad for good. Dig another." if item["is_bad"] else "The water in the %s has begun to taste. It will be foul for good in a month.") % item["name"].to_lower())
		bad = true
	elif item["kind"] == "stayed":
		lines.append("%s has gone to live with the neighbors, and will speak for you there." % item["name"] if int(item["card"]) == Cards.Card.INTERPRETER else ("%s, a %s, has come to stay with his wife." if int(item["card"]) == Cards.Card.PLANTERS else "%s, a %s, has come to stay.") % [item["name"], Cards.CARDS[int(item["card"])]["trade"]])
	elif item["kind"] == "broke" and item["name"].begins_with("Seine landing"):
		lines.append("The nets at the %s are torn, and nobody can fish there.%s" % [item["name"].to_lower(), "" if item["seen_to"] else " There are no carpenters to mend them."])
		bad = true
	elif item["kind"] == "broke":
		var after := "has broken down, and leaks" if item["is_home"] else "has broken down, and is easy to climb" if item["is_wall"] else "has broken down, and has closed"
		lines.append("The %s %s.%s" % [item["name"].to_lower(), after, "" if item["seen_to"] else " There are no carpenters to fix it."])
		bad = true
	elif item["kind"] == "staff_lost":
		lines.append("The %s has lost someone, and %s. You can hire another." % [item["place"].to_lower(), "nobody is left" if item["left"] == 0 else "%d of %d are left" % [item["left"], item["of"]]])
		bad = true
	elif item["kind"] == "staff_unpaid":
		lines.append("There is no food to pay those at the %s, and they have gone back to town." % item["place"].to_lower())
		bad = true
	elif item["kind"] == "opened":
		lines.append(("The %s is fixed, and open again." if item["was_shut"] else "The %s is fixed.") % item["name"].to_lower())
	elif item["kind"] == "upgraded":
		lines.append({
			Defs.KITCHEN: "The kitchen is ready, and the ovens are lit.", Defs.CHAPEL: "The chapel is ready, and its bells can be heard all over town.",
		}.get(item["into"], "The sick house is ready. You can hire nurses for it."))
	elif item["kind"] == "ruin":
		lines.append("The %s has fallen to ruin. It has to be rebuilt." % item["name"].to_lower())
		bad = true
	elif item["kind"] == "ship_left":
		lines.append("The ship has sailed for England.")
	elif item["kind"] == "trader_away":
		lines.append("%s and the others will not be coming for a while." % item["name"])
		bad = true
	elif item["kind"] == "outpost":
		var line := "The %s is up, and the country round it is known." % item["name"].to_lower()
		if item["fish"] > 0:
			line += " There is %s." % ("a fishing spot" if item["fish"] == 1 else "good fishing at %d spots" % item["fish"])
		lines.append(line)
	elif item["kind"] == "storehouse":
		var line := "The %s is ready." % item["name"].to_lower()
		if item["barrels"] > 0:
			line += " %s still at the landing place." % (
				Widgets.barrels(item["barrels"]) + (" is" if item["barrels"] == 1 else " are")
			)
		lines.append(line)
	is_bad[0] = bad
	return lines


static func _of_fields(item: Dictionary, is_chosen: bool) -> String:
	var field := String(item.get("name", "")).to_lower()
	var count: int = item.get("fields", 0)
	var fields := "1 field" if count == 1 else "%d fields" % count
	match item["kind"]:
		"plant":
			return "It's time to plant corn. %s can be planted." % fields
		"plant_soon":
			return "Corn has to be planted by %s. %s still to do." % [Calendar.day_text(B.PLANT_BY), fields]
		"plant_late":
			return "It's too late to plant corn this year. %s will have to wait for spring." % fields
		"sow":
			return "It's time to sow %s. %s nothing in %s." % [Widgets.CROPS[item["crop"]].to_lower(), "1 field has" if count == 1 else fields + " have", "it" if count == 1 else "them"]
		"sow_missed":
			return "It is too late now to sow %s. Choose something else for the field." % Widgets.CROPS[item["crop"]].to_lower()
		"frost_soon":
			return "Frost comes on %s. %s still standing in %s." % [Calendar.day_text(B.FROST), "Crops are" if is_chosen else "Corn is", fields] if is_chosen else "Frost comes on %s. Corn is still standing in %s." % [Calendar.day_text(B.FROST), fields]
		"ripe":
			return "The %s is ripe, with %s to pick." % [field, Widgets.barrels(item["corn"])]
		"harvest":
			if is_chosen:
				return "The harvest is in: %s from the %s, and seed for 2 more fields. Choose what it has next." % [Widgets.barrels(item["corn"]), field]
			return "The harvest is in: %s from the %s, with seed kept to plant it again, and another field." % [
				Widgets.barrels(item["corn"]), field
			]
	if item["corn"] == 0:
		return "Frost has killed %s in the %s before it was ripe." % ["everything" if is_chosen else "the corn", field]
	return "Frost has killed the last of %s in the %s. %s lost." % ["what stood" if is_chosen else "the corn", field, Widgets.barrels(item["corn"])]
