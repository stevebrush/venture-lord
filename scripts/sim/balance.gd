extends RefCounted
## Every tunable number in the simulation, in one place.

## FOOD is what the player reads as provisions: what the ships bring, and what has been smoked. CORN is
## grown or had from the neighbors. BAD is provisions that have gone bad, and the two after CATCH are the
## same for that and for corn. HOOKS are what one person needs to fish with.
enum Good { NONE, TIMBER, FOOD, CORN, SEED, WATER, BAD, AXE, HOOKS, BODY, MUSKET, CATCH, BAD_CATCH, BAD_CORN, VEGETABLES, WHEAT, STUMP }
enum Skill { NONE, CARPENTER, WOODSMAN, CHAPLAIN, BAKER, COOPER }

## Time. The calendar and walking speed are deliberately not to scale: people
## move at a pace that is pleasant to watch while the days go by.
const TICKS_PER_DAY := 160
const SECONDS_PER_DAY := 13.5  ## At normal speed. The sim itself doesn't use it. See pace.gd.
const START_YEAR := 1607
const START_MONTH := 5
const START_DAY := 14  ## The day that the men of 1607 went ashore at Jamestown.

## Starting party and stores.
const START_SETTLERS := 100
## Barrels. When Newport sailed there was enough for thirteen weeks and a half, wrote
## Wingfield, the first president. This lasts about as long, with what they catch.
const START_FOOD := 260
## Loads, from the ship. Enough for a storehouse, but not for a cook fire as well.
const START_LUMBER := 45
const DISMANTLE_RETURNS := 50  ## Percent of a building's lumber.
const LOADS_EACH := 4  ## How much there is to carry off for each person sent to take a building down.
const TEARS_DOWN := 4  ## Times as fast as the same people would build it.
const START_COPPER := 60  ## Pieces, for trading. Only England can send more.
const START_AXES := 20  ## Only England can send more. One per person at a camp.
const START_HOOKS := 24  ## The same, for people at fishing stages. Enough for four of those.
const START_MUSKETS := 12  ## For hunters. Most were for war, and are not counted.
const START_SKILLS := {Skill.CARPENTER: 8, Skill.WOODSMAN: 10}

## Ships from England. Days until the first comes, which is from 20 December to 15
## February, and from one sailing to the next arriving.
const FIRST_SHIP := Vector2i(220, 277)
const NEXT_SHIP := Vector2i(95, 135)
const SHIP_UNSURE := 6  ## It is expected to within a day either way for each of these to go.
const SHIP_NEWS := 60  ## Days beforehand that people begin to talk of it.
const SHIP_STAYS := 10  ## Days.
## The same in Survival, where small ships come often: the first about 80 days after the landing, and then one every 50 or
## so, until this many have come. After that it is about every 75. What each brings goes by what London thinks, and whether the colony has got any further. See ranks.gd.
const OFTEN_FIRST := Vector2i(76, 82)
const OFTEN_NEXT := Vector2i(36, 41)
const OFTEN_LATER := Vector2i(60, 66)
const OFTEN_UNTIL := 6
const OFTEN_CARGO := {
	"food": [50, 80, 120, 150], "axes": [0, 1, 2, 3], "hooks": [0, 0, 0, 0], "muskets": [0, 0, 0, 0],
	"copper": [4, 8, 14, 18], "people": [2, 3, 4, 6],
}
const OFTEN_BIGGER := 150  ## Percent of that, once they come less often.
const OFTEN_WEIGHS := 60  ## Percent of what London would make of things otherwise, as they write so often,
const OFTEN_FADES := 25  ## and of the way back to the usual, from one letter to the next.
const OFTEN_RATS := 1  ## What come to a store in a day, and percent that they breed.
## What the first brings, and then what each brings for having carried out none of the
## orders, 1, 2, 3 or all 4.
const FIRST_CARGO := {"food": 400, "axes": 10, "hooks": 6, "muskets": 6, "copper": 40, "people": 20}
const CARGO := {
	"food": [150, 225, 300, 375, 450], "axes": [0, 5, 5, 10, 10], "hooks": [0, 3, 6, 6, 12], "muskets": [0, 2, 4, 4, 8],
	"copper": [10, 20, 30, 40, 60], "people": [5, 8, 12, 16, 20],
}
## Families come from this ship on: one newcomer in so many is a woman, with her husband.
## The first two came to Jamestown with the second supply, in 1608.
const FAMILIES_FROM := 2
const WIVES_SENT := 5
const CARPENTERS_SENT := 12  ## One newcomer in this many.
const WOODSMEN_SENT := 10
const BAKERS_SENT := 20  ## So one with each ship. None came with the first settlers.
const ORDER_FIELDS := 4
const ORDER_REGARD := 55  ## Friendly, or better.
const ORDER_HARVEST := 140
const ORDER_STORES := 100
const ORDER_ORE := 20  ## Loads of what might be gold.
## At Jamestown, the percent of a voyage's goods that comes to a governor who carried out no
## orders, and how much more for each that was. See voyages.gd.
const VOYAGE_LEAST := 60
const VOYAGE_FOR_AN_ORDER := 10
const SAILORS_EAT := 1  ## Barrels a day, while a ship waits to be loaded. There were about forty.
const ORE_TICKS := 8 * TICKS_PER_DAY  ## For one person to dig a load.
const LUMBER_FOR_ONE := 10  ## Loads sent home for each point of London's good opinion.
const FOR_LUMBER := 4  ## At most.
const CEDAR := 20  ## Loads of lumber that the Phoenix would be glad of.
const FOR_CEDAR := 5  ## If she gets them all.
## The sailors of the second supply trade for the colony's tools. Each day so many in a thousand
## of those there are go to them, or WATCHED_LEAK percent of that if it is forbidden and there
## is a watch. TOOL_BUYS is the barrels that come ashore for each.
const TOOLS_LEAK := 18
const WATCHED_LEAK := 20
const TOOL_BUYS := 1
const TRADE_TOLD := 7  ## Days between one count of what is gone and the next.
const BOARDS_FROM := 140  ## The day that someone brings up clapboard at Jamestown: 1 October.
const BOARDS_FROM_ELSEWHERE := 30
const WARN_TOOLS := 2  ## Tools gone before an adviser speaks of it.
const AGAINST_HURRY := -5  ## For sending a ship home before she had done what she came for.
## Hogs. See hogs.gd. Each breeds so many of these parts of another in a day, so that 3 are 60 in
## a year and a half. With no pen, one strays in every HOG_STRAYS days.
const HOGS_BREED := 55
const HOGS_BREED_OFTEN := 200  ## The same in Survival, where 3 fill a pen in about two months.
## And all of this is only so there, where they are kept to clear ground and make it rich.
const HOGS_IN_ONE_PEN := 10
const HOGS_FEWEST := 2  ## Nobody takes the last of them.
const PUBLIC_HOUSE_FOOD := 10  ## Barrels, to open its doors with.
const HOG_PEN_FOOD := 10  ## Barrels, to get them used to coming home.
const HOGS_ROAM := 25.0  ## Cells from the pen.
const HOGS_ROOT := 400  ## What a patch takes. A full pen does 10 of it in a day, and a few hogs about 5.
const HOGS_NEED_GROUND := 12  ## Cells of a patch, of 16, that have to be good for it.
const HOGS_PORK := 40  ## Days of one hog foraging that come to a barrel.
const HOGS_LEFT := 3  ## Sows that Newport leaves behind as he sails, at Jamestown.
const HOGS_BREED_FROM := 140  ## 1 October 1607. They came ashore thin from the voyage.
const HOG_WHOLE := 10000
const HOGS_IN_PEN := 30
const HOG_STRAYS := 20
const HOG_BARRELS := 2  ## Of pork, salted down.
const HOG_THEFT := 12  ## Chances in a hundred each day that one is stolen, if everyone is hungry.
const HOGS_RAIDED := 34  ## Percent that raiders kill, if they have their way.
const AGAINST_DIRT := -4  ## For sending home worthless ore.

