extends RefCounted
## The wording of everything to do with fighting. Part of what can be taken out: see war.gd.

const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Town := preload("res://scripts/sim/town.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WallTool := preload("res://scripts/view/wall_tool.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const NAMED := 3  ## Buildings, before they are only counted.

## What they have against the colony, in a few words, and as Captain Hale would put it.
const CAUSES := {
	War.Cause.DISLIKE: "How you have dealt with them",
	War.Cause.OUTPOSTS: "Your outposts in their country",
	War.Cause.WOODS: "The woods you have felled",
	War.Cause.BLOOD: "The blood of their people",
	War.Cause.WEAK: "They see how few of you can fight",
	War.Cause.PAID: "You have paid them to go away",
	War.Cause.LAND: "They want their land back",
	War.Cause.FIELDS: "Your fields of corn",
	War.Cause.NUMBERS: "More of you with every ship",
	War.Cause.SPREAD: "How far you have spread",
	War.Cause.BROKE_WORD: "You broke your word",
}
const REASONS := {
	War.Cause.DISLIKE: "They've no love for us, and we've given them little cause.",
	War.Cause.OUTPOSTS: "It's our outposts, I think. That's their country we've put them in.",
	War.Cause.WOODS: "It's the trees, I think. They hunted in those woods, and we've cut them down.",
	War.Cause.BLOOD: "We have killed men of theirs. They'll want blood for it.",
	War.Cause.WEAK: "They can count. They've seen how few of us can stand up.",
	War.Cause.PAID: "We've paid them to go home before, and they've learned that we will.",
	War.Cause.LAND: "It's their country, and they've wanted us out of it since we landed.",
	War.Cause.FIELDS: "It's the fields, I think. Men who mean to go home don't plant corn.",
	War.Cause.NUMBERS: "They've counted the ships. There are more of us every time.",
	War.Cause.SPREAD: "We told them we'd keep to our own patch, and they can see how well we do.",
	War.Cause.BROKE_WORD: "We gave them our word, and broke it.",
}
## The same as whoever speaks for them would put it, when they come to trade or with a demand.
const COMPLAINTS := {
	War.Cause.OUTPOSTS: "You were given a piece of land to live on. Now there are tents of yours where we hunt.",
	War.Cause.WOODS: "Every day we hear your axes. The deer have heard them too.",
	War.Cause.FIELDS: "You said that you would go home. Now you plant corn.",
	War.Cause.NUMBERS: "A ship comes, and there are more of you. Another comes, and there are more again.",
	War.Cause.SPREAD: "When you came, all of your houses could be seen from one place. Now they cannot.",
}
## What he makes of each choice, from hopeless to good.
const OUTLOOKS := {
	Battle.Order.SHUT: ["I doubt we can hold them.", "It could go either way.", "We should hold.", "We'll hold, and lose very few."],
	Battle.Order.MEET: ["That's throwing men away.", "It could go either way, and it will cost us.", "We'd likely drive them off, but men will be hurt.", "We'd drive them off."],
	Battle.Order.STORM: ["They'd cut us to pieces.", "It could go either way.", "We'd likely get in, but men will be hurt.", "We'd get in, and out again."],
}
const DRILLED := ["Hardly any of them has fired a gun", "They know one end of a gun from the other", "Fairly well drilled", "Well drilled"]


## Lets there be fighting at a place, unless the game was started with --fighting=no.
static func allow(place: Place) -> Place:
	place.fighting = W.ON and not OS.get_cmdline_user_args().has("--fighting=no")
	return place


## For a game on other land that is started from the command line: with --temper=friendly or
## --temper=aggressive there is fighting, and the neighbors are like that.
static func allow_if_asked(place: Place) -> Place:
	for temper: String in ["friendly", "aggressive"]:
		if OS.get_cmdline_user_args().has("--temper=" + temper):
			place.temper = Place.Temper.FRIENDLY if temper == "friendly" else Place.Temper.AGGRESSIVE
			allow(place)
	return place


static func they(sim: Colony) -> String:
	return "the %s" % sim.neighbors.people()["name"]


## Their leader's name, or "their leader", for the middle of a sentence.
static func leader(sim: Colony) -> String:
	return String(sim.neighbors.people()["leader"]).replace("Their ", "their ")


# --- The alarm ---------------------------------------------------------------


static func alarm_title(sim: Colony) -> String:
	match sim.war.battle.kind:
		Battle.Kind.TOWN:
			return "At their town" if sim.war.battle.burns_town else "They won't give you corn"
		Battle.Kind.ATTACK:
			return "To arms!"
	return "Raiders in the woods"


## What has been seen, by Captain Hale.
static func alarm(sim: Colony) -> String:
	var fight := sim.war.battle
	var fit := Militia.fighters(sim).size()
	var arms := _arms(sim, fight)
	var whence := "coming ashore from their canoes" if fight.by_water else "coming out of the trees"
	match fight.kind:
		Battle.Kind.TOWN:
			return "They've sent their women and children into the woods, and there are some %d men between us and the houses, with arrows on the string. Say the word, or we'll come home." % _about(fight.size)
		Battle.Kind.ATTACK when fight.is_revenge:
			return "%d of them, or near it, %s, and not all of one people. They've come for what we did to %s. We've %s fit to fight, and %s." % [_about(fight.size), whence, they(sim), Widgets.people(fit), arms]
		Battle.Kind.ATTACK:
			return "Two hundred of them, %s. %s have called in every friend they have. We've %s fit to fight, and %s." % [whence, Widgets.sentence(they(sim)).trim_suffix("."), Widgets.people(fit), arms] if fight.size > 150 else "A hundred of them and more, %s with their bows strung. This is what they promised us. We've %s fit to fight, and %s." % [whence, Widgets.people(fit), arms]
	var after := "the camp"
	var target := sim.building_by_id(fight.target)
	if target != null:
		after = "the corn" if target.is_field() else "the %s" % target.title().to_lower()
	if not Militia.has_arms_near(sim, fight.place):
		return "About %d of them, making for %s. That's too far for us to get to. Whoever is there has only what he took with him: %s." % [_about(fight.size), after, arms]
	return "About %d of them, %smaking for %s. We've %s fit to fight, and %s." % [_about(fight.size), "come in canoes and " if fight.by_water else "", after, Widgets.people(fit), arms]


## The guns there are to hand.
static func _arms(sim: Colony, fight: Battle) -> String:
	var parts: Array[String] = []
	if Militia.has_arms_near(sim, fight.place) and sim.war.arms > 0:
		parts.append("%d matchlocks" % sim.war.arms)
	var own := fight.men.filter(func(man: Battle.Man) -> bool: return Militia.has_gun(sim.settler_by_id(man.id))).size()
	if own > 0:
		parts.append(Widgets.tools(B.Good.MUSKET, own))
	return "no guns" if parts.is_empty() else Widgets.listed(parts)


## Nobody counts them exactly.
static func _about(count: int) -> int:
	return maxi(5, roundi(count / 5.0) * 5)


static func choice(sim: Colony, order: Battle.Order) -> String:
	match order:
		Battle.Order.SHUT:
			if Fighting.guarded(sim) != Approach.Way.WALK:
				return "Shut the gates"
			var target := sim.building_by_id(sim.war.battle.target)
			return "Stand by the %s" % target.title().to_lower() if target != null and target != sim.buildings[0] and Fighting.can_help(sim) else "Fall back to the houses"
		Battle.Order.MEET:
			return "Go out to meet them"
		Battle.Order.PAY:
			return "Offer %d copper" % Fighting.price(sim.war.battle)
		Battle.Order.STORM:
			return "Burn the town" if sim.war.battle.burns_town else "Take the corn"
	return "Come home"


static func opinion(sim: Colony, order: Battle.Order) -> String:
	if Fighting.problem(sim, order) != "":
		return Fighting.problem(sim, order)
	match order:
		Battle.Order.PAY:
			return "They may take it and go. They may take it for fear, too."
		Battle.Order.LEAVE:
			return "Nobody gets hurt. They'll remember that we came."
	var said: String = OUTLOOKS[order][Fighting.outlook(sim, order)]
	if order == Battle.Order.SHUT and Fighting.outlook(sim, order) == 0 and sim.war.battle.is_all_out() and sim.ship.at == Ship.At.HERE:
		said = "We can't hold against so many. Pray that the ship gets her guns out in time."
	if order == Battle.Order.STORM and sim.war.battle.burns_town:
		said += " They have friends, sir, and those will hear of it."
	if order == Battle.Order.SHUT:
		var target := sim.building_by_id(sim.war.battle.target)
		if target != null and not Fighting.can_help(sim):
			said += " The %s would be left to them." % target.title().to_lower()
		elif Fighting.guarded(sim) == Approach.Way.CLIMB:
			said += " There's wall that no bulwark protects, and they'll come over it."
	return said


# --- What they ask for -------------------------------------------------------


## What whoever speaks for them says when they have come with a demand.
static func demand(sim: Colony) -> String:
	var asked := sim.war.demand
	var said: String = COMPLAINTS[int(asked["cause"])]
	if asked["asks"] == Patience.Asks.LEAVE:
		return said + " Take them down, and we will come and look. Or pay us for the land."
	return said + " Stay as you are, and dig no more of our land for a while. Or pay us for it."


static func answer(sim: Colony, given: Patience.Answer) -> String:
	match given:
		Patience.Answer.AGREE:
			return "Take the outpost down" if sim.war.demand["asks"] == Patience.Asks.LEAVE else "Give your word"
		Patience.Answer.PAY:
			return "Pay %d copper" % int(sim.war.demand["copper"])
	return "Refuse"


## What it would mean.
static func answer_means(sim: Colony, given: Patience.Answer) -> String:
	if Patience.answer_problem(sim, given) != "":
		return Patience.answer_problem(sim, given)
	match given:
		Patience.Answer.AGREE:
			if sim.war.demand["asks"] == Patience.Asks.LEAVE:
				return "By %s. It is the one closest to them." % Calendar.text(sim.day() + W.TIME_TO_LEAVE)
			return "No new fields or outposts until %s, and nothing built far from the landing place." % Calendar.text(sim.day() + W.WORD_LASTS)
		Patience.Answer.PAY:
			return "They will be content until %s, and ask for more the next time." % Calendar.text(sim.day() + W.WORD_LASTS)
	return "They won't ask twice. Expect them back with bows."


## What the governor has promised, for the page about them.
static func promise(sim: Colony) -> String:
	if sim.war.word.is_empty():
		return ""
	if sim.war.word["asks"] == Patience.Asks.LEAVE:
		return "To take the outpost down by %s" % Calendar.text(sim.war.word["until"])
	return "No new fields or outposts, and nothing\nbuilt far out, until %s" % Calendar.text(sim.war.word["until"])


static func word_kept(item: Dictionary) -> String:
	if int(item["asks"]) == Patience.Asks.LEAVE:
		return "The outpost is gone, and the %s have seen that you kept your word." % item["name"]
	return "You kept your word to the %s, and it has run its time. You can build where you like." % item["name"]


# --- What the player is told -------------------------------------------------


## For one of WarState.notices: a "title", what Captain Hale has to "say", a list of "facts"
## and which kind of building would help, or "".
static func notice(sim: Colony, given: Dictionary) -> Dictionary:
	var none: Array[String] = []
	match int(given["kind"]):
		WarState.Notice.QUARREL:
			return {
				"title": "It ended badly", "facts": none, "build": Defs.PALISADE,
				"say": "One of them took up a hatchet of ours, and one of our men struck him and had it back off him. Their weroance called his people together, and they all went off angry. They'll be back, and not to look at us. Mark out a palisade, sir, logs set on end, and put every idle man to it, with bulwarks for men to shoot from.",
			}
		WarState.Notice.WARNING:
			return {
				"title": "They want you gone", "facts": none, "build": Defs.PALISADE,
				"say": "Some of %s came to the edge of the trees, armed and painted. One of them pointed at us, and at our tents, and out to sea. Nobody needed it put into English. They'll be back with their friends, and not to talk. Mark out a palisade, sir, logs set on end, with bulwarks for men to shoot from, and keep it short enough to hold." % they(sim),
			}
		WarState.Notice.BROKE_WORD:
			return {
				"title": "You broke your word", "facts": none, "build": "",
				"say": "They've seen it, sir. We told %s one thing, and did another. I don't think they'll ask us the next time." % they(sim),
			}
		WarState.Notice.LEFT:
			return {
				"title": "They have left", "facts": none, "build": Defs.PALISADE if Palisade.standing(sim).is_empty() else "",
				"say": "They took what they could carry, and went inland to live with others. The smoke is gone. It's good black earth they had there, if you want it planted. But %s I'd look to our walls." % ("they were Powhatan's people, sir, and he'll have heard by now." if is_real(sim) else "they had friends, sir, and those will have heard by now."),
			}
		WarState.Notice.FRIENDS:
			return {
				"title": "Strangers in the woods", "facts": none, "build": Defs.PALISADE if Palisade.standing(sim).is_empty() else "",
				"say": "There are men in the trees, painted, and not all of one people. They've come about %s, I'm sure of it. We've a few days, no more." % they(sim),
			}
		WarState.Notice.STRANGERS:
			return {
				"title": "Strangers at the edge of the woods", "facts": none, "build": Defs.PALISADE if Palisade.standing(sim).is_empty() else "",
				"say": "There are men in the trees who don't come in, and don't answer. They're looking us over. %s I'd expect them back within days, with more. We might still make our peace." % REASONS[int(given["cause"])],
			}
		WarState.Notice.TOWER:
			return {
				"title": "Nobody saw them coming", "facts": none, "build": Defs.WATCHTOWER,
				"say": "They lay in the long grass, and were on us before anyone looked up. I want a watchtower: a platform on tall posts, out where our people work or walk, with two men on it and matchlocks. It would keep off a few like these. It wouldn't stop hundreds.",
			}
		WarState.Notice.TRUCE:
			return {
				"title": "They want peace", "facts": none, "build": "",
				"say": "Some of them are at the edge of the trees, with their hands open. They say that %s would be friends with us, and come to trade. I'd take it, sir. But I'd keep the guard." % leader(sim),
			}
	return {"title": _how_it_ended(given), "say": _account(sim, given), "facts": _losses(sim, given), "build": Defs.PALISADE if given["fight"] != Battle.Kind.TOWN and Palisade.standing(sim).is_empty() else ""}


## Whether the neighbors are a real people, as at Jamestown.
static func is_real(sim: Colony) -> bool:
	return sim.neighbors.people().has("history")


static func _how_it_ended(given: Dictionary) -> String:
	if given["fight"] == Battle.Kind.TOWN:
		if given["order"] == Battle.Order.LEAVE:
			return "You came away"
		return "You were driven off" if given["broke"] else "Their town is burned" if given["burned"] else "You have their corn"
	if given["paid"] > 0:
		return "They have gone home"
	return "They have gone" if given["broke"] or given["barrels"] + given["trampled"] > 0 else "They are driven off"


static func _account(sim: Colony, given: Dictionary) -> String:
	if given["fight"] == Battle.Kind.TOWN:
		if given["order"] == Battle.Order.LEAVE and given["came_to_burn"]:
			return "We stood and looked at it, and came away. They'll not forget seeing us there in arms."
		if given["order"] == Battle.Order.LEAVE:
			return "They wouldn't part with a grain of it, and we came away. They'll not forget seeing us there in arms."
		if given["broke"]:
			return "There were too many of them, and we ran for it. We've nothing to show. They'll come to us next."
		if given["burned"]:
			return "The houses went up like straw, and we have what corn we could carry. They stood and fought for them, longer than I'd have thought.%s" % ("" if given["left"] else " They'll build again, and they won't forgive this.")
		return "We have what we came for, out of their own houses. They'll go hungry for it, and they'll make us pay. I'd want a wall round us before then, and every man at it."
	var said: Array[String] = []
	if given["refused"]:
		said.append("They looked at your copper, and laughed.")
	if given["paid"] > 0:
		said.append("They took %d copper, and went. It was cheap, today. They'll know now that we pay." % given["paid"])
		return " ".join(said)
	if given["broke"]:
		said.append("Our men broke and ran for the houses.")
	if given.get("over", 0) > 0:
		said.append("%s over the wall." % ("One of them got" if given["over"] == 1 else "Some of them got"))
	if given.get("forced", 0) > 0:
		said.append("They broke in a gate that nobody was protecting." if given["forced"] == 1 else "They broke in the gates.")
	if given.get("by_water", false):
		said.append("They came in canoes, round the end of our wall.")
	var towers: int = given.get("towers", 0)
	if towers > 0:
		said.append("They put fire under %s, and the men had to jump for it." % ("the watchtower" if towers == 1 else "%d of the watchtowers" % towers))
	if given.get("lit", 0) > 0:
		said.append("And they've set us alight." if given["lit"] == 1 else "And they've set us alight, in %s places." % ("two" if given["lit"] == 2 else str(given["lit"])))
	var target := sim.building_by_id(given["target"])
	var place := "the stores" if target == null else "the %s" % target.title().to_lower()
	if given["barrels"] > 0:
		said.append("They got away with %s from %s." % [Widgets.barrels(given["barrels"]), place])
	if given.get("hogs", 0) > 0:
		said.append("They've killed %s." % ("a hog" if given["hogs"] == 1 else "%d of the hogs" % given["hogs"]))
	if given["trampled"] > 0:
		said.append("They've trodden down %s of the corn." % ("a third" if given["trampled"] < 45 else "half" if given["trampled"] < 70 else "most"))
	if given["revenge"]:
		said.append("That was for %s. I think they've had their say." % they(sim))
	elif given["fight"] == Battle.Kind.ATTACK:
		if given["guns"] > 0:
			said.append("It was the ship's guns that broke them. When she sails, we'll have only what we can build. They'll watch from the long grass now, so tell men not to stray.")
		else:
			said.append("They'll watch from the long grass now, so tell men not to stray.")
	elif given["barrels"] + given["trampled"] == 0 and given.get("lit", 0) + towers == 0:
		said.append("They looked for a way over the wall, and there wasn't one." if given.get("barred", false) else "They got nothing for their trouble.")
	return " ".join(said)


static func _losses(sim: Colony, given: Dictionary) -> Array[String]:
	var facts: Array[String] = []
	var dead: Array = given["dead"]
	if not dead.is_empty():
		facts.append("Dead: %s" % Widgets.listed(Array(dead, TYPE_STRING, "", null)))
	if given["hurt"] > 0:
		facts.append("Hurt: %s, who will need a week or two to mend" % Widgets.people(given["hurt"]))
	if dead.is_empty() and given["hurt"] == 0:
		facts.append("None of yours were hurt")
	if given["down"] > 0:
		facts.append("Of %s, about %d fell" % [they(sim), given["down"]])
	return facts


# --- During a fight ----------------------------------------------------------


static func strip(sim: Colony) -> String:
	var fight := sim.war.battle
	var parts: Array[String] = []
	var left := fight.foes.filter(func(each: Battle.Foe) -> bool: return each.does not in [Battle.Does.DOWN, Battle.Does.GONE]).size()
	if fight.is_over:
		parts.append("They are running" if left > 0 else "They are gone")
	else:
		parts.append("%d of them" % left)
	if fight.down > 0:
		parts.append("%d of theirs down" % fight.down)
	parts.append("%d of yours hurt" % fight.hurt if fight.hurt > 0 else "none of yours hurt")
	if not fight.dead.is_empty():
		parts.append("%d dead" % fight.dead.size())
	if fight.barrels > 0:
		parts.append("%s taken" % Widgets.barrels(fight.barrels))
	return "  ·  ".join(parts)


# --- The palisade and the bulwarks -------------------------------------------


## What a wall that is only planned would take, and what it would do.
static func plan_rows(sim: Colony, tool: WallTool, crew: int) -> Array[Dictionary]:
	var made := tool.made
	var rows: Array[Dictionary] = [{"heading": "Length", "text": _length(made)}]
	var cost: int = made.def()["timber"]
	var free := maxi(0, Palisade.lumber_free(sim))
	var lumber := "%d, and you have %d to spare" % [cost, free]
	if cost > free:
		lumber += "\nThe builders will use more as it comes in"
	rows.append({"heading": "Lumber", "text": lumber})
	var days := Palisade.days_left(made, crew * sim.work_speed / 100.0) if crew > 0 else -1.0
	rows.append({"heading": "Time", "text": "Nobody is free to build it" if days < 0 else "%s, with %s%s" % [
		Widgets.sentence(Widgets.about(days)).trim_suffix("."), Widgets.people(crew), " and enough lumber" if cost > free else ""
	]})
	if tool.edits != 0 and not made.falling.is_empty():
		rows.append({"heading": "First", "text": "%s of the old wall has to come down.\nThere will be a gap until the new part is up" % Widgets.sentence(Widgets.feet(made.falling.size())).trim_suffix(".")})
	if not tool.in_trees.is_empty():
		rows.append({"heading": "Trees", "text": "%d in the way, where it shows yellow.\nThose parts wait until they are felled" % tool.in_trees.size()})
	if tool.doing == WallTool.Doing.DRAWING:
		return rows
	rows.append({"heading": "Guards", "text": _men_wanted(sim, made), "tint": Widgets.WAX if made.bulwarks.is_empty() else Widgets.INK})
	rows.append(_protected(Palisade.sides(made, tool.covered)))
	if not tool.does.is_empty():
		rows.append(_still_open(made, tool.does))
	return rows


static func _length(made: Building) -> String:
	var gates := "no gate" if made.gates.is_empty() else "1 gate" if made.gates.size() == 1 else "%d gates" % made.gates.size()
	return "%s, with %s" % [Widgets.sentence(Widgets.feet(Palisade.length(made))).trim_suffix("."), gates]


static func _men_wanted(sim: Colony, made: Building) -> String:
	if made.bulwarks.is_empty():
		return "No bulwarks, so nobody can shoot from\nit. Click a corner to add one"
	var men := made.bulwarks.size() * W.MEN_TO_COVER
	return "%d men, %d at %s\nYou have %d matchlocks that nobody has" % [men, W.MEN_TO_COVER, "the bulwark" if made.bulwarks.size() == 1 else "each of %d bulwarks" % made.bulwarks.size(), Militia.arms_free(sim)]


static func _protected(sides: Array[Dictionary]) -> Dictionary:
	var bare := sides.filter(func(side: Dictionary) -> bool: return side["bare"] > 0).size()
	if bare == 0:
		return {"heading": "Protected", "text": "All of it"}
	var which := "None of it" if bare == sides.size() and sides.all(func(side: Dictionary) -> bool: return side["bare"] == side["cells"].size()) else "Not all of it"
	return {"heading": "Protected", "text": "%s. Raiders can climb over\nwherever it shows red" % which, "tint": Widgets.WAX}


## What raiders could still get to without climbing it.
static func _still_open(made: Building, found: Dictionary) -> Dictionary:
	var open: Array[Building] = found["walk"]
	var text := "Nothing" + ("" if made.gates.is_empty() else ", once the gates are shut")
	if open.size() == found["all"]:
		text = "Everything. They can walk round it"
	elif open.size() > NAMED:
		text = "%d of your %d buildings" % [open.size(), found["all"]]
	elif not open.is_empty():
		text = "The " + Widgets.listed(Array(open.map(func(each: Building) -> String: return each.title().to_lower()), TYPE_STRING, "", null))
	if found["water"]:
		text += "\nThey might come by water to the rest"
	return {"heading": "Raiders can walk to", "text": text, "tint": Widgets.INK if open.is_empty() and not found["water"] else Widgets.WAX}


## For one that stands, or is going up.
static func wall_rows(sim: Colony, made: Building) -> Array[Dictionary]:
	var rows: Array[Dictionary] = [{"heading": "Length", "text": _length(made)}]
	if not made.done:
		var trees := Palisade.in_trees(sim, made).size()
		if trees > 0:
			rows.append({"heading": "Trees", "text": "%d in the way. Those parts wait\nuntil they are felled" % trees, "tint": Widgets.WAX if Palisade.has_trees_to_mark(sim, made) else Widgets.INK})
		rows.append(_still_open(made, Approach.with_wall(sim, made)))
		return rows
	var men := 0
	for cell in made.bulwarks:
		men += Militia.guards_at(sim, cell).size()
	if made.bulwarks.is_empty():
		rows.append({"heading": "Guards", "text": "No bulwarks, so nobody can shoot from it", "tint": Widgets.WAX})
	else:
		rows.append({"heading": "Guards", "text": "%s at %s" % [Widgets.people(men) if men > 0 else "Nobody", "1 bulwark" if made.bulwarks.size() == 1 else "%d bulwarks" % made.bulwarks.size()], "tint": Widgets.INK if men > 0 else Widgets.WAX})
	rows.append(_protected(Palisade.sides(made, Palisade.cover_now(sim, made))))
	rows.append(_still_open(made, Approach.with_wall(sim, made)))
	return rows


## For a bulwark.
static func guard_rows(sim: Colony, bulwark: Building) -> Array[Dictionary]:
	if bulwark.kind == Defs.WATCHTOWER:
		return [
			{"heading": "Protects", "text": "Whoever is within %s" % Widgets.feet(W.GUARDS_COVER) if not sim.workers_at(bulwark.id).is_empty() else "Nothing, with nobody here"},
			{"heading": "Matchlocks", "text": "%d that nobody has" % Militia.arms_free(sim)},
		]
	var men := Militia.guards_at(sim, bulwark.cell).size()
	var reach := Palisade.reach_of(men)
	var covers := "Nothing, with nobody here"
	if men > 0:
		covers = "%s of wall, each way" % Widgets.sentence(Widgets.feet(reach)).trim_suffix(".")
		covers += "\nMore men would only make it stronger" if men >= W.MEN_TO_COVER else "\n%d men would keep people off twice as much" % W.MEN_TO_COVER
	return [
		{"heading": "Protects", "text": covers},
		{"heading": "Matchlocks", "text": "%d that nobody has" % Militia.arms_free(sim)},
		{"heading": "Drill", "text": drill(sim)},
	]


static func drill(sim: Colony) -> String:
	var skill := Militia.average_skill(sim)
	return DRILLED[0 if skill < 10 else 1 if skill < 35 else 2 if skill < 65 else 3]


# --- The desk and the news ---------------------------------------------------


## What Captain Hale has to say about it all on the desk's Advice page, once there has been trouble.
static func advice(sim: Colony) -> Array[String]:
	var said: Array[String] = []
	if not War.has_begun(sim):
		return said
	if Palisade.standing(sim).is_empty():
		if sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WATCHTOWER and each.done):
			said.append("Those towers will tell us they're coming, and keep off a few. If they come in their hundreds, they'll put fire under them and walk past. We want a palisade.")
		elif sim.war.attacks > 0:
			said.append("They've come at us once, and we've nothing to stand behind but tents. Mark out a palisade, and keep it short. Every yard has to be built, and held.")
		elif sim.war.quarrel >= 0:
			said.append("They went off angry, and they know how we lie. I'd have a palisade round us before they come back.")
	elif not Approach.is_walled(sim):
		if Palisade.standing(sim).all(func(each: Building) -> bool: return each.done):
			said.append("They can walk round that wall to where we live. It has to go on until it's right round, or down into the water.")
	elif Approach.way_to(sim, Approach.best_place(sim)) == Approach.Way.CLIMB:
		said.append("There's wall that nobody protects, and they'll come over it there. It wants a bulwark, with two men on it who do nothing else." if Militia.on_walls(sim).size() < 2 or not Militia.guards(sim).is_empty() else "We've bulwarks, and nobody on them. A wall is only as good as the men who shoot from it.")
	if not Militia.guards(sim).is_empty() and not Militia.on_walls(sim).is_empty() and not sim.war.drills and Militia.average_skill(sim) < 20:
		said.append("Half of them couldn't hit the ship from the beach. Give me their Saturdays, and I'll drill them.")
	if not _unguarded(sim).is_empty():
		said.append("Nobody has a gun at the %s but what they hunt with, and it's too far for us to get to. A short wall there, with a bulwark, would give two men something to stand behind." % _unguarded(sim)[0].title().to_lower())
	if Ambush.odds(sim) > 0 and sim.buildings.any(func(each: Building) -> bool:
		return each.done and WaterHouse.is_one(each) and not sim.workers_at(each.id).is_empty() and Ambush.open_part(sim, WaterHouse.route(sim, each)).size() >= W.GUARDS_COVER
	):
		said.append("I don't like that path the water comes by. They could lie in the grass beside it all day. %s" % ("Put up a watchtower along it, with two men and matchlocks, or be ready to lose somebody." if War.knows_towers(sim) else "Be ready to lose somebody."))
	if not sim.war.word.is_empty() and sim.war.word["asks"] == Patience.Asks.LEAVE:
		said.append("We gave our word that the outpost would be gone by %s. They'll come to look." % Calendar.text(sim.war.word["until"]))
	elif Patience.is_uneasy(sim) and War.anger(sim) < War.comes_at(sim):
		said.append("They're watching us grow, and they don't like it. A gift might help, or going slower. If they ask us for something, think before you say no.")
	if not War.is_at_war(sim) and War.anger(sim) >= War.comes_at(sim) and sim.war.demand.is_empty():
		said.append("Keep an eye on the woods. %s Mend it, or be ready." % REASONS[War.main_cause(sim)])
	return said


