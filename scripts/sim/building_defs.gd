extends RefCounted
## What each kind of building is and costs.

const B := preload("res://scripts/sim/balance.gd")

const LANDING := "landing"
const LUMBER_CAMP := "lumber_camp"
const COOK_FIRE := "cook_fire"
const KITCHEN := "kitchen"
const FISHING_STAGE := "fishing_stage"
const WELL := "well"
const FIELD := "field"
const FARM := "farm"  ## The field of those who choose their own work: always one size, with a shed. See farms.gd.
const STOREHOUSE := "storehouse"
const BUNKHOUSE := "bunkhouse"
const HUT := "hut"
const HOUSE := "house"
const CHAPEL := "chapel"
const GRAVEYARD := "graveyard"
const HUNTING_CAMP := "hunting_camp"
const SMOKEHOUSE := "smokehouse"
const TAR_KILN := "tar_kiln"
const WATCH_HOUSE := "watch_house"
const COOPERAGE := "cooperage"
const OUTPOST := "outpost"
const DIGGINGS := "diggings"
const CLAPBOARD_YARD := "clapboard_yard"
const HOG_PEN := "hog_pen"
const PALISADE := "palisade"
const WATER_HOUSE := "water_house"
const SAIL_CHURCH := "sail_church"
const MEETING_HOUSE := "meeting_house"
const WATCHTOWER := "watchtower"
const PUBLIC_HOUSE := "public_house"
const SICK_HOUSE := "sick_house"
const SICK_TENT := "sick_tent"
const NINE_PINS := "nine_pins"
const WORKSHOP := "workshop"
const HOMESTEAD := "homestead"
const BULWARK := "bulwark"  ## At a corner of a palisade, which it goes up and comes down with.

## What the player can build, in the order it is offered.
const CAN_BUILD: Array[String] = [
	LUMBER_CAMP, COOK_FIRE, STOREHOUSE, BUNKHOUSE, HOUSE, OUTPOST, SAIL_CHURCH, CHAPEL, GRAVEYARD, WATCH_HOUSE, WELL, WATER_HOUSE, KITCHEN, FISHING_STAGE, HUNTING_CAMP, SMOKEHOUSE, COOPERAGE, FIELD, HOG_PEN, CLAPBOARD_YARD, DIGGINGS,
]

## The same, only where there is fighting. See war.gd.
const FOR_WAR: Array[String] = [PALISADE, WATCHTOWER]

## The same, only where people choose their own work, and have needs. See needs.gd and repairs.gd.
## Where a crew can have a cabin of its own to sleep in, for the most who work there. See fittings.gd.
const CABINS := {FISHING_STAGE: 6, HUNTING_CAMP: 4, LUMBER_CAMP: 12}
## How many may work in some places where people choose their own work, in place of "workers". Fishing stages and hunter's camps
## aren't among them, as more people there would only take the last of the fish and the deer.
const CREWS := {LUMBER_CAMP: 12, TAR_KILN: 8, FIELD: 8, WATCH_HOUSE: 4}  ## A farm goes by its land.
const FOR_NEEDS: Array[String] = [FARM, HUT, HOMESTEAD, MEETING_HOUSE, WORKSHOP, PUBLIC_HOUSE, NINE_PINS, SICK_TENT, SICK_HOUSE, TAR_KILN]

## What some buildings are made into where they stand, once somebody knows how. See upgrades.gd.
const BECOMES := {COOK_FIRE: KITCHEN, SICK_TENT: SICK_HOUSE, MEETING_HOUSE: CHAPEL}
## Where the sick lie.
const WARDS: Array[String] = [SICK_TENT, SICK_HOUSE]
## Where people pray, the best first, and those that do until there is a proper church. See worship.gd.
const CHURCHES: Array[String] = [CHAPEL, MEETING_HOUSE, SAIL_CHURCH]
const LESSER_CHURCHES: Array[String] = [MEETING_HOUSE, SAIL_CHURCH]

## What nobody builds there: a cook fire is made into a kitchen, a sick tent into a sick house and a meeting house into a chapel, water comes from wells, and clapboard is lumber.
## Homesteads, and cabins for those who work far out, take the place of houses. Jamestown has an old sail to pray under from the start.
const NOT_THERE: Array[String] = [KITCHEN, SICK_HOUSE, CHAPEL, SAIL_CHURCH, WATER_HOUSE, CLAPBOARD_YARD, HOUSE, FIELD]

