extends RefCounted
## Who a colony's neighbors can be. The real ones, at Jamestown, keep to what is known of them.
##
## The Paspahegh lived on the James River, and the English built Jamestown on their land.
## "history" is what became of them, for the player to read.
## Wowinchopunck was their weroance, or leader, in 1607, and Okaning the orator who
## spoke for him in 1609.
##
## The Chickahominy lived along the river of that name. They had elders and no weroance, were
## not under Powhatan as the rest were, and sold John Smith corn by the boatload in November 1607.
##
## For those past the edge of the map, "welcome" is what is said when they are met, "spares" is
## how much corn they have to sell, in percent of what the Paspahegh do, and "sizes_up" is
## whether they ask more of the hungry.

const PASPAHEGH := "paspahegh"
const CHICKAHOMINY := "chickahominy"

## Those of Survival are made up, on land that is made up too. The settlers call them after where they
## live, as nobody should be taken for a real people who isn't. They have no "history", and
## nobody's name is told.
const BY_A_RIVER: Array[String] = ["blackwater", "cedar_river", "broad_creek", "stony_river"]
const BY_THE_WOODS: Array[String] = ["tall_pines", "long_ridge", "great_meadow", "cedar_point"]

const PEOPLES := {
	"blackwater": {"name": "Blackwater people", "leader": "Their leader", "speaker": "Their speaker"},
	"cedar_river": {"name": "Cedar River people", "leader": "Their leader", "speaker": "Their speaker"},
	"broad_creek": {"name": "Broad Creek people", "leader": "Their leader", "speaker": "Their speaker"},
	"stony_river": {"name": "Stony River people", "leader": "Their leader", "speaker": "Their speaker"},
	"tall_pines": {"name": "Tall Pines people", "leader": "Their leader", "speaker": "Their speaker"},
	"long_ridge": {"name": "Long Ridge people", "leader": "Their leader", "speaker": "Their speaker"},
	"great_meadow": {"name": "Great Meadow people", "leader": "Their leader", "speaker": "Their speaker"},
	"cedar_point": {"name": "Cedar Point people", "leader": "Their leader", "speaker": "Their speaker"},
	PASPAHEGH: {
		"name": "Paspahegh", "leader": "Wowinchopunck", "speaker": "Okaning",
		"history": "The Paspahegh were a real people, and the English built Jamestown on their land in 1607. In August 1610 English soldiers attacked their town and burned it, and killed Wowinchopunck's wife and children, whom they had taken prisoner. The next winter he was run through with a sword near the fort, and is thought to have died. His people killed some 20 of the English guard in return. Then those who were left went away.",
	},
	CHICKAHOMINY: {
		"name": "Chickahominy", "leader": "The elders", "led_by": "Eight elders, and no weroance", "home": "Up the river that has their name",
		"spares": 130, "sizes_up": false,
		"welcome": "Their towns are all along the river. No weroance rules them: eight elders speak for everyone. They grow a great deal of corn, and will sell you some for copper once the harvest is in.",
		"history": "The Chickahominy are a real people. They made a treaty of their own with the English in 1614. They lost their land in the wars that followed, but they are still here. The Chickahominy and the Eastern Chickahominy tribes live close to the river today, in Virginia.",
	},
}