## The fire of the first winter. See fire.gd.
const FIRE_AFTER := Vector2i(4, 10)  ## Days after the first ship, for the first hard frost or else at last.
## Days after the first ship from which each of the rest comes, one at a time. See arrival.gd.
const REBUILD_BY := 14  ## If nothing has burned.
const GOLD_FROM := 20
const SMOKE_FROM := 32
const STEP_LASTS := 7  ## At least, before the land is cleared for corn, from the start of the month
const CLEARING_FROM := 3
const COPPER_HOLDS := 10  ## Days from the smoke until her sailors begin to spoil the price of copper.
const FIRE_JUMPS := 1  ## Cells, so only to a roof right beside it.
const FIRE_BLOWN := 3  ## The same for that fire, in the wind and frost.
const FIRE_CATCHES := TICKS_PER_DAY / 4  ## From one roof to the next.
const GREAT_FIRE_CATCHES := TICKS_PER_DAY / 14  ## The same for the great one, so that the player sees it cross the town.
const FIRE_LASTS := TICKS_PER_DAY
const FIRE_HANDS := 25  ## People to keep one roof wet,
const GREAT_FIRE_AFTER := 5  ## Days after the first supply, as in 1608, where the opening is told as a story.
const GREAT_FIRE_BLOWN := 6  ## Cells it jumps, so that only what stands well apart is out of its reach.
const GREAT_FIRE_HANDS := 50  ## People to keep one roof wet in that, so that about three can be saved, as were.
const GREAT_FIRE_TO_WALL := 6  ## Cells from what burns to the logs of the palisade that go with it.
const FIRE_HOOKS := 10  ## or to carry out what is in it and pull it down, so that nothing is there to burn.
const SAILORS_FELL := 3  ## Loads of lumber that they cut each day after the great fire.
const SAILORS_BUILD := 20  ## Days' work that Newport's sailors do each day on what they are asked to build.
const ASHES_LIE := 40  ## Days.
const ORDER_STAVES := 30  ## Bundles of barrel staves, to sell in England. Each takes a load of lumber.

## What London thinks of the governor, out of 100. See standing.gd.
const REPUTATION := 50
const FADES := 40  ## Percent of the way back to that, from one judgment to the next.
const RECALLED_BELOW := 20
const WARNED_BELOW := 35
const TRUSTED_FROM := 55
const FAVORED_FROM := 75
const TERM_DAYS := 1096  ## Three years, to 14 May 1610.
const FOR_PROGRESS := 5  ## Something new ticked since the last ship, on the way to the next rank.
const AGAINST_NO_PROGRESS := -5
const FOR_AN_ORDER := 3
const AGAINST_AN_ORDER := -6
const FOR_NO_DEATHS := 3
const DEATHS_EXPECTED := 8  ## Percent of the colony between two ships.
## The same in the first letter at Jamestown, where nothing can be done about the river until
## that ship comes. About 60 of every 100 died there.
const DEATHS_EXPECTED_AT_FIRST := 40
const DEATHS_FOR_ONE := 2  ## Percent more than that for each point.
const MOST_AGAINST_DEATHS := 30
const WELL_STORED := 60  ## Days of food.
const POORLY_STORED := 14
const FOR_STORES := 3
const AGAINST_STORES := -4
const FOR_NEIGHBORS := 4
const AGAINST_NEIGHBORS := -5
## For burning the town of the people of the country. London wanted trade with them, and their souls,
## until the orders of May 1609, which told Sir Thomas Gates to make them pay tribute.
const AGAINST_BURNING := -14
const AGAINST_BURNING_LATER := -5
const LONDON_HARDENS := 748  ## 1 June 1609.
const GOOD_SPIRITS := 70
const LOW_SPIRITS := 40
const FOR_SPIRITS := 2
const AGAINST_SPIRITS := -5
const CORN_FOR_ONE := 50  ## Barrels brought in for each point.
const MOST_FOR_CORN := 4

## Movement, in tiles per tick on open ground. Costs divide the speed.
const FEET := 12  ## Across one cell, going by the real size of the bunkhouse and the chapel.
const WALK_SPEED := 0.08
const SIGHT := 7  ## How far people see, in cells.
const STEPS_TO_SEE_FURTHER := 2  ## Steps up a hill for each cell more.
const SEEN_ASHORE := 11  ## How far they saw to either side as they came in.
const SEEN_ROUND := 19  ## The same round the landing place, which is further than people see from it.
const TREES_IN_SIGHT := 30  ## If there are fewer, they saw further.
const GLADE := 9.5  ## Tiles from the middle to the edge of the open ground behind it.
const GLADE_INLAND := 12
const GLADE_TREES := 5  ## Percent of it with a tree.
const WOOD_WITHIN := 20  ## Tiles from the landing place in which there are always
const LEAST_TREES := 60  ## this many trees.
const SEEN_AT_SEA := Vector2i(28, 24)  ## How far out, and to the left, they first saw the coast.
const COST_OPEN := 1.0
const COST_MARSH := 1.5
const COST_FORD := 1.5  ## Knee deep.
const COST_TREE := 1.0  ## Added to the ground's own cost.
const COST_WALLED := 30.0  ## Added, when choosing a way, inside a graveyard's wall.
const COST_ROAD := 0.5  ## On trial: of what the bare ground would cost, on a road.
const COST_SLOPE := 0.5  ## The same, for each step from the bottom of a slope to the top.
const FIELD_SLOPE := 1  ## Steps in one cell that corn can still be planted on.
const STEEP := 3  ## Steps in one cell that nobody can climb.

## Skilled people do their own kind of work this many times as fast: carpenters
## at building, woodsmen at felling trees.
const SKILL_RATE := 2

## Work, in ticks for one person without the skill for it.
## A tree gives its timber a load at a time, so one lasts a while but starts
## paying at once.
const CUT_TICKS := 4 * TICKS_PER_DAY / 3  ## For one load.
const TIMBER_PER_TREE := 9
const CHOP_TICKS := CUT_TICKS * TIMBER_PER_TREE
const CAMP_REACH := 30  ## Cells from a lumber camp to the trees that its people find for themselves,
const TREES_AT_ONCE := 12  ## and how many of those they settle on at a time.
const FELL_TOGETHER := 4  ## People at one tree, if there are no others to cut.

## How much of each good one person carries at a time.
const LOAD := {Good.TIMBER: 2, Good.FOOD: 3, Good.CORN: 3, Good.SEED: 2, Good.WATER: 3, Good.BAD: 3, Good.AXE: 5, Good.HOOKS: 10, Good.MUSKET: 4, Good.CATCH: 3, Good.BAD_CATCH: 3, Good.BAD_CORN: 3, Good.VEGETABLES: 3, Good.WHEAT: 3, Good.STUMP: 1}

## What people can eat, in the order cooks use it. Seed corn isn't food, and keeps
## until it is planted. Nobody touches what has gone bad while there is any FRESH.
## The fresh CATCH, fish and venison, goes first, as it won't keep.
const FOODS: Array[Good] = [Good.CATCH, Good.VEGETABLES, Good.FOOD, Good.CORN, Good.WHEAT, Good.BAD_CATCH, Good.BAD, Good.BAD_CORN]
const FRESH: Array[Good] = [Good.CATCH, Good.VEGETABLES, Good.FOOD, Good.CORN, Good.WHEAT]
const ROTTEN := {Good.CATCH: Good.BAD_CATCH, Good.FOOD: Good.BAD, Good.CORN: Good.BAD_CORN}  ## What each of those turns into.
const FOR_THE_ROAD: Array[Good] = [Good.FOOD, Good.CORN, Good.WHEAT, Good.VEGETABLES, Good.CATCH]  ## What parties take, the best to travel with first.
const TOOLS: Array[Good] = [Good.AXE, Good.HOOKS, Good.MUSKET]
## What takes up slots: one for each barrel or tool.
const SLOTTED: Array[Good] = [Good.AXE, Good.HOOKS, Good.MUSKET, Good.CATCH, Good.VEGETABLES, Good.FOOD, Good.CORN, Good.WHEAT, Good.SEED, Good.BAD_CATCH, Good.BAD, Good.BAD_CORN]

## Weather, in days: the shortest and longest spells. It rains about one day in
## six. The sky gives a day's warning.
const RAIN_DAYS := Vector2i(1, 3)
const DRY_DAYS := Vector2i(4, 16)
const RAIN_WARNING := TICKS_PER_DAY
const RAIN_BUILDS := 50  ## How fast building goes in it, as a percentage.