## What stands at the water's edge. Everything else keeps back from it.
const BY_THE_WATER: Array[String] = [LANDING, FISHING_STAGE, DIGGINGS]

## What can't be turned round as it is placed: a fishing stage reaches out to its fish, a
## field has no front, and the landing place is there already.
const STAY_PUT: Array[String] = [LANDING, FIELD, FISHING_STAGE, PALISADE, BULWARK]

## Where people sleep crowded together, whoever they are. Their walls can be made better: see clapboard.gd.
const SHARED_HOMES: Array[String] = [BUNKHOUSE, HUT]

## Work that goes on once a place is built. Its people stay until they are sent
## elsewhere, except for MOVE: that is taking barrels from the landing place to a
## storehouse, and whoever does it is finished when there are no more to take.
## FARM is the same once the harvest is in, until it is time to plant again. BOARD is only
## for as long as it takes to put clapboard on the walls, or build carts at a lumber camp.
## Whoever works in one of these is inside it, and isn't drawn, where people choose their own work.
const INDOORS: Array[String] = ["kitchen", "chapel", "meeting_house", "public_house", "sick_house"]

enum Job { NONE, FELL, COOK, FISH, MOVE, FARM, BURY, HUNT, PATROL, SMOKE, SERVE, COOPER, DIG, SPLIT, BOARD, GUARD, WATER, NURSE, MEND, BREW, HERD, TEND, PINS, TAR }

## Kinds of work that someone might not be able to stand. The first three after NONE
## are hard labor.
enum Work { NONE, FELLING, BUILDING, FARMING, COOKING, FISHING, HUNTING }
const HARD_LABOR: Array[Work] = [Work.FELLING, Work.BUILDING, Work.FARMING]

## What has to happen before something can be built: nothing, having seed corn, someone
## dying, the colony being in TROUBLE for want of it or London ordering it, and then the
## engineer having PLANS for it. GOLD is a ship waiting to be loaded with it. LATER is for what has no use in the game yet.
## TOLD is an adviser bringing it up, when it takes no engineer. RAID is a few of the neighbors shooting or robbing.
## WAR is trouble with the neighbors. HOGS is having some. SPRING is knowing of clean water to fetch.
## CARD is somebody off a ship who knows how, in Survival, and STORE a storehouse. See cards.gd.
## SHIP is one that hasn't come yet, at Jamestown. See OPENS in voyages.gd.
enum Unlock { NONE, SEED, DEATH, LATER, TROUBLE, PLANS, GOLD, SHIP, TOLD, WAR, HOGS, SPRING, RAID, CARD, RANK, SAILING }

