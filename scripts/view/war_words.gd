extends RefCounted
## The wording of everything to do with fighting. Part of what can be taken out: see war.gd.

const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

## What they have against the colony, in a few words, and as Captain Hale would put it.
const CAUSES := {
	War.Cause.DISLIKE: "How you have dealt with them",
	War.Cause.OUTPOSTS: "Your outposts in their country",
	War.Cause.WOODS: "The woods you have felled",
	War.Cause.BLOOD: "The blood of their people",
	War.Cause.WEAK: "They see how few of you can fight",
	War.Cause.PAID: "You have paid them to go away",
}
const REASONS := {
	War.Cause.DISLIKE: "They've no love for us, and we've given them little cause.",
	War.Cause.OUTPOSTS: "It's our outposts, I think. That's their country we've put them in.",
	War.Cause.WOODS: "It's the trees, I think. They hunted in those woods, and we've cut them down.",
	War.Cause.BLOOD: "We have killed men of theirs. They'll want blood for it.",
	War.Cause.WEAK: "They can count. They've seen how few of us can stand up.",
	War.Cause.PAID: "We've paid them to go home before, and they've learned that we will.",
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


static func they(sim: Colony) -> String:
	return "the %s" % sim.neighbors.people()["name"]


# --- The alarm ---------------------------------------------------------------


static func alarm_title(sim: Colony) -> String:
	match sim.war.battle.kind:
		Battle.Kind.TOWN:
			return "They won't give you corn"
		Battle.Kind.ATTACK:
			return "To arms!"
	return "Raiders in the woods"


## What has been seen, by Captain Hale.
static func alarm(sim: Colony) -> String:
	var fight := sim.war.battle
	var fit := mini(Militia.fighters(sim).size(), 999)
	match fight.kind:
		Battle.Kind.TOWN:
			return "They've sent their women and children into the woods, and there are some %d men between us and the houses, with arrows on the string. Say the word, or we'll come home." % _about(fight.size)
		Battle.Kind.ATTACK:
			return "Two hundred of them, coming out of the trees, and not all of them %s. I count men of four or five peoples. We've %s fit to fight, and %d muskets." % [they(sim).trim_prefix("the "), Widgets.people(fit), sim.war.arms]
	var after := "the camp"
	var target := sim.building_by_id(fight.target)
	if target != null:
		after = "the corn" if target.is_field() else "the %s" % target.title().to_lower()
	return "About %d of them, making for %s. We've %s fit to fight, and %d muskets." % [_about(fight.size), after, Widgets.people(fit), sim.war.arms]


## Nobody counts them exactly.
static func _about(count: int) -> int:
	return maxi(5, roundi(count / 5.0) * 5)


static func choice(sim: Colony, order: Battle.Order) -> String:
	match order:
		Battle.Order.SHUT:
			return "Shut the gates" if Palisade.finished(sim) != null else "Fall back to the houses"
		Battle.Order.MEET:
			return "Go out to meet them"
		Battle.Order.PAY:
			return "Offer %d copper" % Fighting.price(sim.war.battle)
		Battle.Order.STORM:
			return "Take the corn"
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
	if order == Battle.Order.SHUT:
		var target := sim.building_by_id(sim.war.battle.target)
		var wall := Palisade.finished(sim)
		if target != null and wall != null and not wall.ring.encloses(target.rect()):
			said += " The %s would be left to them." % target.title().to_lower()
	return said


# --- What the player is told -------------------------------------------------


## For one of WarState.notices: a "title", what Captain Hale has to "say", a list of "facts"
## and which kind of building would help, or "".
static func notice(sim: Colony, given: Dictionary) -> Dictionary:
	var none: Array[String] = []
	match int(given["kind"]):
		WarState.Notice.QUARREL:
			return {
				"title": "It ended badly", "facts": none, "build": Defs.PALISADE,
				"say": "One of them took up a hatchet of ours, and one of our men struck him and had it back off him. Their weroance called his people together, and they all went off angry. They'll be back, and not to look at us. Mark out a palisade, sir, logs set on end, and put every idle man to it. And I want a militia house.",
			}
		WarState.Notice.STRANGERS:
			return {
				"title": "Strangers at the edge of the woods", "facts": none, "build": Defs.PALISADE if Palisade.standing(sim).is_empty() else "",
				"say": "There are men in the trees who don't come in, and don't answer. They're looking us over. %s I'd expect them back within days, with more. We might still make our peace." % REASONS[int(given["cause"])],
			}
		WarState.Notice.TRUCE:
			return {
				"title": "They want peace", "facts": none, "build": "",
				"say": "Some of them are at the edge of the trees, with their hands open. They say that %s would be friends with us, and come to trade. I'd take it, sir. But I'd keep the guard." % sim.neighbors.people()["leader"],
			}
	return {"title": _how_it_ended(given), "say": _account(sim, given), "facts": _losses(sim, given), "build": Defs.PALISADE if given["fight"] != Battle.Kind.TOWN and Palisade.standing(sim).is_empty() else ""}


static func _how_it_ended(given: Dictionary) -> String:
	if given["fight"] == Battle.Kind.TOWN:
		if given["order"] == Battle.Order.LEAVE:
			return "You came away"
		return "You were driven off" if given["broke"] else "You have their corn"
	if given["paid"] > 0:
		return "They have gone home"
	return "They have gone" if given["broke"] or given["barrels"] + given["trampled"] > 0 else "They are driven off"


static func _account(sim: Colony, given: Dictionary) -> String:
	if given["fight"] == Battle.Kind.TOWN:
		if given["order"] == Battle.Order.LEAVE:
			return "They wouldn't part with a grain of it, and we came away. They'll not forget seeing us there in arms."
		if given["broke"]:
			return "There were too many of them, and we ran for it. We've nothing to show. They'll come to us next."
		return "We have what we came for, out of their own houses. They'll go hungry for it, and they'll make us pay. I'd want a wall round us before then, and every man at it."
	var said: Array[String] = []
	if given["refused"]:
		said.append("They looked at your copper, and laughed.")
	if given["paid"] > 0:
		said.append("They took %d copper, and went. It was cheap, today. They'll know now that we pay." % given["paid"])
		return " ".join(said)
	if given["broke"]:
		said.append("Our men broke and ran for the houses.")
	var target := sim.building_by_id(given["target"])
	var place := "the stores" if target == null else "the %s" % target.title().to_lower()
	if given["barrels"] > 0:
		said.append("They got away with %s from %s." % [Widgets.barrels(given["barrels"]), place])
	if given["trampled"] > 0:
		said.append("They've trodden down %s of the corn." % ("a third" if given["trampled"] < 45 else "half" if given["trampled"] < 70 else "most"))
	if given["fight"] == Battle.Kind.ATTACK:
		if given["guns"] > 0:
			said.append("It was the ship's guns that broke them. When she sails, we'll have only what we can build. They'll watch from the long grass now, so tell men not to stray.")
		else:
			said.append("They'll watch from the long grass now, so tell men not to stray.")
	elif given["barrels"] + given["trampled"] == 0:
		said.append("They got nothing for their trouble.")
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


# --- The palisade and the guard ----------------------------------------------


## What a palisade round this area would hold, and what it would cost, for while it is drawn.
static func drawing(sim: Colony, made: Building) -> String:
	return "%d lumber. Inside: %s" % [made.def()["timber"], _names(Palisade.inside(sim, made.ring))]


static func wall_rows(sim: Colony, made: Building) -> Array[Dictionary]:
	return [
		{"heading": "Length", "text": "%s, with %s" % [Widgets.sentence(Widgets.feet(made.posts.size() + made.gates.size())).trim_suffix("."), "1 gate" if made.gates.size() == 1 else "%d gates" % made.gates.size()]},
		{"heading": "Inside", "text": _in_lines(_names(Palisade.inside(sim, made.ring)))},
		{"heading": "Outside", "text": _in_lines(_names(Palisade.outside(sim, made.ring)))},
	]


## "storehouse, 2 bunkhouses and landing place".
static func _names(those: Array[Building]) -> String:
	var counts: Dictionary[String, int] = {}
	for each in those:
		var name: String = Defs.DEFS[each.kind]["name"].to_lower()
		counts[name] = counts.get(name, 0) + 1
	var parts: Array[String] = []
	for name in counts:
		parts.append(name if counts[name] == 1 else "%d %ss" % [counts[name], name])
	return "nothing" if parts.is_empty() else Widgets.listed(parts)


static func _in_lines(text: String) -> String:
	var lines: Array[String] = [""]
	for word in text.split(" "):
		if lines[-1].length() + word.length() > 46:
			lines.append("")
		lines[-1] = (lines[-1] + " " + word).strip_edges()
	return Widgets.sentence("\n".join(lines))


static func guard_rows(sim: Colony) -> Array[Dictionary]:
	return [
		{"heading": "Arms", "text": "%d muskets, and %s fit to fight" % [sim.war.arms, Widgets.people(Militia.fighters(sim).size())]},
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
		said.append("They've come at us once, and we've nothing to stand behind but tents. Mark out a palisade, and keep it short. Every yard has to be built, and held." if sim.war.attacks > 0 else "They went off angry, and they know how we lie. I'd have a palisade round us before they come back.")
	elif Militia.guardhouse(sim) == null:
		said.append("A wall is only as good as the men who watch from it. I want a militia house, and a few men who do nothing else.")
	elif not sim.war.drills and Militia.average_skill(sim) < 20:
		said.append("Half of them couldn't hit the ship from the beach. Give me their Saturdays, and I'll drill them.")
	if sim.war.is_truce and War.anger(sim) >= W.ANGRY_FROM:
		said.append("Keep an eye on the woods. %s Mend it, or be ready." % REASONS[War.main_cause(sim)])
	return said


static func sniped(item: Dictionary) -> String:
	if item["hurt"] + item["dead"] == 0:
		return "Arrows came out of the long grass at some who were working far out. Nobody was hit."
	var who: Array[String] = []
	if item["dead"] > 0:
		who.append("%s killed" % ("1 person was" if item["dead"] == 1 else "%d people were" % item["dead"]))
	if item["hurt"] > 0:
		who.append("%s hurt" % ("1 person was" if item["hurt"] == 1 else "%d people were" % item["hurt"]))
	return "Arrows came out of the long grass at some who were working far out. %s." % Widgets.sentence(" and ".join(who)).trim_suffix(".")


## What became of those who marched on the town, for their report, or "" if they only traded.
static func march(sim: Colony, report: Dictionary) -> String:
	if int(report.get("aim", Expedition.Aim.TRADE)) == Expedition.Aim.TRADE:
		return ""
	if report["food"] == 0:
		return "They brought no corn home."
	if int(report["aim"]) == Expedition.Aim.DEMAND:
		return "%s gave them %s of corn, to be rid of them." % [Widgets.sentence(they(sim)).trim_suffix("."), Widgets.barrels(report["food"])]
	return "They carried home %s of corn, out of the houses of %s." % [Widgets.barrels(report["food"]), they(sim)]
