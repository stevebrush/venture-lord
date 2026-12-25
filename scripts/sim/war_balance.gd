extends RefCounted
## The numbers for everything to do with fighting. They are kept apart from balance.gd so that
## all of it can be taken out again: see war.gd.

## The switch for all of it. When this is false no game has any fighting, and nothing to do with
## it is ever offered. A game that was saved with it keeps it.
const ON := true

# --- Arms and drill ---
const ARMS := 20  ## Matchlocks in the ships' chests. Those in the stores are for hunting.
const ARMS_SENT := 6  ## More with each ship that brings settlers.
const HALBERDS := 10  ## Those who fight with these once the matchlocks are given out.
const DRILL_GAIN := 10  ## Of 100, for a Saturday.
const DRILLS_WITHIN := 12.0  ## Cells from the guardhouse. It takes a day to walk that far.
const GUARD_GAIN := 3  ## For a day on guard.
const GUARD_STINT := 45  ## Ticks in one place, on their rounds.
const WORTH_GUARDING := 20  ## Barrels.
const GUARDS_COVER := 12.0  ## Cells from their house within which nobody creeps up on people.

# --- The palisade ---
const WALL_MOST := 130  ## Cells, for one crew to build.
const YARD_LEAST := 12  ## Cells of ground that are worth calling a yard,
const YARD_MOST := 900  ## and that anyone could keep watch over. They would come over the water in canoes otherwise.
const GATES_MOST := 4  ## For the game to suggest, and how far apart.
const GATES_APART := 9.0
const CELLS_A_LOAD := 2.0  ## Of wall, from a load of lumber.
const WALL_WORK := 640  ## Person-ticks for each cell: four days. Forty men take two weeks or so, and at Jamestown it was 19 days.
const WALL_STINT := 70  ## Before a builder moves along.

# --- When they come ---
const FIRST_ATTACK := Vector2i(23, 27)  ## 24 to 28 May. It was the 26th.
const FIRST_AFTER := 8  ## At least so many days after the quarrel.
const FIRST_SIZE := 200
const SNIPES := 5  ## Times they shoot from the grass, after it, unless a palisade puts an end to it.
const SUES_AFTER := 6  ## Days from when it is up until they come in peace. That was in the middle of June.
const SNIPES_APART := Vector2i(4, 7)
const SNIPE_SIZE := Vector2i(5, 8)
const SNIPE_FAR := 11.0  ## Cells from the middle of things that someone has to be.
const APART := 24  ## Days from one raid to the next, at least.
const ANGRY_FROM := 20  ## See War.causes(). Below this they never come.
const SIGNS_FIRST := Vector2i(4, 8)  ## Days from when strangers are seen until the raid.
const RAID_SIZE := Vector2i(14, 45)
const ALLIES_CARE := 15  ## Regard lost with those farther off when their neighbors are attacked.

# --- What makes them angry ---
const DISLIKED_BELOW := 42
const OUTPOST_ANGERS := 9
const TREES_BEFORE := 250  ## Felled before they mind, and then how many make a point.
const TREES_A_POINT := 25
const TREES_MOST := 14
const WEAK_BELOW := 25  ## People fit to fight.
const WEAK_TEMPTS := 6
const PAID_TEMPTS := 6  ## For each time they were bought off, for a while.
const GUARDS_PUT_OFF := 8
const WALL_PUTS_OFF := 8
const BLOOD_FADES := 4  ## Days for a point of it.

# --- Neighbors in Survival, by Place.Temper ---
## Friendly ones put up with nearly anything but blood. The others want the colony gone, and
## say so once, and then come. Friendship, guards and a wall make them think again.
const FRIENDLY_REGARD := 15  ## More than usual, at first.
const FRIENDLY_FROM := 38  ## In place of ANGRY_FROM.
const LAND_ANGERS := 36
const LAND_REGARD := 50  ## At this they no longer mind so much, and at 100 not at all.
const WARNS := Vector2i(8, 11)  ## The day they tell the colony to go,
const COMES_AFTER := Vector2i(9, 13)  ## and how many days later they come.
const AGGRESSIVE_SIZE := 110
const PEACE_AFTER := Vector2i(16, 24)  ## Days until they come to talk. Sooner, if there is a wall.

