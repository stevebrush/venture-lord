extends RefCounted
## What stage the corn in a field has got to, for drawing it.

const Building := preload("res://scripts/sim/building.gd")
const Crop := preload("res://scripts/sim/crop.gd")

## How the corn on one tile looks.
enum Look { BARE, SPROUTS, KNEE_HIGH, TALL, TASSELS, RIPE, STUBBLE }
## How far it has grown before it looks like this, as a percentage.
const GROWN := {
	Look.TASSELS: 70, Look.TALL: 42, Look.KNEE_HIGH: 18, Look.SPROUTS: 4,
}
const WHEAT_GROWN := {Look.TASSELS: 88, Look.TALL: 76, Look.KNEE_HIGH: 62, Look.SPROUTS: 4}  ## It is low all winter.
const WEEDY := 70  ## Hoeing this poor lets the weeds show.


## How the corn looks on each tile of a field, a row at a time.
static func looks(field: Building) -> Array[Look]:
	var tiles := field.sown.size() if field.is_farm() else field.rect().get_area()
	var all: Array[Look] = []
	var look := Look.BARE
	var crop := field.crop
	if crop.state == Crop.State.GROWING:
		for each: Look in GROWN:
			if look == Look.BARE and crop.days * 100 / crop.grow_days() >= (WHEAT_GROWN if crop.is_hardy() else GROWN)[each]:
				look = each
	var standing := 0
	if crop.state == Crop.State.RIPE:
		standing = ceili(crop.left * tiles / float(maxi(1, crop.size)))
		look = Look.STUBBLE
	for i in tiles:
		all.append(Look.RIPE if i >= tiles - standing else look)
	return all


static func is_weedy(field: Building) -> bool:
	return field.crop.state in [Crop.State.GROWING, Crop.State.RIPE] and field.crop.care() < WEEDY
