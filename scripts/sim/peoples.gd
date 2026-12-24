extends RefCounted
## Who a colony's neighbors can be. Real ones keep to what is known of them.
##
## The Paspahegh lived on the James River, and the English built Jamestown on their land.
## "history" is what became of them, for the player to read.
## Wowinchopunck was their weroance, or leader, in 1607, and Ocanindge the orator who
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

const PEOPLES := {
	PASPAHEGH: {
		"name": "Paspahegh", "leader": "Wowinchopunck", "speaker": "Ocanindge",
		"history": "The Paspahegh were a real people, and the English built Jamestown on their land in 1607. In August 1610 English soldiers attacked their town and burned it, and killed Wowinchopunck's wife and children, whom they had taken prisoner. He was killed fighting them the next winter, and those who were left went away.",
	},
	CHICKAHOMINY: {
		"name": "Chickahominy", "leader": "The elders", "led_by": "Eight elders, and no weroance", "home": "Up the river that has their name",
		"spares": 130, "sizes_up": false,
		"welcome": "Their towns are all along the river. No weroance rules them: eight elders speak for everyone. They grow a great deal of corn, and will sell you some for copper once the harvest is in.",
		"history": "The Chickahominy are a real people. They made a treaty of their own with the English in 1614. They lost their land in the wars that followed, but they are still here. The Chickahominy and the Eastern Chickahominy tribes live close to the river today, in Virginia.",
	},
}