## Food. Hunger is counted in ticks of rest: a tick of rest adds one, and a tick
## of hard work adds TOIL. A meal is what a week of rest takes. At rest, 100 people
## get through about 2 barrels a day.
const TOIL := 2
const MEAL := 7 * TICKS_PER_DAY
const MEALS_PER_BARREL := 7
const BARREL := MEAL * MEALS_PER_BARREL
const HOME_BARREL := MEAL * 6  ## Cooked at home. Households find their own sticks to burn.
const KEPT_BARREL := MEAL * 7  ## The same, where someone keeps house.
const COLD_BARREL := MEAL * 5  ## Eaten as it comes, it doesn't go as far.
const EAT_TICKS := 20
## People go to eat when they have used up this much since they last did: ten days
## of rest, or five of hard work.
const EAT_AFTER := 10 * TICKS_PER_DAY
const THINKS_OF_FOOD := 20  ## Ticks between looking for a meal, once they want one.

## What a ration gives back, as a percentage of what someone has used up. On full
## rations they can eat more than that, to catch up. STARVATION is only for those who
## don't work, once the governor has ruled so.
enum Ration { FULL, SHORT, STARVATION }
const RATIONS := {Ration.FULL: 150, Ration.SHORT: 80, Ration.STARVATION: 50}

## Days of rest without food before someone is hungry, then starving. Hard work
## gets there twice as fast.
const HUNGRY_AT := 14 * TICKS_PER_DAY
const WAITS_UNTIL := 24 * TICKS_PER_DAY  ## Where people choose their own work, they wait this long for a hot meal if cooks are at work near, and then eat cold.
const STARVING_AT := 28 * TICKS_PER_DAY  ## From here on, people work at half speed.
const DEAD_AT := 40 * TICKS_PER_DAY

## Morale, out of 100. It is full unless someone has something to complain about, and
## everything they complain about can be put right. It moves towards what the
## complaints leave by a few points a day.
enum Complaint {
	HUNGRY, STARVING, SHORT_RATIONS, COLD_FOOD, OUTSIDE, RAIN, HATED_JOB,
	HARD_LABOR, GRIEF, DEATHS, FOUL_WATER, SICK, MARSH_AIR, BAD_FOOD, NO_SABBATH, UNBURIED, WHIPPED, NO_WORK_NO_FOOD, RATS, NO_HEARTH, SICKLY, NO_TRADE, PRIVATE_STORE, WEARY, NO_PRAYERS, LEAKS, NO_HOME, NO_CHAPEL, UNWED, ROBBED,
}
const COMPLAINTS := {
	Complaint.HUNGRY: -25, Complaint.STARVING: -50, Complaint.SHORT_RATIONS: -10,
	Complaint.COLD_FOOD: -20, Complaint.RAIN: -12,
	Complaint.HATED_JOB: -30, Complaint.HARD_LABOR: -20, Complaint.GRIEF: -35,
	Complaint.DEATHS: -1, Complaint.FOUL_WATER: -12, Complaint.SICK: -20, Complaint.MARSH_AIR: -8,
	Complaint.BAD_FOOD: -18, Complaint.NO_SABBATH: -5, Complaint.UNBURIED: -15, Complaint.WHIPPED: -30, Complaint.NO_WORK_NO_FOOD: -20,
	Complaint.RATS: -8, Complaint.NO_HEARTH: -20, Complaint.SICKLY: -40, Complaint.NO_TRADE: -8,
	Complaint.PRIVATE_STORE: -12, Complaint.WEARY: -10, Complaint.NO_PRAYERS: -8, Complaint.LEAKS: -10, Complaint.NO_HOME: -8, Complaint.NO_CHAPEL: -8, Complaint.UNWED: -10, Complaint.ROBBED: -6,
}
const RATS_WEIGH := -30  ## In place of RATS, where people choose their own work, so that nobody with rats in their bed is in high spirits, ale or no ale.
const HOME_LIFTS := 10  ## Morale that a house of their own makes up for, there.
## Sleeping outside, by month from January. Nothing much in spring.
const OUTSIDE: Array[int] = [-30, -28, -16, -6, -4, -4, -4, -5, -10, -16, -24, -28]
const WET_FOR := 2  ## Days after it rains before those outside are dry again.
const MEAL_REMEMBERED := 14 * TICKS_PER_DAY
const GRIEVES_FOR := 40  ## Days, or half that with hot meals inside them.
## Everyone minds each death of the last so many days, in full after the first FEW_DEATHS, and
## how much of the colony lies sick: SICKLY is what they would mind if all of it did.
const DEATHS_REMEMBERED := 30
const FEW_DEATHS := 1
const MOST_DEATHS := -24
const FEW_SICK := 10  ## Percent of everyone, that nobody else minds.
## Where people choose their own work they mind both more, and the dead by what part of the colony they were.
const DEATHS_WEIGH := -2  ## For each percent of everyone who died in those days,
const DEATHS_WEIGH_MOST := -24  ## up to this.
const SICKLY_WEIGHS := -80  ## In place of SICKLY,
const SICKLY_WEIGHS_MOST := -14  ## up to this. More than that, and nobody would ever climb out of it.
const STRICKEN := 10  ## With more than this percent sick, or dead in those days, nobody's morale goes above
const STRICKEN_MOST := 50  ## this.
const CHAPEL_FROM := 60  ## Days after landing from which people expect a proper church. Without one it goes no higher than
const NO_CHAPEL_MOST := 72  ## this.
## People lose heart quickly, and are slow to get it back.
const LOSES_A_DAY := 6
const REGAINS_A_DAY := 1
## Added to that by a hot meal, and by good news: a harvest, or explorers safely back.
const MEAL_CHEERS := 1
const NEWS_CHEERS := 3
const NEWS_REMEMBERED := 10

## A complaint that costs someone less than this still counts, but they don't bother
## to say so.
const SPEAKS_UP := 8
## When the advisers stop the game to say something. See warnings.gd.
const WARN_HUNGRY := 10  ## Percent of everyone.
const WARN_FOOD := 25.0  ## Days of it left.
const WARN_SICK := 6  ## People.
const WARN_ROT := 5  ## Barrels gone bad, or of fish and venison in a week where people choose their own work,
const CATCH_TOLD_EVERY := 14  ## of which the player hears no more often than this, in days.
const RATS_TOLD_EVERY := 30  ## The same for the rats in one store.
const WARN_RATS := 5  ## Barrels eaten by them.
const ADVISERS_FROM := 10  ## Days after landing before they say anything at all.
const WARN_NO_FIRE := 6  ## Days after landing.
const WARN_MORALE := 40  ## On average.
const WARN_SPIRITS := 75  ## The same, before they talk of somewhere to pray.
const WARN_WINTER := 9  ## The month from which they talk of roofs.
const WARN_DEATHS := 8  ## Within DEATHS_REMEMBERED days, before they talk of a chapel.
const WARN_CAUGHT := 5  ## People sick from each other at once, before they talk of houses.
const WARN_COLD := 25  ## Percent of everyone who still eat cold, before they talk of a kitchen.
const WARN_LONDON := 150  ## Days before anyone expects much to have been done.

## Good things that people say. They only tell the player what is going well.
enum Pleasure { HOT_MEAL, ROOF, GOOD_AT_IT, HARVEST, EXPLORERS, PRAYERS, SABBATH, RESTED, BREAD, OWN_HOME, LIKES_IT, SHARED, GOOD_MEAL, HEARTY_MEAL, REFRESHED, TREAT, FAITH, NURSED }

## The chapel. Within so many tiles of one, grief, mourning and sickness weigh this
## much, as a percentage, or less while the chaplain serves it.
const CHAPEL_REACH := 24.0
const CHAPEL_EASES := 60
const EMPTY_CHAPEL_EASES := 85  ## With nobody working there.
const CHAPLAIN_EASES := 35
## The same for an old sail between trees, which does about half as much, and not so far.
const SAIL_REACH := 16.0
const SAIL_EASES := 80
const EMPTY_SAIL_EASES := 92
const CHAPLAIN_SAIL_EASES := 65
const SABBATH_CHEERS := 6  ## Morale regained on a Sabbath that is kept, on top of the rest.
## After it, everyone works this much faster, as a percentage, on the Monday, and less by
## SABBATH_FADES each day after. A seventh of the week is lost, and this nearly makes it
## up: only the work itself goes faster, and not the walking to it.
const SABBATH_BOOST := 50
const SABBATH_FADES := 8