# --- Peace ---
const PEACE_COPPER := 12
const PEACE_REGARD := 38

# --- Marching on their town ---
const MARCHERS: Array[int] = [10, 18]  ## As many as the shallop holds.
const DEFENDERS := Vector2i(26, 40)
const DEMAND_BLOOD := 14
const SEIZE_BLOOD := 45
const TOWN_KEEPS := 4  ## Times what they would sell that there is in their houses.
const TOWN_KEEPS_LEAST := 24

# --- The fight. Distances are in cells, and times in ticks of the fight, 12 a second. ---
const SEEN_AT := 17.0  ## How far off the alarm is raised, and how much farther with guards.
const GUARDS_SEE := 9.0
const CALLED := 45.0  ## Everyone within this comes in.
const WAITS := 8  ## With nobody to choose, people do what they would think of first.
const SHUTS_AFTER := 190
const GATE_NEAR := 4.0
const RUNS := 190  ## Percent of a walk.
const FOE_RUNS := 165
const FLEES_AT := 205
const BOW_RANGE := Vector2(5.0, 7.0)
const BOW_LOADS := Vector2i(20, 36)
const ARROW_HITS := 62  ## In 1,000, close to, at someone in the open.
const MUSKET_RANGE := 9.0
const MUSKET_LOADS := 78  ## For someone who has never drilled.
const DRILL_SAVES := 30
const MUSKET_HITS := 250  ## In 1,000, close to.
const ARMING := 110  ## To get a gun and light the match, for those who aren't on guard.
const COVER_WALL := 88  ## Percent of shots stopped.
const MAN_COVERS := 3  ## Cells of wall that one man can keep people off.
const WATCHES := 1.7  ## How far along it he sees to it himself,
const RUSHES := 16.0  ## and how far he runs to where they are getting over.
const CLIMBS_EVERY := 85  ## Ticks between looking for a stretch that nobody is watching.
const WHERE_THEY_COME := 40  ## Percent of the men who stand on that side of it. The rest watch the whole of it.
const FROM_FAR := 45.0  ## The farthest off they come out of the woods.
const CLIMB := 64  ## To get over it.
const CLIMBERS := 9  ## At a time.
const OVERRUN := 7  ## Of them inside, when everyone falls back to the yard within, if there is one.
const COVER_HOUSES := 45
const COVER_TREE := 45
const ENGAGED := 34  ## How many of them shoot at a time, and never more than half. The rest hang back.
const HANGS_BACK := 11.0
const REACH := 1.35  ## To hit someone by hand.
const BLOW_EVERY := 14
const CLUBS_HIT := 8  ## Percent of blows,
const HALBERDS_HIT := 34
const BUTTS_HIT := 20  ## and those of a musket used as a club.
const DRILL_STEADIES := 35  ## Percent fewer hits on those who know how to stand together.
const KILLS := 12  ## Percent of those hit who die there and then.
const FOE_KILLS := 25
const WOUND_DAYS := Vector2i(6, 13)
const WOUND_KILLS := 25  ## Percent of the danger there is in any other sickness.
const BREAKS := {0: 18, 1: 28, 2: 28, 3: 15, 4: 34}  ## Percent of them down when they give up, by Battle.Kind.
const LASTS := {0: 780, 1: 560, 2: 560, 3: 120, 4: 900}
const MEN_BREAK := 34
const NOTHING_FOR_THEM := 260  ## When all there is to rob is behind the wall.
const GETS_BACK := 150
const TOO_LONG := 1500
const EACH_TAKES := 2  ## Barrels.
const LOOTING := 45
const GUNS_FROM := 280  ## The ship's guns, once they have been run out.
const GUNS_EVERY := 70
const GUN_REACH := 48.0
const GUN_BURST := 1.9
const GUN_SCARES := 7  ## As much as this many men down.
