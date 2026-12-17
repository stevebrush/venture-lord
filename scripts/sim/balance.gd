extends RefCounted
## Every tunable number in the simulation, in one place.

enum Good { NONE, TIMBER, FOOD, CORN, SEED }
enum Skill { NONE, CARPENTER, WOODSMAN }

## Time. The calendar and walking speed are deliberately not to scale: people
## move at a pace that is pleasant to watch while the days go by.
const TICKS_PER_DAY := 160
const START_YEAR := 1607
const START_MONTH := 5
const START_DAY := 1

## Starting party and stores.
const START_SETTLERS := 100
const START_FOOD := 180  ## Barrels.
## Loads, from the ship. Enough for a lumber camp, a cook fire and a storehouse.
const START_LUMBER := 55
const START_COPPER := 60  ## Pieces, for trading. Only England can send more.
const START_AXES := 20  ## Only England can send more. One per person at a camp.
const START_SKILLS := {Skill.CARPENTER: 8, Skill.WOODSMAN: 10}

## Movement, in tiles per tick on open ground. Costs divide the speed.
const WALK_SPEED := 0.08
const COST_OPEN := 1.0
const COST_MARSH := 2.5
const COST_TREE := 1.0  ## Added to the ground's own cost.

## Skilled people do their own kind of work this many times as fast: carpenters
## at building, woodsmen at felling trees.
const SKILL_RATE := 2

## Work, in ticks for one person without the skill for it.
## A tree gives its timber a load at a time, so one lasts a while but starts
## paying at once.
const CUT_TICKS := 4 * TICKS_PER_DAY / 3  ## For one load.
const TIMBER_PER_TREE := 9
const CHOP_TICKS := CUT_TICKS * TIMBER_PER_TREE

## How much of each good one person carries at a time.
const LOAD := {Good.TIMBER: 2, Good.FOOD: 3, Good.CORN: 3, Good.SEED: 2}

## What people can eat, in the order cooks use it. Seed corn isn't food, and keeps
## until it is planted.
const FOODS: Array[Good] = [Good.FOOD, Good.CORN]

## Weather, in days: the shortest and longest spells. It rains about one day in
## six. The sky gives a day's warning.
const RAIN_DAYS := Vector2i(1, 3)
const DRY_DAYS := Vector2i(4, 16)
const RAIN_WARNING := TICKS_PER_DAY

## Food. Hunger is counted in ticks of rest: a tick of rest adds one, and a tick
## of hard work adds TOIL. A meal is what a week of rest takes, so dinner is a
## weekly event. At rest, 100 people get through about 2 barrels a day.
const TOIL := 2
const DINNER_DAYS := 7
const MEAL := DINNER_DAYS * TICKS_PER_DAY
const MEALS_PER_BARREL := 7
const SECOND_HELPING := 1.5  ## The most anyone eats at once, in weeks of food.
const BARREL := MEAL * MEALS_PER_BARREL
const EAT_TICKS := 20
const BELL_EVERY := 7  ## Days between dinners, until the player changes it.
## When it is time to ring, the bell waits up to this long for enough meals.
const BELL_PATIENCE := 2 * TICKS_PER_DAY
const DINNER_WAIT := 2 * TICKS_PER_DAY  ## How long people wait for the cooks.

## Days of rest without food before someone is hungry, then starving. Hard work
## gets there twice as fast.
const HUNGRY_AT := 14 * TICKS_PER_DAY
const STARVING_AT := 28 * TICKS_PER_DAY

## Health is counted in whole numbers, since saving rounds off decimals. One
## point of a hundred is a day's worth of ticks, so these are points in a day.
const HEALTH_POINT := TICKS_PER_DAY
const HEALTH := 100 * HEALTH_POINT
const HEALING := 2
const HUNGRY_HARM := 1
const STARVING_HARM := 6
const WEAK_AT := 50 * HEALTH_POINT  ## Below this, people work at half speed.

## Cooking and fishing, in ticks for one person.
const COOK_TICKS := TICKS_PER_DAY / 2  ## For a barrel.
const MOST_MEALS := 120  ## That one kitchen can have ready.
const FISH_TICKS := 8 * TICKS_PER_DAY  ## For a barrel.

## Firewood. A kitchen starts with some deadwood from clearing the ground.
const BARRELS_PER_LOAD := 2  ## Cooked over each load of timber.
const START_FIREWOOD := 3
const MOST_FIREWOOD := 6
const LOW_FIREWOOD := 4  ## With less than this, cooks see to it before anything else.

## Fishing spots along the shore. Fish are counted in thousandths of a barrel.
## They breed fastest when a spot is half full, giving FISH_A_WEEK, and only
## slowly when there are hardly any left.
const NEAR_SPOTS := 4  ## Within NEAR_SHORE rows of the landing place.
const FAR_SPOTS := 4  ## Further off than that.
const NEAR_SHORE := 20
const SPOTS_APART := 7
const FISH := 1000  ## A barrel of them.
const MOST_FISH := 40 * FISH  ## At one spot.
const FISH_A_WEEK := 2 * FISH
const FEWEST_A_DAY := FISH / 14  ## What comes in from the sea, however few are left.