## Good spirits, on top of being content: what each thing people are glad of is worth,
## and the most it can come to. Each point is a point of work speed over 100.
const SPIRITS_FROM := 90  ## Only for someone with morale this high.
const SPIRITS_MOST := 10
const GLAD := {
	Pleasure.HOT_MEAL: 3, Pleasure.BREAD: 5, Pleasure.ROOF: 2, Pleasure.GOOD_AT_IT: 3, Pleasure.HARVEST: 4,
	Pleasure.EXPLORERS: 2, Pleasure.PRAYERS: 3, Pleasure.SABBATH: 6, Pleasure.RESTED: 4,
	Pleasure.OWN_HOME: 6, Pleasure.LIKES_IT: 2, Pleasure.SHARED: 3,
	Pleasure.GOOD_MEAL: 5, Pleasure.HEARTY_MEAL: 8,
	Pleasure.REFRESHED: 2, Pleasure.TREAT: 4, Pleasure.FAITH: 3, Pleasure.NURSED: 4,
}
## Low spirits bring on sickness and kill: at morale 0, the odds of falling sick are
## GLOOM_SICKENS percent higher, and of dying of it GLOOM_KILLS points higher. Each point
## of good spirits takes SPIRITS_GUARD percent off the first, and a point off the second.
const GLOOM_SICKENS := 15
const GLOOM_KILLS := 4
const SPIRITS_GUARD := 3

## The dead. Within BODY_REACH tiles of one lying unburied, people take in BODY_TAINT a day
## towards falling sick (see SICKENS_AT), for up to MOST_BODIES of them, and within
## BODY_SEEN they complain of it. Food within BODY_FOULS of one goes off BODY_SPOILS
## percent as fast.
const BODY_REACH := 5.0
const BODY_TAINT := 30
const MOST_BODIES := 2
const BODY_SEEN := 14.0
const BODY_FOULS := 4.0
const BODY_SPOILS := 200
const DIG_TICKS := TICKS_PER_DAY / 3  ## For one person to dig a grave.
const GRAVES_IN_YARD := 36
const BODIES_SEEN := 4  ## Regard the neighbors lose, on a visit, if the dead lie about.

## The governor's own store, in the first September. See private_store.gd. It comes up from the 1st to
## the last of STORE_ASKED, once so many have died and spirits are so low, and never to a colony that does well.
const STORE_ASKED := [Vector2i(9, 1), Vector2i(10, 16)]
const STORE_DEATHS := 15
const STORE_SPIRITS := 60
const STORE_BARRELS := 12
const STORE_CHEERS := 12  ## Points of morale for all, while it is remembered.
const STORE_REMEMBERED := 40  ## Days, for that and for being resented.
const STORE_LASTS := 45  ## Days that it feeds the sick, if it is kept for them.
const STORE_SAVES := 60  ## Percent of the usual danger to the sick while it does.
const AGAINST_SEARCH := -6  ## London, of a governor whose own council turned out his cupboards.

## Theft. Anyone with morale below STEALS_BELOW may set out to steal a barrel of food:
## each day THEFT_ODDS chances in 10,000 at morale 0, fewer as it rises. Hungry, it is
## HUNGRY_STEALS percent of that; with the Sabbath kept, SABBATH_STEADIES percent; for
## DETERRED_DAYS after someone is caught, DETERRED percent; and if every store with food
## is guarded, GUARDED_ODDS percent. A guarded thief is CAUGHT percent of the time.
const STEALS_BELOW := 30
const THEFT_ODDS := 300
const HUNGRY_STEALS := 200
const SABBATH_STEADIES := 50
const DETERRED := 50
const DETERRED_DAYS := 20
const GUARDED_ODDS := 30
const CAUGHT := 80
const PUNISHED_DAYS := 10  ## That someone who was whipped holds it against you.
const BANDIT_TICKS := TICKS_PER_DAY / 2  ## Dressed as a bandit, after taking a barrel.
const STOCKS_TICKS := TICKS_PER_DAY / 2  ## That a thief who was caught is held at the watch house, for all to see.
const WRECK_DAYS := 5  ## That the broken barrel lies where a thief ate.
const HIDEOUT := 7.0  ## Tiles from the store, where they eat it.
const IDLE_FED := 7  ## Days without work before "he who does not work" goes for someone.
const WATCH_REACH := 18.0  ## Tiles from a watch house to the stores it guards.
const PATROL_STINT := TICKS_PER_DAY / 4  ## Standing by a store on the rounds.

## Desertion. Someone whose morale has been below DESERTS_BELOW for LOW_DAYS days in a row,
## once the neighbors are known, may run off to them: each day DESERT_ODDS chances in
## 10,000, SABBATH_STEADIES percent of that with the Sabbath kept, and WATCH_KEEPS percent
## with a watch on duty. They take whatever tool they have, and the neighbors think the
## less of a colony men run from. London counts each against the governor.
const DESERTS_BELOW := 15
const LOW_DAYS := 5
const DESERT_ODDS := 150
const WATCH_KEEPS := 50
const DESERTER_TELLS := 3  ## Regard the neighbors lose for each.
const GONE_AT := 25.0  ## Tiles from the landing place where a deserter is lost to sight.
const AGAINST_A_DESERTER := -2
const MOST_AGAINST_DESERTERS := -14
const MEAL_ENJOYED := 3 * TICKS_PER_DAY
const ROOF_IS_NEW := 15  ## Days.

## What people are like, and how much more or less each sort minds things, as a
## percentage. What isn't listed is 100.
enum Demeanor { STEADY, MOODY, JOLLY, HARDY, FUSSY, PROUD }
const DEMEANORS := {  ## How many in a hundred, near enough.
	Demeanor.STEADY: 30, Demeanor.MOODY: 18, Demeanor.JOLLY: 18, Demeanor.HARDY: 16,
	Demeanor.FUSSY: 12, Demeanor.PROUD: 6,
}
const MINDS := {
	Demeanor.STEADY: {},
	Demeanor.MOODY: {
		Complaint.GRIEF: 160, Complaint.DEATHS: 130, Complaint.RAIN: 130,
		Complaint.SHORT_RATIONS: 130, Complaint.HATED_JOB: 130,
	},
	Demeanor.JOLLY: {
		Complaint.GRIEF: 60, Complaint.DEATHS: 50, Complaint.RAIN: 50, Complaint.OUTSIDE: 60,
		Complaint.COLD_FOOD: 70, Complaint.SHORT_RATIONS: 60, Complaint.HATED_JOB: 60,
		Complaint.FOUL_WATER: 70,
	},
	Demeanor.HARDY: {Complaint.OUTSIDE: 30, Complaint.RAIN: 20, Complaint.COLD_FOOD: 60},
	Demeanor.FUSSY: {Complaint.COLD_FOOD: 180, Complaint.OUTSIDE: 130, Complaint.SHORT_RATIONS: 130},
	Demeanor.PROUD: {Complaint.OUTSIDE: 130},  # And any kind of hard labor. See above.
}
const HATES_A_JOB := 20  ## People in a hundred who can't stand one kind of work.

## How fast people work, as a percentage, with morale at 0. At 100 it is 100.
const SLOWEST := 75
const WILLING_FROM := 30  ## Below this the idle don't go where people are missing unless they are made to.
const REFUSES_AT := 5  ## Below this people won't work, until they are back to
const WORKS_AGAIN_AT := 12  ## this.

## Cooking and fishing, in ticks for one person.
const COOK_TICKS := TICKS_PER_DAY / 2  ## For a barrel.
const MOST_MEALS := 120  ## That one kitchen can have ready.
## The same for a kitchen's ovens, which are quicker for each cook, waste less and burn less.
const OVEN_TICKS := TICKS_PER_DAY / 3
const OVEN_MEALS := 8  ## From a barrel.
const BAKER_MEALS := 1  ## More from each, while there is a baker.
const MOST_OVEN_MEALS := 240
const KITCHEN_REACH := 10.0  ## Tiles. It has to be this near a well.
const WELL_SERVES := 15.0  ## The same where people choose their own work, for a cook fire too: nobody goes farther to a well there.
const FISH_TICKS := 80 * TICKS_PER_DAY / 7  ## For a barrel.
const SMOKE_TICKS := TICKS_PER_DAY / 3  ## The same, at a smokehouse.
const SMOKED_PER_LOAD := 2  ## Barrels smoked over each load of timber.

