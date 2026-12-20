extends RefCounted
## What each kind of building is and costs.

const B := preload("res://scripts/sim/balance.gd")

const LANDING := "landing"
const LUMBER_CAMP := "lumber_camp"
const COOK_FIRE := "cook_fire"
const FISHING_STAGE := "fishing_stage"
const TRADING_POST := "trading_post"
const WELL := "well"
const FIELD := "field"
const STOREHOUSE := "storehouse"
const COTTAGE := "cottage"
const CHURCH := "church"
## Not a building. It only says how many can go exploring, so that people are
## chosen for it as they are for anything else.
const PARTY := "party"

## What the player can build, in the order it is offered.
const CAN_BUILD: Array[String] = [
	LUMBER_CAMP, STOREHOUSE, COOK_FIRE, COTTAGE, CHURCH, WELL, FISHING_STAGE, TRADING_POST, FIELD,
]

## Work that goes on once a place is built. Its people stay until they are sent
## elsewhere, except for MOVE: that is taking barrels from the landing place to a
## storehouse, and whoever does it is finished when there are no more to take.
## FARM is the same once the harvest is in, until it is time to plant again.
enum Job { NONE, FELL, COOK, FISH, MOVE, TRADE, FARM }

## Kinds of work that someone might not be able to stand. The first three after NONE
## are hard labor.
enum Work { NONE, FELLING, BUILDING, FARMING, COOKING, FISHING }
const HARD_LABOR: Array[Work] = [Work.FELLING, Work.BUILDING, Work.FARMING]

## What has to happen before something can be built: nothing, explorers finding
## fish or the neighbors' town, seed corn being bought, a storehouse, people eating
## cold food or tasting foul water. LATER is for what has no use in the game yet.
## Until then it isn't offered at all, so the player meets each problem before
## its answer.
enum Unlock { NONE, FISH, TOWN, SEED, STOREHOUSE, COLD_FOOD, BAD_WATER, LATER }

## timber: loads it costs, which the colony must have before starting. work: person-ticks to build.
## workers: how many people it takes to start it. If it loses some later, the rest
## carry on. workers_fewest: only for what can be done with fewer, if the player
## likes.
## job: what people do here once it is built. skill: who is best sent here.
## keeps: goods stored here. food_capacity: barrels it holds, or -1 for no
## limit. covered: keeps food dry. homes: people it houses. open: people can
## still walk across it once it is done. unlock: what it waits for.
const DEFS := {
	LANDING: {
		"name": "Landing place",
		"size": Vector2i(2, 2),
		"timber": 0,
		"work": 0,
		"workers": 10,
		"workers_fewest": 1,
		"job": Job.MOVE,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.TIMBER, B.Good.FOOD, B.Good.CORN, B.Good.SEED],
		"food_capacity": -1,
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
		"skill": B.Skill.WOODSMAN,
		"keeps": [B.Good.TIMBER],
		"food_capacity": 0,
		"covered": false,
		"homes": 0,
	},
	COOK_FIRE: {
		"name": "Cook fire",
		"size": Vector2i(2, 2),
		"timber": 10,
		"work": 2 * B.TICKS_PER_DAY,
		"workers": 4,
		"job": Job.COOK,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.FOOD, B.Good.CORN],
		"food_capacity": 12,
		"covered": false,
		"unlock": Unlock.COLD_FOOD,
		"homes": 0,
	},
	FISHING_STAGE: {
		"name": "Fishing stage",
		"size": Vector2i(2, 2),
		"timber": 15,
		"work": 20 * B.TICKS_PER_DAY,
		"workers": 6,
		"job": Job.FISH,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.FOOD],
		"food_capacity": 9,
		"covered": false,
		"unlock": Unlock.FISH,
		"homes": 0,
	},
	STOREHOUSE: {
		"name": "Storehouse",
		"size": Vector2i(3, 2),
		"timber": 40,
		"work": 250 * B.TICKS_PER_DAY,
		"workers": 40,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [B.Good.FOOD, B.Good.CORN, B.Good.SEED],
		"food_capacity": 200,
		"covered": true,
		"homes": 0,
	},
	WELL: {
		"name": "Well",
		"size": Vector2i(2, 2),
		"timber": 0,
		"work": 40 * B.TICKS_PER_DAY,
		"workers": 10,
		"job": Job.NONE,
		"skill": B.Skill.NONE,
		"keeps": [],
		"food_capacity": 0,
		"covered": false,
		"unlock": Unlock.BAD_WATER,
		"homes": 0,
	},
	TRADING_POST: {
		"name": "Trading post",
		"size": Vector2i(2, 2),
		"timber": 20,
		"work": 30 * B.TICKS_PER_DAY,
		"workers": 4,
		"job": Job.TRADE,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.FOOD, B.Good.SEED],
		"food_capacity": -1,
		"covered": true,
		"unlock": Unlock.TOWN,
		"homes": 0,
	},
	FIELD: {
		"name": "Corn field",
		"size": Vector2i(4, 4),
		"timber": 0,
		"work": 20 * B.TICKS_PER_DAY,
		"workers": 5,
		"job": Job.FARM,
		"skill": B.Skill.NONE,
		"keeps": [B.Good.CORN, B.Good.SEED],
		"food_capacity": -1,
		"covered": false,
		"unlock": Unlock.SEED,
		"homes": 0,
		"open": true,
	},
	COTTAGE: {
		"name": "Cottage",
		"size": Vector2i(2, 2),
		"timber": 20,
		"work": 80 * B.TICKS_PER_DAY,
		"workers": 8,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"food_capacity": 0,
		"covered": true,
		"unlock": Unlock.STOREHOUSE,
		"homes": 10,
	},
	CHURCH: {
		"name": "Church",
		"size": Vector2i(3, 2),
		"timber": 30,
		"work": 120 * B.TICKS_PER_DAY,
		"workers": 20,
		"job": Job.NONE,
		"skill": B.Skill.CARPENTER,
		"keeps": [],
		"food_capacity": 0,
		"covered": true,
		"unlock": Unlock.STOREHOUSE,
		"homes": 0,
	},
	PARTY: {
		"name": "Exploring party",
		"size": Vector2i.ONE,
		"timber": 0,
		"work": 0,
		"workers": 40,
		"workers_fewest": 10,
		"job": Job.NONE,
		"skill": B.Skill.NONE,
		"keeps": [],
		"food_capacity": 0,
		"covered": false,
		"homes": 0,
	},
}