## timber: loads it costs, which the colony must have before starting. work: person-ticks to build.
## workers: how many people it takes to start it. If it loses some later, the rest
## carry on. workers_fewest: only for what can be done with fewer, if the player
## likes or has no more. The work is the same, so it takes them longer.
## tool: what each person needs to work here once it is built, if anything.
## job: what people do here once it is built. skill: who is best sent here.
## staff: how many can work here once it is built, where that is fewer than it takes to build,
## and staff_skill: who is best then. One is enough.
## hearth: how much wood it burns in winter to keep warm, as a percentage of a bunkhouse.
## keeps: goods stored here. slots: how many barrels and tools it holds, or -1 for no
## limit. covered: keeps food dry. homes: people it houses. open: people can
## still walk across it once it is done. unlock: what it waits for.
## study: how many days the engineer needs to work out how to make one. See research.gd.
## Where people cook, cook_ticks: work for each barrel. barrel_meals: what it makes of one.
## most_meals: how many it can have ready. load_barrels: what it cooks over a load of wood.
const DEFS := {
	LANDING: {
		"name": "Landing place",
		"size": Vector2i(2, 2),
		"timber": 0,
		"work": 0,
		"workers": 1000,  # Everyone there is.
		"workers_fewest": 1,
		"job": Job.MOVE,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.TIMBER, B.Good.CATCH, B.Good.FOOD, B.Good.CORN, B.Good.VEGETABLES, B.Good.WHEAT, B.Good.SEED, B.Good.BAD, B.Good.BAD_CATCH, B.Good.BAD_CORN, B.Good.AXE, B.Good.HOOKS, B.Good.MUSKET],
		"slots": -1,
		"covered": false,
		"homes": 0,
	},
	LUMBER_CAMP: {
		"name": "Lumber camp",
		"size": Vector2i(2, 2),
		"timber": 0,  # So that there is always a way to get more.
		"work": B.TICKS_PER_DAY / 4,
		"workers": 5,
		"job": Job.FELL,
		"tool": B.Good.AXE,
		"skill": B.Skill.WOODSMAN,
		"keeps": [B.Good.TIMBER],
		"slots": 0,
		"covered": false,
		"homes": 0,
	},
	COOK_FIRE: {
		"name": "Cook fire",
		"size": Vector2i(3, 2),  # As a kitchen, which it can be made into.
		"timber": 10,
		"work": 2 * B.TICKS_PER_DAY,
		"workers": 4,
		"job": Job.COOK,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.CATCH, B.Good.FOOD, B.Good.CORN, B.Good.VEGETABLES, B.Good.WHEAT, B.Good.BAD, B.Good.BAD_CATCH, B.Good.BAD_CORN],
		"slots": 12,
		"covered": false,
		"homes": 0,
		"cook_ticks": B.COOK_TICKS,
		"barrel_meals": B.MEALS_PER_BARREL,
		"most_meals": B.MOST_MEALS,
		"load_barrels": B.BARRELS_PER_LOAD,
	},
	# A cellar with bread ovens in its walls, by the well. See kitchens.gd.
	KITCHEN: {
		"name": "Kitchen",
		"study": 20,
		"size": Vector2i(3, 2),
		"timber": 35,
		"work": 100 * B.TICKS_PER_DAY,
		"workers": 6,
		"workers_fewest": 4,
		"job": Job.COOK,
		"skill": B.Skill.BAKER,
		"keeps": [B.Good.CATCH, B.Good.FOOD, B.Good.CORN, B.Good.VEGETABLES, B.Good.WHEAT, B.Good.BAD, B.Good.BAD_CATCH, B.Good.BAD_CORN],
		"slots": 24,
		"covered": true,
		"homes": 0,
		"cook_ticks": B.OVEN_TICKS,
		"barrel_meals": B.OVEN_MEALS,
		"most_meals": B.MOST_OVEN_MEALS,
		"load_barrels": B.OVEN_BARRELS_PER_LOAD,
	},
	FISHING_STAGE: {
		"name": "Seine landing",
		"size": Vector2i(2, 2),
		"timber": 15,
		"work": 20 * B.TICKS_PER_DAY,
		"workers": 6,
		"job": Job.FISH,
		"tool": B.Good.HOOKS,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.CATCH],
		"slots": 9,
		"covered": false,
		"homes": 0,
	},
	STOREHOUSE: {
		"name": "Storehouse",
		"size": Vector2i(3, 2),
		"timber": 40,
		"work": 250 * B.TICKS_PER_DAY,
		"workers": 40,
		"workers_fewest": 10,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [B.Good.CATCH, B.Good.FOOD, B.Good.CORN, B.Good.VEGETABLES, B.Good.WHEAT, B.Good.SEED, B.Good.BAD, B.Good.BAD_CATCH, B.Good.BAD_CORN, B.Good.AXE, B.Good.HOOKS, B.Good.MUSKET],
		"slots": 200,
		"covered": true,
		"homes": 0,
	},
	WELL: {
		"name": "Well",
		"study": 14,
		"size": Vector2i(2, 2),
		"timber": 10,  # To shore up the shaft, and for the frame over it.
		"work": 40 * B.TICKS_PER_DAY,
		"workers": 10,
		"workers_fewest": 4,
		"job": Job.NONE,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
	},
	# Casks under a thatched roof, which its people fill from a spring or a well. See water_house.gd.
	WATER_HOUSE: {
		"name": "Water house",
		"size": Vector2i(2, 1),
		"timber": 8,
		"work": 10 * B.TICKS_PER_DAY,
		"workers": 12,
		"workers_fewest": 2,
		"job": Job.WATER,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.SPRING,
	},
	FARM: {
		"name": "Field",
		"size": Vector2i(2, 2),
		"timber": 24,  # With the fence round its first field.
		"work": 24 * B.TICKS_PER_DAY,
		"workers": 8,
		"workers_fewest": 1,
		"job": Job.FARM,
		"skill": B.Skill.CARPENTER,
		"keeps": [B.Good.CORN, B.Good.VEGETABLES, B.Good.WHEAT],
		"slots": -1,
		"covered": true,
		"homes": 0,
	},
	FIELD: {
		"name": "Field",
		"size": Vector2i(4, 4),
		"timber": 0,
		"work": 20 * B.TICKS_PER_DAY,
		"workers": 5,
		"job": Job.FARM,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.CORN, B.Good.VEGETABLES, B.Good.WHEAT, B.Good.SEED],
		"slots": -1,
		"covered": false,
		"unlock": Unlock.SEED,
		"homes": 0,
		"open": true,
	},
	# Mud and stud, like the one dug up in James Fort: about 18 feet by 54, for 20 to 40 men.
	BUNKHOUSE: {
		"name": "Bunkhouse",
		"size": Vector2i(4, 2),
		"timber": 45,
		"work": 200 * B.TICKS_PER_DAY,
		"workers": 12,
		"workers_fewest": 4,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 30,
		"hearth": 100,
	},
	# What people put up in the autumn of 1607: stakes and clay under a roof of thatch. It is as good to sleep in as a
	# bunkhouse and dearer for each of them, but sickness goes round among eight and not among thirty.
	HUT: {
		"name": "Thatched hut",
		"size": Vector2i(2, 2),
		"timber": 18,
		"work": 45 * B.TICKS_PER_DAY,
		"workers": 6,
		"workers_fewest": 2,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 8,
		"hearth": 35,
	},
	# A house in one corner of a garden, which people can walk through. Only the couple whose it is builds it or
	# works there. See homesteads.gd.
	HOMESTEAD: {
		"name": "Homestead",
		"size": Vector2i(4, 4),
		"timber": 20,
		"work": 30 * B.TICKS_PER_DAY,
		"workers": 2,
		"job": Job.TEND,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 2,
		"open": true,
	},
	# Framed timber with a corn loft under the roof, like the two rows Hamor described, which
	# were built in 1611. What is in the loft is the household's, so it keeps nothing for the
	# colony. See households.gd.
	HOUSE: {
		"name": "House",
		"study": 20,
		"size": Vector2i(2, 2),
		"timber": 30,
		"work": 80 * B.TICKS_PER_DAY,
		"workers": 6,
		"workers_fewest": 2,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 6,
		"hearth": 40,
	},
	# The first church of 1607: an old sail hung between trees to keep off the sun, rails for walls,
	# logs to sit on, and a bar of wood nailed to two trees for a pulpit. See worship.gd.
	SAIL_CHURCH: {
		"name": "Sail church",
		"size": Vector2i(2, 2),
		"timber": 4,
		"work": 4 * B.TICKS_PER_DAY,
		"workers": 4,
		"workers_fewest": 1,
		"staff": 1,
		"staff_skill": B.Skill.CHAPLAIN,
		"job": Job.SERVE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"open": true,
		"homes": 0,
		"unlock": Unlock.TOLD,
	},
	# What came after it in the summer of 1607: "a homely thing like a barn", covered with rafts, sedge and earth. Half its ground is a yard, and it and is made into a chapel where it stands.
	MEETING_HOUSE: {
		"name": "Meeting house",
		"size": Vector2i(5, 2),
		"timber": 12,
		"work": 30 * B.TICKS_PER_DAY,
		"workers": 8,
		"workers_fewest": 2,
		"staff": 1,
		"staff_skill": B.Skill.CHAPLAIN,
		"job": Job.SERVE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 0,
	},
	# The "pretty chapel" of 1608, which Strachey saw in 1610: 64 feet by 24 as dug up,
	# with cedar pews, broad windows that shut, and two bells at the west end. See
	# worship.gd.
	CHAPEL: {
		"name": "Chapel",
		"study": 20,
		"size": Vector2i(5, 2),
		"timber": 40,
		"work": 160 * B.TICKS_PER_DAY,
		"workers": 12,
		"workers_fewest": 4,
		"staff": 2,
		"staff_skill": B.Skill.CHAPLAIN,
		"job": Job.SERVE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 0,
	},
	# A bench, a saw pit, and ladders. See repairs.gd.
	WORKSHOP: {
		"name": "Carpenter's workshop",
		"size": Vector2i(3, 2),
		"timber": 20,
		"work": 30 * B.TICKS_PER_DAY,
		"workers": 8,
		"workers_fewest": 2,
		"staff": 4,
		"staff_skill": B.Skill.CARPENTER,
		"job": Job.MEND,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 0,
	},
	# Mud and stud with a big hearth, and a leafy bush on a pole over the door, as English alehouses had. See public_house.gd.
	PUBLIC_HOUSE: {
		"name": "Public house",
		"size": Vector2i(3, 2),
		"timber": 25,
		"work": 60 * B.TICKS_PER_DAY,
		"workers": 10,
		"workers_fewest": 2,
		"staff": 2,
		"staff_skill": B.Skill.NONE,
		"job": Job.BREW,
		"skill": B.Skill.CARPENTER,
		"keeps": [B.Good.WHEAT],
		"slots": 3,
		"covered": true,
		"homes": 0,
	},
	# A bowling alley under the sky, with benches. See nine_pins.gd.
	NINE_PINS: {
		"name": "Nine-pin court",
		"size": Vector2i(5, 3),
		"timber": 12,
		"work": 20 * B.TICKS_PER_DAY,
		"workers": 6,
		"workers_fewest": 2,
		"staff": 1,
		"staff_skill": B.Skill.NONE,
		"job": Job.PINS,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"open": true,
	},
	# Somewhere for the sick to lie away from everyone else, and no more than that. It is made into a sick house. See upgrades.gd.
	SICK_TENT: {
		"name": "Sick tent",
		"size": Vector2i(2, 2),
		"timber": 6,
		"work": 6 * B.TICKS_PER_DAY,
		"workers": 4,
		"workers_fewest": 1,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
	},
	# A long room of beds. In 1611 they built one at Henrico with eighty of them. See needs.gd.
	SICK_HOUSE: {
		"name": "Sick house",
		"size": Vector2i(2, 2),
		"timber": 30,
		"work": 70 * B.TICKS_PER_DAY,
		"workers": 10,
		"workers_fewest": 2,
		"staff": 4,
		"staff_skill": B.Skill.NONE,
		"job": Job.NURSE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 0,
	},
	# Inside the fort, as the Company wanted, so that the neighbors would not see how
	# many had died. See burial.gd.
	GRAVEYARD: {
		"name": "Graveyard",
		"size": Vector2i(3, 3),
		"timber": 5,
		"work": 2 * B.TICKS_PER_DAY,
		"workers": 4,
		"workers_fewest": 1,
		"job": Job.BURY,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.DEATH,
		"open": true,
	},
	# A lean-to with a fire and racks for the meat. See hunting.gd.
	HUNTING_CAMP: {
		"name": "Hunter's camp",
		"size": Vector2i(2, 2),
		"timber": 8,
		"work": 3 * B.TICKS_PER_DAY,
		"workers": 4,
		"job": Job.HUNT,
		"tool": B.Good.MUSKET,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.CATCH],
		"slots": 6,
		"covered": false,
		"homes": 0,
	},
	# A tight little house with a slow fire on its floor, and the catch hung in the smoke.
	# See smoking.gd.
	SMOKEHOUSE: {
		"name": "Smokehouse",
		"study": 10,
		"size": Vector2i(2, 2),
		"timber": 20,
		"work": 15 * B.TICKS_PER_DAY,
		"workers": 3,
		"job": Job.SMOKE,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.CATCH, B.Good.FOOD],
		"slots": 12,
		"covered": true,
		"homes": 0,
	},
	# A mound of turf over a slow fire of pine, with the tar run off into barrels. Samples went home in 1608. See exports.gd.
	TAR_KILN: {
		"name": "Tar kiln",
		"size": Vector2i(2, 2),
		"timber": 15,
		"work": 10 * B.TICKS_PER_DAY,
		"workers": 4,
		"workers_fewest": 1,
		"job": Job.TAR,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
	},
	# An open workshop, with a cooper's bench and casks. See coopering.gd.
	COOPERAGE: {
		"name": "Cooperage",
		"study": 10,
		"size": Vector2i(2, 2),
		"timber": 20,
		"work": 12 * B.TICKS_PER_DAY,
		"workers": 3,
		"job": Job.COOPER,
		"skill": B.Skill.COOPER,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 0,
	},
	# Barrels in the open, inside a ring of tents. In 1609 the colony lived in parties sent
	# out like this, down the river and at the falls. See outposts.gd.
	OUTPOST: {
		"name": "Outpost",
		"size": Vector2i(3, 2),
		"timber": 20,
		"work": 24 * B.TICKS_PER_DAY,
		"workers": 12,
		"workers_fewest": 4,
		"job": Job.MOVE,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.CATCH, B.Good.FOOD, B.Good.CORN, B.Good.VEGETABLES, B.Good.WHEAT, B.Good.SEED, B.Good.BAD, B.Good.BAD_CATCH, B.Good.BAD_CORN],
		"slots": 60,
		"covered": false,
		"homes": 0,
	},
	# Chopping blocks, where men split lumber into boards. See clapboard.gd.
	CLAPBOARD_YARD: {
		"name": "Clapboard yard",
		"size": Vector2i(3, 2),
		"timber": 4,
		"work": 4 * B.TICKS_PER_DAY,
		"workers": 15,
		"workers_fewest": 4,
		"job": Job.SPLIT,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.TOLD,
		"open": true,
	},
	# Rails round a patch of mud, with a low shelter. Nobody has to work there, but where people choose
	# their own work somebody keeps them (Building.has_keeper). See hogs.gd.
	HOG_PEN: {
		"name": "Hog pen",
		"size": Vector2i(3, 3),
		"timber": 12,
		"work": 8 * B.TICKS_PER_DAY,
		"workers": 4,
		"workers_fewest": 1,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.HOGS,
	},
	# Pits by the water, where refiners look for gold. See mining.gd.
	DIGGINGS: {
		"name": "Diggings",
		"size": Vector2i(2, 2),
		"timber": 0,
		"work": B.TICKS_PER_DAY / 4,
		"workers": 15,
		"workers_fewest": 4,
		"job": Job.DIG,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.GOLD,
		"open": true,
	},
	# A small house for the watch, with the stocks before it. See discipline.gd.
	WATCH_HOUSE: {
		"name": "Watch house",
		"study": 14,
		"size": Vector2i(2, 2),
		"timber": 15,
		"work": 4 * B.TICKS_PER_DAY,
		"workers": 3,
		"job": Job.PATROL,
		"tool": B.Good.MUSKET,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": true,
		"homes": 0,
	},
	# A round platform at the corner of a palisade, for men with matchlocks. See palisade.gd.
	BULWARK: {
		"name": "Bulwark",
		"size": Vector2i(1, 1),
		"timber": 6,
		"work": 12 * B.TICKS_PER_DAY,
		"workers": 6,
		"workers_fewest": 1,
		"job": Job.GUARD,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.WAR,
	},
	# A platform on tall posts, for men with matchlocks out along a path. It is no use against hundreds, who burn it.
	# See ambush.gd and fighting.gd.
	WATCHTOWER: {
		"name": "Watchtower",
		"size": Vector2i(1, 1),
		"timber": 8,
		"work": 8 * B.TICKS_PER_DAY,
		"workers": 4,
		"workers_fewest": 2,
		"job": Job.GUARD,
		"skill": B.Skill.NONE,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.RAID,
	},
	# A wall of logs, whose cost goes by its length. See palisade.gd.
	PALISADE: {
		"name": "Palisade",
		"size": Vector2i(1, 1),
		"timber": 1,
		"work": B.TICKS_PER_DAY,
		"workers": 40,
		"workers_fewest": 1,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"slots": 0,
		"covered": false,
		"homes": 0,
		"unlock": Unlock.WAR,
		"open": true,
	},
}


## The cells a kind of building covers, turned this many quarters of the way round.
static func size_of(kind: String, facing := 0) -> Vector2i:
	var size: Vector2i = DEFS[kind]["size"]
	return Vector2i(size.y, size.x) if facing % 2 == 1 and can_turn(kind) else size


static func can_turn(kind: String) -> bool:
	return kind not in STAY_PUT