## Firewood. A kitchen starts with some deadwood from clearing the ground.
const BARRELS_PER_LOAD := 2  ## Cooked over each load of timber.
const OVEN_BARRELS_PER_LOAD := 3
const START_FIREWOOD := 3
const MOST_FIREWOOD := 6
const LOW_FIREWOOD := 4  ## With less than this, cooks see to it before anything else.

## Water, which is measured by the barrels of food it cooks. Where it comes from
## decides how good it is, and so does the month, from January: heat and the salt
## tide make it worse. Wells in a green hollow are sweet all year.
enum Water { SWEET, POOR, FOUL, UNBEARABLE }
const SHORE_WATER: Array[Water] = [
	Water.POOR, Water.POOR, Water.POOR, Water.POOR, Water.POOR, Water.FOUL,
	Water.UNBEARABLE, Water.UNBEARABLE, Water.FOUL, Water.POOR, Water.POOR, Water.POOR,
]
const WELL_WATER: Array[Water] = [
	Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET,
	Water.FOUL, Water.FOUL, Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET,
]
## In a river, above the reach of the tide. It runs low in high summer.
const RIVER_WATER: Array[Water] = [
	Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET,
	Water.POOR, Water.POOR, Water.POOR, Water.SWEET, Water.SWEET, Water.SWEET,
]
## What a meal's worth of each does to someone, towards falling sick (see SICKENS_AT).
const WATER_HARMS: Array[int] = [0, 100, 250, 400]
## The same where the shore is a river that the tide turns salt in summer, as at Jamestown
## (Place.is_tidal): far worse, but fresh again from September, and people get over it sooner.
## With no well, it kills four in ten there by the middle of September, as it did in 1607.
const TIDAL_WATER: Array[Water] = [
	Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET, Water.POOR, Water.FOUL,
	Water.UNBEARABLE, Water.UNBEARABLE, Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET,
]
## Where people choose their own work it gets worse month by month, so that most die in August, as they did in 1607.
const TIDAL_SUMMER: Array[Water] = [
	Water.SWEET, Water.SWEET, Water.SWEET, Water.SWEET, Water.POOR, Water.POOR,
	Water.FOUL, Water.UNBEARABLE, Water.FOUL, Water.SWEET, Water.SWEET, Water.SWEET,
]
const TIDE_TURNS := 11  ## The day in September that it is fresh again there.
const TIDAL_HARMS: Array[int] = [0, 80, 320, 560]
## Where people choose their own work, foul water never builds up: each meal made with it is a chance of falling sick by the next
## morning, of so many in 100,000. Sweet water is none at all.
const FOUL_MEALS: Array[int] = [0, 600, 6500, 11000]
const TIDAL_MEALS: Array[int] = [0, 1200, 11000, 24000]  ## And where the river is salt in summer.
const TIDAL_LASTS := 97  ## For TAINT_LASTS.
## How many tiles further cooks will go for sweet water than for each of these.
const WATER_MINDED: Array[int] = [0, 12, 24, 1000]
const RIVER_REACH := 24.0  ## Tiles. Nobody carries a bucket further than this from the river.
const LOW_WATER := 4  ## With less than this, cooks see to it before they cook.
const MOST_WATER := 12
const WATER_HOUSE_REACH := 15.0  ## Tiles. Cooks and those at home this near a water house draw from it.
const WATER_HOUSE_HOLDS := 40
const EATS_ON_THE_WAY := 5 * TICKS_PER_DAY  ## Since a meal, for those who carry it a long way. They take food along.
const WELL_REACH := 12  ## People eating at home, or cold food, drink from a well this near.
const HOLLOWS := 18
const HOLLOW_SIZE := 2.6  ## Tiles from the middle to the edge, more or less.
const HOLLOW_INLAND := Vector2i(13, 115)  ## Tiles from the shore.
const FIRST_HOLLOW := Vector2i(15, 20)  ## The closest one, from the landing place.
const FAR_HOLLOW := Vector2i(30, 40)  ## The same in Survival, so that good water is worth moving out for.
const HOLLOWS_APART := 14
const MANY_HOLLOWS := 40  ## Where people choose their own work, and good water decides where a town goes,
const MANY_APART := 12  ## and how far apart they are there.
## The one spring that runs all year. It is far off on purpose, so that a well is still worth digging.
const SPRING_AWAY := Vector2i(75, 100)  ## Tiles from the landing place.
const SPRING_ALONE := 13  ## No green hollow is this close to it.
const SPRING_FROM_TOWN := 24
const SPRING_OPEN := 5  ## Tiles round it with no trees.
const RILL := 9  ## Tiles that its water runs before the ground drinks it.

## Sickness comes from bad water, a little with each meal: see WATER_HARMS. It wears off
## slowly. Above SICKENS_AT, each day has SICK_ODDS chances in 100,000 for every point over.
const MARSH_AIR := 35  ## Added each day for anyone living on marsh.
const MARSH_MEALS := 50  ## Percent of that for each day's worth of food eaten at a fire on marsh, where people choose their own work.
const MARSH_WARD := 50  ## Percent of the good that a sick house does, on marsh.
const EVEN_OUT := 20  ## Barrels more in one storehouse than in another, from which people even them out,
const EVENERS := 4  ## so many at once,
const EVEN_WITHIN := 40.0  ## between stores no farther apart than this.
## The same for the cold, for anyone with no roof or no fire at home, by month from January.
## Those who sleep in a tent by their work count as having no roof while this is more than 0.
const COLD: Array[int] = [24, 22, 10, 0, 0, 0, 0, 0, 0, 4, 14, 22]
## Winter, in winter.gd. A bunkhouse burns this much wood a day to keep warm, in hundredths
## of a load, by month from January, and FROST_BURNS percent of it in a hard frost.
const HEARTH: Array[int] = [100, 80, 40, 0, 0, 0, 0, 0, 0, 0, 40, 80]
const FROST_BURNS := 200
const FROST_BITES := 200  ## The same for COLD.
## Each night of a hard frost, anyone with no roof or no fire has this many chances in 100,000
## of falling sick there and then, for FROST_SICK_DAYS. Sickness from the cold kills this much
## more often, in a hundred, unless they have been got into the warm by the time it is over.
const FROST_SICKENS := 2500
const FROST_SICK_DAYS := Vector2i(3, 7)
const COLD_KILLS := 25
const LAYS_IN := Vector2i(6, 1)  ## From when woodsmen lay some in, where people choose their own work,
const FROST_SPARE := 125  ## and percent of what homes burn without frosts.
const HEARTH_TOLD := Vector2i(9, 15)  ## When to begin laying in wood, as (month, day).
const HEARTH_FROM := Vector2i(10, 20)  ## People begin to fetch it home.
const HEARTH_UNTIL := Vector2i(4, 1)
const HEARTH_AHEAD := 75  ## Days of it that it is wise to have.
const HEARTH_LOW := 3  ## With wood for fewer days of frost than this, anyone who lives there goes.
const WOODPILE := 12  ## Loads kept at a bunkhouse, at most.
const SNOWS_IN: Array[int] = [12, 1, 2]  ## Months when it snows and doesn't rain.
const FROST_DAYS := Vector2i(5, 10)  ## The shortest and longest.
const FROST_GAP := Vector2i(16, 34)  ## Days between two.
const FROST_SNOWS := 2  ## Days of snow that each begins with.
const SNOW_FALLS := 4  ## In a tick, where it thaws by 1.
const SNOW_DEEP := 5 * TICKS_PER_DAY  ## So it takes this long to thaw.
const SNOW_WALKS := 75  ## Percent of the usual pace, while it lies.
const TAINT_LASTS := 98  ## Percent left after a day.
const SICKENS_AT := 800
const SICK_ODDS := 2
## Whoever came since the last summer, at Jamestown, falls sick this much as often in their first,
## in percent, from June to September. By July 1608 "the last Supply were all sicke".
const NEW_SICKEN := 200
const FIRST_SUMMER := Vector2i(6, 9)
const WARN_SUMMER := Vector2i(5, 20)  ## When it is spoken of, as (month, day),
const WARN_NEW := 10  ## if there are so many of them.
const SICK_OUTSIDE := 150  ## Percent of that for anyone with no home, and
const SICK_HUNGRY := 150  ## for anyone hungry.
## Sleeping beside someone who is sick: each day has this many chances in 100,000 for
## each of them, and SICK_HUNGRY of that for anyone hungry. Thirty to a bunkhouse, it
## goes round about once for each who has it.
const CATCH_ODDS := 200
const SICK_DAYS := Vector2i(10, 20)
## Those with work stay at it while they are sick, with this percent of their usual work
## and walking.
const SICK_WORKS := 25
const SICK_WALKS := 50
const WARD_FAR := 3.5  ## Days that the sick may take to a sick tent or sick house before the player is told that it is too far. The player reads whole days, so this is where 3 becomes 4.
## Chances in a hundred of dying of it, and how much more without a home or food.
const SICK_DIES := 20
const SICK_DIES_OUTSIDE := 10  ## Or in a home with no fire in winter.
const SICK_DIES_HUNGRY := 20
const TAINT_AFTER := 50  ## Percent left in someone who gets over it.
const TASTES_FOUL := 120  ## From here on they complain of it,
const MEALS_TASTE_FOUL := 2000  ## and, where people choose their own work, from here, as FOUL_MEALS are chances: nobody minds poor water.
## The same for a meal of food that has gone bad, on top of the water that goes with it.
const BAD_COOKED := 150
const BAD_COLD := 400
const TASTES_BAD := 100