## Stores with food in them that are too far from the camp and from any guards for help to come.
static func _unguarded(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		return each.done and (each.is_food_store() or each.kind == Defs.OUTPOST) and each.fresh() >= W.WORTH_GUARDING and not Militia.has_arms_near(sim, each.cell)
	)


static func sniped(item: Dictionary) -> String:
	var whom := "the water carriers" if item.get("on_water", false) else "some who were working far out"
	if item["hurt"] + item["dead"] == 0:
		return "Arrows came out of the long grass at %s. Nobody was hit." % whom
	var who: Array[String] = []
	if item["dead"] > 0:
		who.append("%s killed" % ("1 person was" if item["dead"] == 1 else "%d people were" % item["dead"]))
	if item["hurt"] > 0:
		who.append("%s hurt" % ("1 person was" if item["hurt"] == 1 else "%d people were" % item["hurt"]))
	return "Arrows came out of the long grass at %s. %s." % [whom, Widgets.sentence(" and ".join(who)).trim_suffix(".")]


## What became of those who marched on the town, for their report, or "" if they only traded.
static func march(sim: Colony, report: Dictionary) -> String:
	if int(report.get("aim", Expedition.Aim.TRADE)) == Expedition.Aim.TRADE:
		return ""
	if report["food"] == 0:
		return "The town still stands." if int(report["aim"]) == Expedition.Aim.BURN else "They brought no corn home."
	if int(report["aim"]) == Expedition.Aim.BURN:
		return "They burned the town of %s, and carried home %s of corn." % [they(sim), Widgets.barrels(report["food"])]
	if int(report["aim"]) == Expedition.Aim.DEMAND:
		return "%s gave them %s of corn, to be rid of them." % [Widgets.sentence(they(sim)).trim_suffix("."), Widgets.barrels(report["food"])]
	return "They carried home %s of corn, out of the houses of %s." % [Widgets.barrels(report["food"]), they(sim)]