## Exploring.
const TOWN_TRIP_DAYS := 8  ## There and back, with the walk out.
const SHORE_TRIP_DAYS := 5
const LEAST_AWAY := TICKS_PER_DAY  ## However long they took to get out of sight.
## The shore wants numbers: the more people, the more of it they cover and the safer
## they are.
const PEOPLE_PER_SPOT := 6  ## For each fishing spot found, the nearest first.
const SAFE_ON_SHORE := 30
const SHORE_DANGER := 1  ## Chances in a hundred, for each person short of that.
## The town wants judgment: too few are easy prey, and too many look like an attack.
const SAFE_IN_TOWN := 22
const TOWN_DANGER := 3
const HOSTILE_DANGER := 25  ## Added if the neighbors think badly of the colony.
const HOSTILE_BELOW := 35
const RESPECTED := Vector2i(16, 25)  ## A party of this size makes a good impression.
const REGARD_RESPECT := 5
const REGARD_CROWD := -15  ## The worst that too many can do. One less for each.
const MOST_LOST := 3  ## One in this many, when a party comes to grief.
const SHORE_WALK := 18  ## Rows along the shore before a party is out of sight.

## Food that spoils in a day, out of every 10,000 barrels: in the open, in a
## storehouse on dry ground, and in one with marsh all round it. Rain doubles the
## first.
const SPOIL_OPEN := 100
const SPOIL_STORED := 10
const SPOIL_DAMP := 60
const SPOIL_OUT_OF := 10000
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
const GROW_DAYS := 100
const FIELD_HARVEST := 100  ## Barrels from a field well hoed, in a normal summer.
const PICK_TICKS := TICKS_PER_DAY / 2  ## For a barrel.
## Hoeing that keeps the weeds down, in people who never stop. With the walking
## and the dinners, one person manages HOEING_PACE percent of that.
const FIELD_HANDS := 3
const HOEING_PACE := 75
const HOE_STINT := 60  ## Ticks in one part of the field before moving along.
const DIG_STINT := TICKS_PER_DAY
## Harvests as a percentage: never hoed, in the driest summer and in the wettest.
const WEEDY_HARVEST := 25
const DRY_HARVEST := 40
const WET_HARVEST := 120
const MARSH_HARVEST := 60  ## With marsh along two sides. Corn hates wet feet.
const WET_DAYS_WANTED := 15  ## While it grows.

## Trade with the neighbors. Worth is in units of its own, by month from January.
## Food is dear in spring, when last year's is running out, and cheap after the
## harvest. Seed corn is dear while it can be planted, and cheap for the rest of
## the year, for anyone who can wait.
const TRADER := "Namontack"
const FOOD_WORTH: Array[int] = [100, 110, 130, 140, 140, 130, 120, 100, 70, 70, 75, 90]
const FOOD_TO_SPARE: Array[int] = [12, 10, 8, 8, 8, 10, 10, 12, 20, 22, 18, 14]
const SEED_IN_SEASON := 320  ## Percent of what a barrel of food is worth.
const SEED_OUT_OF_SEASON := 120
const SEED_TO_SPARE := Vector2i(2, 4)
const COPPER_WORTH := 50
const AXE_WORTH := 600
const WANTED := 130  ## Percent, for whichever they want more this time.
## Having had this much lately halves what any more is worth, in hundredths.
const COPPER_GLUT := 3000
const AXE_GLUT := 800
const GLUT_LASTS := 98  ## Percent left after a day.

const FIRST_VISIT := Vector2i(4, 7)  ## Days after there is a trading post.
const DAYS_BETWEEN_VISITS := Vector2i(12, 18)
const VISIT_DAYS := 5  ## The longest they wait for an answer.
const COMES_FROM := Vector2i(14, 24)  ## Tiles inland of the trading post.

## What they think of the colony, out of 100.
const REGARD := 50
const REGARD_TRADED := 4
const REGARD_NO_TRADE := -2
const REGARD_GIFT := 6
const GIFT := 5  ## Pieces of copper.
const REGARD_STAYS_AWAY := 15  ## Below this they don't come for a while.
const STAYS_AWAY_DAYS := 60
const REGARD_TRIES_AGAIN := 25

## Their harvest depends on the rain from May to August.
const GROWS_FROM := 5
const GROWS_TO := 8
const WET_SUMMER := 20  ## Days of rain in a normal one.
const WORST_HARVEST := 40
const BEST_HARVEST := 130

## How long someone with nothing to do waits before looking for work again.
const RETRY_TICKS := 20