## Fishing spots along the shore. Fish are counted in thousandths of a barrel.
## They breed fastest when a spot is half full, giving FISH_A_WEEK, and only
## slowly when there are hardly any left.
const NEAR_SPOTS := 4  ## Within NEAR_SHORE rows of the landing place.
## The most each way along the shore for every further NEAR_SHORE tiles, the closest first,
## and then the last of these for every one after that. Even a short trip finds some.
const FAR_SPOTS: Array[int] = [3, 2]
const NEAR_SHORE := 20
const SPOTS_APART := 7
const FIRST_SPOT := Vector2i(5, 9)  ## Cells to the closest one, from the landing place.
const STAGE_REACH := 3  ## Cells out from a fishing stage that a spot can be.

## Deer, counted in DEER to one, by squares of the map DEER_BLOCK cells across. A square
## of woods holds up to DEER_MOST, fewer where it is open, and none within DEER_SHY
## tiles of a building. Fawns are born on FAWN_DAY, which adds up to FAWNS percent, less
## as the woods fill up.
const DEER := 100
const DEER_BLOCK := 10
const DEER_MOST := 6 * DEER
const DEER_SHY := 10.0
const FAWN_DAY := Vector2i(6, 1)
const FAWNS := 45
const DEER_LEAVE := 10  ## Percent a day of any more than the woods now hold, moving off.
## Hunters. Each goes out to the woods within HUNT_REACH of the camp where the deer are
## thickest, for HUNT_STINT ticks at a time. With the woods full of deer, one of them
## takes a deer, a barrel of venison, in HUNT_TICKS; with fewer, longer. The English
## were poor hunters, and with a guide from the neighbors they do GUIDE_HUNTS percent
## as well.
const HUNT_REACH := 16.0
const HUNT_STINT := TICKS_PER_DAY
const HUNT_TICKS := 2 * TICKS_PER_DAY
const GUIDE_HUNTS := 150
const THINNEST := 25  ## Percent: however few deer are left, it takes no longer than at this.
## Geese and ducks spend the winter on the water, from FOWL_COME to FOWL_LEAVE, given as
## (month, day). Hunters go after them within FOWL_REACH of the camp when that is quicker
## than deer. Where WETTEST percent of the country about it is marsh or water, one hunter
## takes FOWL_TICKS over a barrel, and about twice as long again walking after them. With
## less water it is slower, and under DRIEST percent there are none to speak of.
const FOWL_COME := Vector2i(11, 1)
const FOWL_LEAVE := Vector2i(2, 15)
const FOWL_SHIFTS := 21  ## Where people choose their own work, how many days sooner or later they come, and go.
const FOWL_SIZES: Array[int] = [60, 100, 160]  ## Percent of what a hunter takes, by Plenty.Size.
const FOWL_REACH := 12
const FOWL_TICKS := 3 * TICKS_PER_DAY / 2
const WETTEST := 60
const DRIEST := 10
const FISH := 1000  ## A barrel of them.
const FISHED_OUT := 2 * FISH  ## With fewer at a spot, its stage sends its people home,
const FISH_BACK := 8 * FISH  ## and asks for them again with this many.
const MOST_FISH := 28 * FISH  ## At one spot.
const FISH_A_WEEK := 7 * FISH / 5
const FEWEST_A_DAY := FISH / 14  ## What comes in from the sea, however few are left.
## In Survival, how much faster than that they breed, and barrels to a deer, or to the time it takes to fill one with fowl.
## Jamestown has it as hard as it was.
const PLENTY := 2
## The seasons for fish, as (month, day). While the sturgeon run, people catch RUN_CATCH
## percent, and it takes nothing from what a spot has, as more keep coming in. In winter there are none at all.
const RUN_FROM := Vector2i(6, 15)
const RUN_TO := Vector2i(7, 31)
const RUN_CATCH := 300
## Where people choose their own work it begins up to so many days sooner or later each year, and lasts for so long. Some years
## few come and some years many, of the sturgeon as of the geese.
const RUN_SHIFTS := 21
const RUN_DAYS := Vector2i(30, 75)
const RUN_SIZES: Array[int] = [180, RUN_CATCH, 450]  ## By Plenty.Size.
const FEW_COME := 25  ## Percent of the years.
const MANY_COME := 25
const FISH_LEAVE := Vector2i(11, 15)
const FISH_RETURN := Vector2i(3, 1)
const WARN_FISH_LEAVE := Vector2i(9, 15)  ## When an adviser says to have hunters ready.

## Rivers. All of these are in tiles, and how far up is from the mouth.
const MOUTH_AWAY := Vector2i(27, 42)  ## Along the shore from the landing place.
const RIVER_KEEPS_OFF := 18  ## How close it can come to there while it is near the shore.
const RIVER_WIDE := Vector2(4.4, 1.6)  ## From the middle to either bank: at the mouth, and far up.
const RIVER_MOUTH := 3.5  ## More than that right at the mouth.
const RIVER_NARROWS := 34.0  ## How far up before most of that has gone.
const RIVER_BENDS := 13.0
const TIDE_REACHES := 36  ## Above this it is fresh.
const FIRST_FORD := Vector2i(20, 27)
const FORDS_APART := Vector2i(24, 32)
const FORD_WIDE := 4
const RIVER_NEEDS := 24.0  ## Room it leaves between it and any other shore.
const RIVER_SPOTS := 4  ## Fishing spots, besides those along the shore.

## On land that is drawn, how far from any water hollows and dark earth have to be. Creeks
## count, so it is less than on made-up land.
const DRAWN_INLAND := 8
const ISLAND_HOLLOW := Vector2i(24, 50)  ## The closest hollow, from a landing place on an island.

## The neighbors' town.
const TOWN_AWAY := Vector2i(38, 50)  ## Tiles from the landing place.
const TOWN_FAR_AWAY := Vector2i(62, 78)  ## The same where people choose their own work, as a town there grows some 40 tiles across.
const TOWN_INLAND := 24.0
const TOWN_SIZE := 7  ## Tiles from the middle of the clearing to its edge.
const HOUSES_IN_TOWN := 6
## What those who carry water make of a way to it, in steps: more for each where they could be shot at, and for
## going by the neighbors' town.
const OPEN_WAY_COSTS := 3
const THROUGH_TOWN_COSTS := 2000
const TOWN_KEEPS := 13  ## Nobody else can build this near the middle.

