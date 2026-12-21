extends RefCounted
## Who a colony's neighbors can be. Real ones keep to what is known of them.
##
## The Paspahegh lived on the James River, and the English built Jamestown on their land.
## "history" is what became of them, for the player to read.
## Wowinchopunck was their weroance, or leader, in 1607, and Ocanindge the orator who
## spoke for him in 1609.

const PASPAHEGH := "paspahegh"

const PEOPLES := {
	PASPAHEGH: {
		"name": "Paspahegh", "leader": "Wowinchopunck", "speaker": "Ocanindge",
		"history": "The Paspahegh were a real people, and the English built Jamestown on their land in 1607. In August 1610 English soldiers attacked their town and burned it, and killed Wowinchopunck's wife and children, whom they had taken prisoner. He was killed fighting them the next winter, and those who were left went away.",
	},
}
