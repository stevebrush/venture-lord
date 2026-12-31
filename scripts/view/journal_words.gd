extends RefCounted
## What the pages of the journal say, at Jamestown: see story.gd. Whoever writes it is made up, and one of the settlers, so it
## knows only what they would. It is short, tells what became of this colony, and never says what the player should click.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Story := preload("res://scripts/sim/story.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


## One page: its "title", the "date", what it "say"s, who "speaks" as [who, words], what comes "after" that, and the "button".
static func page(sim: Colony, entry: Dictionary) -> Dictionary:
	var told := {"title": "", "date": Calendar.text(entry["day"]), "say": "", "speaks": [], "after": "", "button": "Go on"}
	told.merge(_words(sim, entry), true)
	return told


static func _words(sim: Colony, entry: Dictionary) -> Dictionary:
	var them: String = sim.neighbors.people()["name"]
	match int(entry["page"]):
		Story.Page.HALF_BUILT:
			return {
				"title": "Half a wall", "button": "Begin",
				"say": "Twelve days ago two hundred men came out of the long grass, and only the ships' cannon drove them off. Since then we have worked on the wall by day and slept with our boots on. Half of it is up.",
				"speaks": [[Widgets.NEWPORT, "I must sail in two weeks, or sooner if you can spare me. Close the wall before I go, and I'll leave you three of my cannon."]],
				"after": "They are still out there in the grass, and shoot at whoever is at work. After he has gone there will be nobody to help us.",
			}
		Story.Page.LANDING:
			return {
				"title": "The landing",
				"say": "We tied the ships to the trees this morning and came ashore. The Company's orders are plain. We are to take great care not to offend the people of this country, so there will be no wall.",
			}
		Story.Page.SAIL:
			return {"title": "The first Sunday", "say": "The men have hung an old sail between the trees, and set logs under it to sit on. We heard prayers there today. It is all the church we have."}
		Story.Page.QUARREL:
			return {
				"title": "A stolen hatchet",
				"say": "The chief of the %s came into the camp today with a hundred men, all with bows. One of them picked up a hatchet, and one of ours struck him for it. They left in great anger." % them,
				"after": "The council still would not hear of a wall.",
			}
		Story.Page.ATTACK:
			return {
				"title": "The morning after",
				"say": "Two hundred men attacked us yesterday, with our people at their work and most of the guns still in their chests. The ships' cannon drove them off. A boy is dead, and a dozen men or more are hurt.",
				"after": "Now the council wants a wall: three sides, with a bulwark at each corner.",
			}
		Story.Page.FORT:
			return {
				"title": "The fort is closed",
				"say": "The last log is up, and the wall goes all the way round. We shall sleep with our boots off tonight.",
			}
		Story.Page.SAILED:
			var lines: Array[String] = []
			if entry["guns"] > 0:
				lines.append("He has left us three of his cannon, one for each corner of the fort, and his ship fired a salute.")
			lines.append("We are %d now, with food for %s." % [entry["alive"], Widgets.days(entry["food"])])
			if entry["outside"] > 0:
				lines.append("%s still under canvas." % ("One of us is" if entry["outside"] == 1 else "All of us are" if entry["outside"] == entry["alive"] else "%d of us are" % entry["outside"]))
			if entry["guns"] == 0:
				lines.append("The fort was never closed, so he has taken his cannon with him.")
			lines.append("Nobody says much as the sails go up.")
			return {
				"title": "Newport sails",
				"say": "Master Hunt gave us communion yesterday, the first in this place. ".repeat(entry["hunt"]) + "Today Captain Newport sailed for England. He means to be back in twenty weeks.",
				"after": " ".join(lines),
			}
		Story.Page.PEACE:
			return {
				"title": "Word of peace",
				"say": "A man walked out of the woods today with his hands empty. We have only a few words of each other's tongue, and the rest was signs. As near as we can make out, the great chief, Powhatan, has sent him, and wants us for friends. We may sow and reap in peace. The %s will keep to it, or he will make war on them himself." % them,
				"after": "He looked at the wall and said nothing of it. They know why it is there.",
			}
	return {}