## Exploring. Each trip has a price that is paid when they leave: so many people, and food
## for as long as it takes. They neither eat nor stop on the way.
const TURN_TICKS := 30  ## At the far end, before starting back.
const BEYOND_TICKS := TICKS_PER_DAY  ## For those who go on to a town past the edge of the map, there and back.
const ABREAST := 3
const PARTY_SEES := 2  ## Cells further than one person alone, as they spread out.
const FEW_GO := 12
const MANY_GO := 18
## Whether explorers can come to harm: how much of the chances below there is, in percent.
## Nobody does for now, so that what a trip costs is its people's time and their food.
const EXPLORING_RISK := 0
## The chance, in percent, of being set upon on the way home, once for each trip.
const SHORE_RISK: Array[int] = [10, 15]  ## The near part of it, and the rest.
const UPSTREAM_RISK := 15
const RIVER_RISK := 25
const HOSTILE_RISK := 30  ## From the neighbors' town, if they think badly of the colony.
const HOSTILE_BELOW := 35
const MUSKETS_TAKEN := 6  ## If there are so many to spare. They bring them back.
const ARMED_RISK := 60  ## Percent of what it is without.
const MOST_LOST := 3  ## People, when a party is set upon.
## The shallop, in cells a tick, where people walk WALK_SPEED. Newport's took two days to
## get to the falls of the James. The Park Service says it took two days to put one together too.
const BOAT_SPEED := 0.2
const BOAT_HOLDS := MANY_GO  ## People. Smith's was crowded with 15, and Newport took 23.
const BOAT_BUILT := 2  ## Days after it is landed, in pieces, until it is ready.
const COST_DRAG := 4.0  ## Over a ford, for the open water's 1.
const COST_CLOSE := 1.0  ## Added, when choosing a way, for water right beside the land.

## Outposts. Each is started with this much food. OUTPOST_SEES cells round it are known
## once it is up, and what is caught or grown within OUTPOST_REACH is brought to it.
const OUTPOST_FOOD := 24
const OUTPOST_SEES := 24
const OUTPOST_REACH := 15

## People would sooner eat cold food this close to them than walk farther to a cook fire.
const EATS_WITHIN := 15.0
## On trial: how far a bed and a church count for a place of work, and how far from it people will sleep. Food is as far as
## anyone goes to eat.
const NEEDS_WITHIN := 10.0
const CHAPEL_WITHIN := 20.0  ## The same for a chapel, so that it is worth building once there is a sail to pray under.
const PUBLIC_HOUSE_WITHIN := 20.0  ## On trial: how far people come to a public house,
const PINS_WITHIN := 7.0  ## and to a nine-pin court.
const PACKS := 2 * EAT_AFTER  ## Food that people take along to work farther than that from any. Two meals.
const IDLE_EATS_WITHIN := 30.0  ## The same for those with no work, who have the time.
## What cooks could turn out feeds only this many in a hundred of the people it might, as
## they don't come to eat evenly. Only for telling the player how many a kitchen feeds.
const COOKS_REACH_ALL := 85

## The food they landed with keeps this many days before any of it goes bad: about as long
## as a storehouse takes to build.
const SPOIL_FROM := 5
## Food that goes bad in a day, out of every 10,000 barrels: in the open, in a
## storehouse on dry ground, and in one with marsh all round it. Rain doubles the
## first.
const SPOIL_OPEN := 45
const SPOIL_STORED := 6
const SPOIL_DAMP := 30
const SPOIL_OUT_OF := 10000
## The same for fish and venison that nobody has smoked, wherever they are kept: half of it
## within five days.
const SPOIL_CATCH := 1500
const CATCH_LOSES := 300  ## Where people choose their own work: about a fifth of it in a week.
## That is how much goes bad. This much of what is bad already is lost for good.
const SPOIL_BAD := 400
## Bad barrels turn the ones beside them: with nothing but bad ones round it, a barrel
## goes this many percent faster.
const SPOIL_SPREADS := 1500

## Clapboard: how long one person takes to split a load of lumber into it, the wood kept at a
## yard, and what it takes to cover a bunkhouse, which then burns this percentage of the wood.
const SPLIT_TICKS := 10 * TICKS_PER_DAY
const SPLIT_STINT := 40
const YARD_WOOD := 6
const WALL_BOARDS := 20
const WALL_TICKS := 60 * TICKS_PER_DAY
const WALL_HANDS := 8
const BOARDED_BURNS := 67
const BRICK_BURNS := 50
## Loads of it that would please London with the first ship, what that is worth, and what is
## ordered after that.
const BONUS_CLAPBOARD := 20
const FOR_BONUS := 5
const ORDER_CLAPBOARD := 40
const BOARDS_ARE_WORTH := 2  ## Times as much as the lumber they were.

## A cooperage: how long one person takes over a bundle of staves, how far off the stores can
## be whose casks it sees to, and what is still lost there to rot and to rats, in percent.
const STAVE_TICKS := TICKS_PER_DAY
const COOPER_REACH := 15.0
const COOPER_STINT := 40
const TIGHT_SPOILS := 50
const TIGHT_GNAWED := 50

## Rats, from the first ship on. A store holds as many as it has barrels of food, if it has
## this many barrels or more, and fewer for each barrel if it has less: 200 barrels keep 200
## rats, and 100 keep 50.
const RATS_CROWD := 200
const RATS_COME := 3  ## Find their way to each store in a day.
const RATS_BREED := 3  ## Percent more in a day.
const RATS_LEAVE := 15  ## Percent, in a day, of those there is no food for.
## Barrels that ten thousand of them eat or foul in a day.
const RATS_EAT := 60
const RATS_EAT_OUT_OF := 10000
## Once there are rats, a storehouse with this many barrels more counts as a cell farther
## off, so that people share food out among those that are near.
const RATS_SHUN := 10
## Rats trouble the sleep of those in a bunkhouse this close to a store with this many.
const RATS_ROAM := 8.0
const NUISANCE_WITHIN := 5.0  ## Cells that hogs, graves and smoke bother others within, where people choose their own work. See nuisance.gd.
const HOG_AIR := 35  ## Added each day for anyone living by hogs, as on marsh,
const WARD_AIR := 35  ## The same for a home by a sick house with anyone in it,
const HOG_MEALS := 50  ## and percent of that for each day's worth of food eaten by them.
const SMOKED_REST := 75  ## Percent of the rest that they get in a bunkhouse in the smoke.
const RATS_BOTHER := 50

## Houses. The loft of each holds so many barrels, which are the household's own.
## They eat from it when no kitchen or cook fire is close, or when rations are cut, or once
## the stores hold food for less than LOFT_OPENS days. They fill it while the stores hold
## more than that. Those at work see to it if they are this close to home.
const LOFT := 12
const LOFT_OPENS := 20.0
const KEPT_SICKENS := 67  ## Percent as likely to fall sick, for those in a house that is kept.
const LOFT_WALK := 20.0
const DAMP_REACH := 2  ## Marsh this near makes the ground damp.
const DAMPEST := 8  ## Tiles of it that are as bad as it gets.

## Corn fields. Days are (month, day). A field is dug once, then sown, hoed and
## picked every year.
const PLANT_FROM := Vector2i(4, 1)
const PLANT_REMINDER := Vector2i(6, 10)
## Corn sown this late is ripe by mid-October, with little time before the frost.
const PLANT_BY := Vector2i(6, 30)
const FROST_REMINDER := Vector2i(10, 18)
const FROST := Vector2i(11, 1)  ## Kills whatever is still standing.
const SEED_PER_FIELD := 1  ## Barrels of corn to sow a field.
const SOW_TICKS := 6 * TICKS_PER_DAY  ## For one person to sow it.
const SEED_KEPT := 2  ## Barrels of each harvest: to sow the field again, and another.
const GROW_DAYS := 100
const FIELD_HARVEST := 70  ## Barrels from a field well hoed, in a normal summer, on soil of 100.
const PICK_TICKS := TICKS_PER_DAY / 2  ## For a barrel.
const PICKING_PACE := 85  ## Percent of the time they spend on picking and carrying it in. As measured.
## Hoeing that keeps the weeds down, in people who never stop. With the walking
## and the meals, one person manages HOEING_PACE percent of that.
const FIELD_HANDS := 3
const HOEING_PACE := 75
const HOE_STINT := 60  ## Ticks in one part of the field before moving along.
const DIG_STINT := TICKS_PER_DAY
## Harvests as a percentage: never hoed, in the driest summer and in the wettest.
const WEEDY_HARVEST := 25
const DRY_HARVEST := 40
const WET_HARVEST := 120
## How good each sort of ground is for corn, as a percentage. A field is as good as
## all of its ground taken together, and GOOD_SOIL or better is worth looking for.
const SOIL_DARK := 130
const SOIL_ORDINARY := 70
const SOIL_MARSH := 40
const GOOD_SOIL := 110
const SOIL_KEPT := 100  ## The best that beans and peas can make of ordinary ground or marsh.
const SOIL_RESTS := 30  ## Days in which empty ground gets a point of it back, up to what it was at first.
const DARK_PATCHES := 12
const DARK_SIZE := 5.6  ## Tiles from the middle to the edge, more or less.
const DARK_INLAND := Vector2i(14, 115)  ## Tiles from the shore.
const FIRST_DARK := Vector2i(16, 28)  ## The closest one, from the landing place.
const FAR_DARK := Vector2i(38, 54)  ## The same in Survival.
const DARK_BY_HOLLOW := 18  ## It is no further than this from the closest hollow.
const OLD_FIELD := Vector2i(5, 5)  ## The open ground in the middle of each.
const DARK_APART := 20
const OAKS := 50  ## In a hundred tiles of it.
const WET_DAYS_WANTED := 15  ## While it grows.

