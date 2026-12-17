extends RefCounted
## Every tunable number in the simulation, in one place.

enum Good { NONE, TIMBER, FOOD }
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
const LOAD := {Good.TIMBER: 1, Good.FOOD: 3}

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
const KEPT_FIREWOOD := 4  ## Builders leave timber alone until each kitchen has this.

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

## Food that spoils in a day, out of every 10,000 barrels: in the open, in a
## storehouse on dry ground, and in one with marsh all round it. Rain doubles the
## first.
const SPOIL_OPEN := 100
const SPOIL_STORED := 10
const SPOIL_DAMP := 60
const SPOIL_OUT_OF := 10000
const DAMP_REACH := 2  ## Marsh this near makes the ground damp.
const DAMPEST := 8  ## Tiles of it that are as bad as it gets.

## How long someone with nothing to do waits before looking for work again.
const RETRY_TICKS := 20
