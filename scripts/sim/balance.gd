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
const CHOP_TICKS := 4 * TICKS_PER_DAY
const TIMBER_PER_TREE := 3

## How much of each good one person carries at a time.
const LOAD := {Good.TIMBER: 1, Good.FOOD: 3}

## Weather, in days: the shortest and longest spells. It rains about one day in
## six. The sky gives a day's warning.
const RAIN_DAYS := Vector2i(1, 3)
const DRY_DAYS := Vector2i(4, 16)
const RAIN_WARNING := TICKS_PER_DAY

## How long someone with nothing to do waits before looking for work again.
const RETRY_TICKS := 20