## Trade with the neighbors. Worth is in units of its own, by month from January.
## Food is dear in spring, when last year's is running out, and cheap after the
## harvest. Seed corn is dear while it can be planted, and cheap for the rest of
## the year, for anyone who can wait.
const FOOD_WORTH: Array[int] = [100, 110, 130, 140, 140, 130, 120, 100, 70, 70, 75, 90]
const FOOD_TO_SPARE: Array[int] = [20, 16, 14, 14, 14, 16, 18, 22, 34, 38, 30, 24]
## The same where they bargain hard: next to nothing between the winter and their harvest, which
## is over LEAN months. The English got corn round Jamestown only from September on, and most
## of it by going out for it, so not much is carried to them even then.
const LEAN_TO_SPARE: Array[int] = [14, 10, 7, 5, 4, 4, 5, 8, 20, 22, 20, 16]
const LEAN := Vector2i(3, 8)
const SEED_IN_SEASON := 320  ## Percent of what a barrel of food is worth.
const SEED_OUT_OF_SEASON := 120
const SEED_TO_SPARE := Vector2i(4, 6)
const COPPER_WORTH := 50
const AXE_WORTH := 600
const AXE_WORTH_LESS := 50  ## Percent, where they bargain hard.
const WANTED := 130  ## Percent, for whichever they want more this time.
## Having had this much lately halves what any more is worth, in hundredths.
const COPPER_GLUT := 3000
const AXE_GLUT := 800
const GLUT_LASTS := 98  ## Percent left after a day.

## Days before they set out: once explorers have reached their town, and after they are home again.
## The walk takes them another three to six each way.
const COMES_LOOKING := 56  ## The day they set out by themselves, to be there about day 60, where people choose their own work, if nobody has been to them.
const FIRST_VISIT := Vector2i(6, 9)
const DAYS_BETWEEN_VISITS := Vector2i(50, 65)
const VISITORS := 3  ## How many come, any other time.
const VISIT_DAYS := 5  ## The longest they wait for an answer.

## Where they bargain hard, as at Jamestown (Place.bargains_hard), they come to see who has
## landed. On this day they are so much of the way there, in percent. Wowinchopunck of the
## Paspahegh came four days after the English went ashore.
const FIRST_COMES := 1
const FIRST_COMES_FROM := 55
const FIRST_MEN := 100  ## So George Percy wrote, all of them armed.
const FIRST_STAYS := TICKS_PER_DAY / 2  ## They look round the camp, trade nothing, and go.
const COME_TO_TRADE := Vector2i(34, 42)  ## Days until some of them come again, to trade.
## The months, from and to, that they stay at home there, for their harvest and the great hunts.
## Whoever wants their corn then has to go for it.
const STAY_HOME := Vector2i(9, 10)
const FIRST_SEEN_FROM := 14  ## Steps from the colony when somebody raises the alarm.
## In the first autumn they bring corn and bread, for nothing, once.
const RELIEF_FROM := 110  ## 1 September.
const RELIEF_UNTIL := 187
const RELIEF := 30  ## Barrels.
const RELIEF_LEAST := 8  ## They wouldn't walk so far with fewer.
const RELIEF_NEEDED := Vector2(30.0, 60.0)  ## Days of food with which they give all of it, and none.
## In the first winter, until a ship comes, they bring HELP barrels to a colony that is starving,
## if they think well enough of it: when it has food for less than HELP_AT days, up to HELPS times,
## and HELP_AGAIN days or more apart. Their women and children did so in the winter of 1608, which
## "saved many of their lives, that else for all this had starved with hunger" (John Smith).
const HELP_FROM := 186  ## 16 November, when the fish have gone.
const HELP := 18
const HELP_AT := 14.0
const HELP_HUNGRY := 20  ## Or this many hungry in a hundred.
const HELPS := 4
const HELP_AGAIN := 18
const HELP_REGARD := 45
## Percent they ask of a colony with food for less than so many days, or with so many hungry
## in a hundred.
const PRESSES_LOW := 140
const PRESSES_OUT := 200
const LOW_AT := 25.0
const OUT_AT := 10.0
const OUT_HUNGRY := 25
## While a ship from England lies at the landing place, her sailors trade copper as they like,
## and each day it is worth this much less, in percent, down to COPPER_LEFT. It stays so.
const COPPER_FALLS := 5
const COPPER_LEFT := 50

## What they think of the colony, out of 100.
const REGARD := 50
const REGARD_TRADED := 4
const REGARD_NO_TRADE := -2
const LITTLE_TO_SELL := 6  ## They don't mind going home with nothing if they brought fewer barrels.
const DEAL_PLEASES_AFTER := 20  ## Days from one bargain in their town until the next makes them better friends.
const REGARD_GIFT := 6
## Where people choose their own work, each gift within a year of others pleases them half as much as the last, down to this.
const REGARD_GIFT_LEAST := 2
const GIFT_COUNTS_FOR := 365  ## Days.
const GIFT_TIRES := 4  ## There, after so many gifts, they want food as well as copper, and not only one of them.
const GIFT_FOOD := 10  ## Barrels, for the first,
const GIFT_FOOD_MORE := 4  ## and how much more each time.
const GIFT := 5  ## Pieces of copper, for the first.
const GIFT_MORE := 3  ## Each one after costs this much more than the last.
const GOOD_FRIENDS := 65  ## From here on they have more to teach.
const REGARD_REFUSES := 20  ## Below this they won't trade, but may take a gift.
## What their town has to trade, against what a few people can carry to the colony.
const TOWN_FOOD := 150  ## Percent.
## The same for those who go by boat, which is soon there and back, and the percent of the usual
## that they are asked, as nobody has to carry it to the colony. John Smith took six or seven men
## for corn in the autumn of 1607, and came home each time with some barrels of it.
const TOWN_FOOD_BY_BOAT := 100
const TOWN_ASKS_BY_BOAT := 70
const TRADERS_GO := 6
const TOWN_SEED := Vector2i(4, 7)
const GAVE_GLUT := 3000  ## Having parted with this much lately halves what they can spare, in hundredths.

## A root for the sick lasts so many days. Meanwhile, this percent as many of them die.
const ROOT_LASTS := 40
const ROOT_SAVES := 50
const ROOT_FOR := 5  ## They think of it when so many are sick.

## What they teach.
const WEIR_CATCH := 150  ## Percent.
const WEIR_HANDS := 2  ## Where people choose their own work, so many work a weir,
const WEIR_TIMES := 3  ## each catching as much as this many with a net.
const WEIR_BREEDS := 140  ## Percent. A weir lets the small ones through.
const BEANS_HARVEST := 120  ## Percent.
const BEANS_HOEING := 70  ## Percent. Beans shade out the weeds.
## Smoking over racks, with the fish carried on poles: people smoke, carry and get out of the
## wood this many times as much.
const RACKS := 2
const TOLD_OF := 2  ## Patches of dark earth, and green hollows, that they tell of at a time.
const REGARD_STAYS_AWAY := 15  ## Below this they don't come for a while.
const STAYS_AWAY_DAYS := 120
const REGARD_TRIES_AGAIN := 25

## Their harvest depends on the rain from May to August.
const GROWS_FROM := 5
const GROWS_TO := 8
const WET_SUMMER := 20  ## Days of rain in a normal one.
const WORST_HARVEST := 40
const BEST_HARVEST := 130

## How long someone with nothing to do waits before looking for work again.
const RETRY_TICKS := 20
