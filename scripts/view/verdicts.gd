extends RefCounted
## How the player reads what Effectiveness says of a building.

const Repairs := preload("res://scripts/sim/repairs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const Verdict := Effectiveness.Verdict
const Why := Effectiveness.Why

const NAMES := {Verdict.NONE: "", Verdict.WELL: "Working well", Verdict.BETTER: "Could be better", Verdict.STRUGGLING: "Struggling"}
const COLORS := {Verdict.NONE: Widgets.INK, Verdict.WELL: Widgets.LEAF, Verdict.BETTER: Widgets.AMBER, Verdict.STRUGGLING: Widgets.WAX}


## One reason, and what putting it right would bring.
static func text(building: Building, reason: Dictionary) -> String:
	var count: int = reason.get("count", 0)
	var far: int = reason.get("far", 0)
	var is_fire := building.kind == Defs.COOK_FIRE
	match reason["why"]:
		Why.SHORT:
			return "%s short. %s" % [Widgets.people(count), _gain(building, reason, "With them,")]
		Why.NO_TOOLS:
			return "There are no axes for %d more people. %s" % [count, _gain(building, reason, "With them,")]
		Why.SICK:
			return "%s sick, and slow. %s" % [_are(count), _gain(building, reason, "Once well,")]
		Why.GLOOMY:
			return "%s unhappy, and slow. %s" % [_are(count), _gain(building, reason, "In good heart,")]
		Why.NO_SKILL:
			return "You have %s idle, who would cut twice as fast." % ("a woodsman" if count == 1 else "%d woodsmen" % count)
		Why.FAR_FOOD:
			return "Food is %s away. %s" % [Widgets.feet(far), _gain(building, reason, "With a storehouse beside it,")]
		Why.FAR_WATER:
			return "Water is %s away. %s" % [Widgets.feet(far), _gain(building, reason, "With water beside it,")]
		Why.FAR_WOOD:
			return "Lumber is %s away. %s" % [Widgets.feet(far), _gain(building, reason, "With a lumber camp close by,")]
		Why.FAR_STORE:
			return "The store is %s away. %s" % [Widgets.feet(far), _gain(building, reason, "Beside it,")]
		Why.FOUL_WATER:
			return "The water makes people sick. %s" % ("The well has turned in the heat." if reason["well"] else "Fresh water nearby would be better.")
		Why.ATE_FAR:
			return "%s ate cold, as they are too far away. They need a cook fire of their own." % Widgets.people(count)
		Why.ATE_COLD:
			return "%s nearby last ate cold, and no meals are ready." % Widgets.people(count)
		Why.NOT_ENOUGH:
			return "%s about %d more people than your cooks can feed. Build another %s." % ["There are" if reason["is_only"] else "That would leave", near(count), "cook fire, or a kitchen" if is_fire else "kitchen or cook fire"]
		Why.NOT_NEEDED:
			return "You can dismantle it. Its meals and provisions would be carried to your stores."
		Why.ONLY_NEAR:
			return "%s here %s too far from any other cooks." % [Widgets.people(count), "is" if count == 1 else "are"]
		Why.FAR_TREES:
			return "The trees are %s away. %s" % [Widgets.feet(far), _gain(building, reason, "A new camp beside them would do better:")]
		Why.NO_TREES_NEAR:
			return "%s close by. Its people would walk a long way for each load." % ("No trees" if count == 0 else "Only 1 tree" if count == 1 else "Only %d trees" % count)
		Why.SOIL:
			var ground := "Marsh, where corn does badly." if Widgets.soil(reason["soil"]) == "marsh" else "Only part of it is dark earth." if building.is_farm() and int(reason["soil"]) > B.SOIL_ORDINARY else "Thin soil."
			if building.is_farm() and int(reason["soil"]) > B.SOIL_ORDINARY:
				return "%s All of it would give about %s more in a good year." % [ground, Widgets.barrels(reason["gain"])]
			return "%s Dark earth would give about %s more in a good year." % [ground, Widgets.barrels(reason["gain"])]
		Why.WORN_OUT:
			return "The soil is worn. Rested, or with hogs let in, it would give about %s more." % Widgets.barrels(reason["gain"])
		Why.WEEDS:
			return "Weeds got ahead of the hoeing. That has cost about %s." % Widgets.barrels(reason["gain"])
		Why.DROUGHT:
			return "Too little rain. That has cost about %s." % Widgets.barrels(reason["gain"])
		Why.FROST:
			return "The frost will take about %s before they are picked. More hands would save some." % Widgets.barrels(reason["gain"])
		Why.MARSH:
			return "It stands on marsh, so those who %s here fall sick more often." % ("eat" if building.kind in [Defs.COOK_FIRE, Defs.KITCHEN] else "live")
		Why.HOGS_NEAR:
			return "It is too close to the hogs, so those who %s here fall sick more often." % ("eat" if building.kind in [Defs.COOK_FIRE, Defs.KITCHEN] else "live")
		Why.SICK_NEAR:
			return "It is too close to the sick, so sickness spreads here."
		Why.SMOKE_NEAR:
			return "Smoke from the smokehouse keeps them awake, so they rest less."
		Why.FELLED:
			return "Felling the trees round here has driven off about %d deer." % count
		Why.BUILT_NEAR:
			return "Buildings too close to these woods keep off about %d deer." % count
		Why.THINNED:
			return "About %d deer are left, where %d could live." % [count, reason["most"]]
		Why.SHARED:
			return "%s in the same woods." % ("Another camp hunts" if count == 1 else "%d other camps hunt" % count)
		Why.FISHED_DOWN:
			return "They catch fish faster than more come. With %s, they would never run out." % Widgets.people(count)
		Why.RATS:
			return "Rats from the stores nearby run about it at night, and nobody likes that."
		Why.NO_HEARTH:
			return "There is no wood for the fire, so it is as cold as a tent. %s" % ("You have no lumber to spare." if reason["none_left"] else "They are fetching some.")
		Why.NO_STORES:
			return "No stores are close enough for a cooper to keep their casks tight."
		Why.FAR_MEALS:
			return "There is nothing to eat within %s, so its people live on cold food that they carry there, and walk back when it is gone. A cook fire or a store close by would help." % Widgets.feet(B.EATS_WITHIN)
		Why.NO_WATER:
			return "Nobody knows of any water fit to carry."
		Why.NO_COOKS:
			return "No cooks are close enough to draw from it."
		Why.TOO_LITTLE:
			return "The cooks use more than its people bring. %s" % ("Another water house would help." if reason["is_full"] or count == 0 else "It needs %d more." % count)
		Why.DRY:
			return "It is dry until the next of them is back, and the cooks fetch their own. More people would fill it up."
		Why.UNGUARDED:
			return "Nobody guards %s of the way to the water. Watchtowers would." % Widgets.feet(far)
		Why.GUARDS_NOTHING:
			return "It is too far from the way to the water to guard any of it."
		Why.THATCH:
			return "%s within %s of here. It is all thatch, and a fire could jump from one to the next." % ["Another roof stands" if count == 1 else "%d other roofs stand" % count, Widgets.feet(B.FIRE_BLOWN)]
		Why.FALLING_BEHIND:
			return "Behind on %s. %s, or inspect less often." % ["1 inspection" if count == 1 else "%d inspections" % count, "Build another workshop" if reason["is_full"] else "More carpenters are needed"]
		Why.SICK_BEDS:
			return "%d of the %d here %s sick, and sickness goes round." % [count, reason["living"], "is" if count == 1 else "are"]
	return ""


## The ways a place itself would hold a building back, for one that isn't built yet.
static func of_spot(building: Building, reasons: Array[Dictionary]) -> String:
	var lines: Array[String] = []
	for reason in reasons:
		lines.append(text(building, reason))
	return "\n".join(lines)


## People to the nearest ten, as the numbers are only about right.
static func near(count: int) -> int:
	return maxi(10, roundi(count / 10.0) * 10)


static func _are(count: int) -> String:
	return "1 person is" if count == 1 else "%d people are" % count


static func _gain(building: Building, reason: Dictionary, how: String) -> String:
	var gain: int = reason["gain"]
	match building.kind:
		Defs.LUMBER_CAMP:
			return "%s about %d more %s a week." % [how, gain, "load" if gain == 1 else "loads"]
		Defs.SMOKEHOUSE, Defs.HUNTING_CAMP, Defs.FISHING_STAGE:
			return "%s about %s more a week." % [how, Widgets.barrels(gain)]
		Defs.FIELD, Defs.FARM:
			return "%s about %s more." % [how, Widgets.barrels(gain)]
	return "%s it would feed about %d more." % [how, near(gain)]
