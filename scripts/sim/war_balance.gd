extends RefCounted
## The numbers for everything to do with fighting. They are kept apart from balance.gd so that
## all of it can be taken out again: see war.gd.

## The switch for all of it. When this is false no game has any fighting, and nothing to do with
## it is ever offered. A game that was saved with it keeps it.
const ON := true

# --- Arms and training ---
const ARMS := 20  ## Matchlocks in the ships' chests. Those in the stores are for hunting.
const ARMS_SENT := 6  ## More with each ship that brings settlers,
const ARMS_SENT_OFTEN := 2  ## or where small ones come often.
const HALBERDS := 10  ## Those who fight with these once the matchlocks are given out.
const UNTRAINED := 40  ## How well the men at a bulwark fight, where the trained are 100 and anyone else 0. See training.gd.
const GUARD_STINT := 45  ## Ticks before they look round for something else to do.
const WORTH_GUARDING := 20  ## Barrels.
const GUARDS_COVER := 12.0  ## Cells from their bulwark or tower within which nobody creeps up on people.

# --- Ambushes on whoever carries water. See ambush.gd ---
const AMBUSH_AT_WAR := 25  ## Percent a day, with all of the way unguarded.
const AMBUSH_BELOW := 85  ## In peace, only by those who like the colony less than this,
const AMBUSH_MOST := 15  ## and so often if they can't bear it.
const AMBUSH_HITS := 1300  ## Percent of ARROW_HITS: they let them come close, and nobody is looking.
const AMBUSH_KILLS := 30  ## In place of KILLS.

# --- The palisade ---
const WALL_MOST := 500  ## Cells, in one go.
const GATE_CLEAR := 3  ## Cells from a corner to a gate, at least, so that there is room for a bulwark.
const SCRAP := 60  ## Cells. Smaller than this with nothing on it, land between a wall and the water is only a bit of bank.
## Half loads of lumber for each Palisade.Part, and person-ticks to put it up. A post takes four days, so
## that forty men take two weeks or so for a camp. At Jamestown it was 19 days.
const HALF_LOADS := {1: 1, 2: 4, 3: 12}
const WALL_WORK := {1: 640, 2: 960, 3: 1920}
const WALL_STINT := 200  ## Before a builder moves along.
## What is lost by walking from one part of it to the next, for saying how long it will take, and the loads
## that are brought to it in a day.
const WALL_MOVING := 1.2
const CARRIED_A_DAY := 12
const AT_HAND := 12  ## Loads that they keep by them while they build, or one for each of them if there are more.

# --- Bulwarks ---
const BULWARK_REACH := 12.0  ## Cells each way along the wall that nobody can climb,
const MEN_TO_COVER := 2  ## with so many men there. More of them only make it stronger.
const BULWARK_SHOOTS := 12.0  ## Cells. They are up high, with something to rest a gun on.

# --- When they come ---
const FIRST_ATTACK := Vector2i(10, 14)  ## 24 to 28 May. It was the 26th.
const FIRST_AFTER := 8  ## At least so many days after the quarrel.
const FIRST_SIZE := 200
const SNIPES := 5  ## Times they shoot from the grass, after it, unless a palisade puts an end to it.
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
const FIELD_ANGERS := 2  ## For each field,
const FIELDS_MOST := 12
const SHIP_ANGERS := 3  ## each ship that has brought more people,
const SHIP_ANGERS_OFTEN := 4  ## The same in Survival. By the third, in November, even friends who have had gifts begin to press.
const SHIPS_MOST := 12
const FAR_OUT := 22.0  ## and each building farther than this from the landing place, in cells.
const FAR_FROM_FORT := 32.0  ## The same from the middle of the fort at Jamestown, where there is an island to fill.
const FAR_ANGERS := 2
const FAR_MOST := 10
## Where people choose their own work, each building counts, and each so many cells of palisade, with no most to it.
const BUILDING_ANGERS := 1
const WALL_EVERY := 10
## What they think of the colony wears away there, every so many days by a point for each so much that it has grown.
const FADES_EVERY := 10
const FADES_BY := 20
const FRIENDS_ABOVE := 50  ## Each point of regard above this calms them by one there.
## There they raid as long as they are this angry, which is less than would make them go to war. Each raid is bigger than the last.
const RAIDS_AT := 18
const RAIDS_APART := Vector2i(30, 50)  ## Days from one to the next.
const RAID_SIZES: Array[int] = [8, 14, 22, 34, 50, 75, 110]  ## The first, the second and so on,
const RAIDS_IN_THE_END := Vector2i(150, 200)  ## and all after those.
## There, one with fewer than WATCHED_FROM goes on while everything else does, and only those near it come to it.
const WATCHED_FROM := 60
const TICKS_AT_ONCE := 2  ## Of the fight, to each of the colony's.
const CALLED_NEAR := 14.0  ## Cells from what they are after within which everyone hides or fights,
const ANSWERS_WITHIN := 30.0  ## and from where a few with guns come to help.
const RUN_INTO := 7.0  ## Cells from a raider at which someone going about their work sees what is happening.
const LOOKS_UP := 12  ## Ticks between looking for those.
const GREAT_FIRES := 45  ## Buildings that they burn: one for each so many of them.
const WALL_FIRES := 80  ## The same for bulwarks, in a palisade that is in their way.
const WALL_TORCHING := 105  ## Ticks that someone with fire has to stay alive beside one,
const MAN_DOUSES := 17  ## and more for each man in it.
const BROKE_ANGERS := 16  ## For each time the governor's word was broken.
const TREES_BEFORE := 250  ## Felled before they mind, and then how many make a point.
const TREES_A_POINT := 25
const TREES_MOST := 14  ## None of these has a most where people choose their own work.
const WEAK_BELOW := 25  ## People fit to fight.
const WEAK_TEMPTS := 6
const GUARDS_PUT_OFF := 8
const WALL_PUTS_OFF := 8
const BLOOD_FADES := 4  ## Days for a point of it.

# --- What they say about it. See patience.gd ---
const SPEAKS_FROM := 5  ## What one part of the colony's growth has to weigh before they speak of it,
const UNEASY_AT := 55  ## with this percent of what would make them come.
const ASKS_ODDS := 15  ## Percent a day that they come with a demand, once it is too much.
const WAITS_FOR_ANSWER := 3  ## Days. With nobody to answer, that is a refusal.
const ASKS_AGAIN := 100  ## Days after one demand before the next.
const WORD_CALMS := 16  ## How much less angry they are while a promise holds, or once they have been paid.
const WORD_LASTS := 120  ## Days.
const TIME_TO_LEAVE := 30  ## Days to take down an outpost.
## Where people choose their own work they may also ask that no trees be felled for a while, or for food,
const WOODS_REST := 60  ## Days.
const FOOD_ASKED := 20  ## Barrels, and how many more each time that they have asked for anything.
const FOOD_ASKED_MORE := 10
const LAND_COPPER := 14  ## To pay instead of promising, and how much more each time.
const LAND_COPPER_MORE := 8
const AGREED_PLEASES := 3
const KEPT_PLEASES := 5
const REFUSED_ANGERS := 6
const BROKE_COSTS := 12
const FORGIVES := 60  ## Days until one broken promise is forgotten.
const REFUSED_LASTS := 45  ## Days after being refused or lied to that they are this likely to come, in percent a day.
const REFUSED_ODDS := 10

# --- Their town. See town.gd ---
const FIGHTERS := {0: 40, 1: 24, 2: 30}  ## By Place.Temper. John Smith counted 40 among the Paspahegh.
const FIGHTER_EVERY := 12  ## Days for them to be one man stronger again.
const RAID_LEAST := 8  ## With fewer than this they don't come.
const AT_HOME := Vector2i(80, 100)  ## Percent of them who are there when someone marches on it.
const DEFENDERS_LEAST := 6
const REBUILDS := 60  ## Days.
const LEAVES_BELOW := 34  ## Percent of their men left with which they can't hold their land.
const BURNING_ANGERS := 30
const BURN_BLOOD := 30  ## On top of what taking their corn costs.
const FRIENDS_AFTER := Vector2i(35, 60)  ## Days until others come to make the colony pay.
const FRIENDS_SEEN := 5  ## Days before that someone sees them about.
const FRIENDS_SIZE := {0: 160, 1: 80, 2: 100}  ## By Place.Temper.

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

# --- Peace ---
const WAR_ODDS := 7  ## Percent each day, at least, that they get ready to come again while there is a war.
const PEACE_COPPER := 12
const WAR_COPPER := 8  ## More than that, to end a war that has never been settled.
const HALF_ODDS := 20  ## Percent, and half of what they think of the colony, that they would take half.
const ENVOYS := 6  ## People who go to ask for it.
const PEACE_REGARD := 38
## Where people choose their own work, a peace that was paid for keeps every raid off for so many days, however much the colony has grown.
const PEACE_LASTS := 120
const PEACE_GROWTH := 5  ## It costs a copper more for so many points of what they mind about its growth.
const PEACE_AGAIN := 30  ## Days before it ends from which more can be paid for.

# --- Marching on their town ---
const MARCHERS: Array[int] = [10, 18, 30]  ## The shallop holds 18, and any more go on foot.
const DEMAND_BLOOD := 14
const SEIZE_BLOOD := 45
const TOWN_KEEPS := 4  ## Times what they would sell that there is in their houses.
const TOWN_KEEPS_LEAST := 24

# --- The fight. Distances are in cells, and times in ticks of the fight, 12 a second. ---
const SEEN_AT := 17.0  ## How far off the alarm is raised, and how much farther with guards.
const GUARDS_SEE := 9.0
const CALLED := 45.0  ## Everyone within this comes in.
const EASE := {0: 100, 1: 70, 2: 60, 3: 25}  ## What a place counts for, in percent, by Approach.Way: how they could get there.
const EASE_TO_ROB := {0: 100, 1: 70, 2: 40, 3: 0}  ## The same for those who only come to rob.
const LANDS_WITHIN := 40.0  ## The farthest from a place that they get out of their canoes.
const SHORE_KEPT := 16.0  ## Cells from a bulwark with men at it that nobody lands,
const LANDS_ROOM := 4  ## and how much shore they need, in cells.
const HELPS_WITHIN := 22.0  ## Cells from the middle of the colony that men with guns go to keep raiders off a building.
const WAITS := 8  ## With nobody to choose, people do what they would think of first.
const SHUTS_AFTER := 190
const GATE_NEAR := 4.0  ## With raiders this close to it a gate is shut, whoever is still outside.
const RUNS := 190  ## Percent of a walk.
const FOE_RUNS := 165
const FLEES_AT := 205
const BOW_RANGE := Vector2(5.0, 7.0)
const REAR_RANKS := 10.5  ## How far off those behind them shoot, over their heads, when they are all there.
const BOW_LOADS := Vector2i(20, 36)
const ARROW_HITS := 62  ## In 1,000, close to, at someone in the open.
const MUSKET_RANGE := 9.0
const MUSKET_LOADS := 78  ## For someone who knows nothing of it.
const TRAINING_SAVES := 30
const MUSKET_HITS := 250  ## In 1,000, close to.
const ARMING := 110  ## To get a gun and light the match, for those who aren't on guard.
const ARMING_AT_WORK := 40  ## The same for a small raid where people choose their own work: they keep them by them.
const MATCH_LIT := Vector2i(12, 45)  ## Until those near a few in the grass shoot back at them there. They have some to spare,
const SNIPES_EACH := 5  ## and shoot so often each, in place of twice,
const CREEPS_FOR := 500  ## Ticks that a few go after someone, before they give it up,
const LOSES_SIGHT := 20.0  ## and how many cells from where he was they still see him.
const FOG_WITHIN := 12.0  ## Cells farther off that so many come from, if nobody can see them there.
const SKIRMISH_LASTS := 300  ## for so long at the most.
const COVER_WALL := 88  ## Percent of shots stopped.
const RUSHES := 16.0  ## How far someone behind a wall runs to where they are getting over.
const CLIMBS_EVERY := 85  ## Ticks between looking for a stretch that nobody is watching.
const WHERE_THEY_COME := 40  ## Percent of the men with no bulwark who stand on that side of it. The rest watch what else is unprotected.
const CRESCENT_AT_A_WALL := 0.7  ## How far to each side they come from at a great attack, in radians, if there is a wall.
const HIDES := Vector2(15.0, 34.0)  ## How far off they are out of sight again.
const FROM_FAR := 45.0  ## The farthest off they come out of the woods.
const CLIMB := 64  ## To get over it.
const CLIMBERS := 9  ## At a time,
const RUSHERS := 16  ## and in a rush.
const SWARMS := 30  ## At a great attack on a wall that nobody is shooting from.
const WAY_ROUND := 34.0  ## Cells farther than straight ahead that they will go to get round a wall.
const LOOKS_FOR_WAY := 30  ## Ticks between looking for the best way in.
const FORCES := 90  ## Ticks to break a gate open.
const RUSH_FROM := 40  ## So many of them would climb a wall under fire,
const RUSH_ODDS := 10  ## if there are as many of them to each man at the bulwark there.
const GREAT_BURNS := 2  ## Buildings that they set alight at the first great attack, if there is no wall.
const BURNS_TWO_FROM := 60  ## Smaller raids set one building alight, and larger ones two.
const TORCHERS := 6  ## Others take over from those who fall.
const TORCHING := 70
const PEOPLE_FIRST := 2.5  ## Cells. With someone this close, they see to him before any building.
const TORCH_WITHIN := 45.0
## In Survival, a great raid goes from house to house. So many of them at a building that people hide in, with no wall between,
## break in within so many ticks. So many percent of those inside die, and the rest have to run for another.
const BREAK_IN := 5
const BREAKING_IN := 60
const BREAK_IN_KILLS := 35
const LOOKS_AT_DOORS := 6  ## Ticks between counting who stands at each.
const AT_THE_DOOR := 3.0  ## Cells from its walls.
const HOUSE_FIRES := 15  ## Buildings they burn if there is no wall round the place they come to: one for each so many of them.
const HIDES_IN := 10  ## People that a building with no beds has room for, while there is fighting.
const OPEN_DOOR := 25.0  ## Cells farther that people run to hide where raiders can't walk to,
const NO_ROOF := 10.0  ## and that they run to get under a roof there.
const COVER_HOUSES := 45
const COVER_TOWER := 50
const TOWERS_BURN_FROM := 50  ## So many of them go for a watchtower with fire, whoever is in it.
const COVER_TREE := 45
## How many of a raid shoot at a time, and never more than half, while the rest hang back. At a great attack all of them do, but
## no more of their arrows hit anyone than those of HIT_AS_MANY would.
const ENGAGED := 34
const HIT_AS_MANY := 42
const HIT_IN_THE_OPEN := 130  ## The same for those with no wall between them and a great attack.
const SIDE_BY_SIDE := 3  ## In a cell, before others look for room elsewhere,
const LOOKS_ROUND := 24  ## and how many places they think of.
const HANGS_BACK := 11.0
const REACH := 1.35  ## To hit someone by hand.
const BLOW_EVERY := 14
const CLUBS_HIT := 8  ## Percent of blows,
const HALBERDS_HIT := 34
const BUTTS_HIT := 20  ## and those of a musket used as a club.
const TRAINING_STEADIES := 35  ## Percent fewer hits on those who know how to stand together.
const KILLS := 12  ## Percent of those hit who die there and then.
const KILLS_IN_THE_OPEN := 32  ## The same, with no wall between, at a great attack.
const FOE_KILLS := 25
const WOUND_DAYS := Vector2i(6, 13)
const WOUND_KILLS := 25  ## Percent of the danger there is in any other sickness.
const BREAKS := {0: 18, 1: 28, 2: 28, 3: 15, 4: 34}  ## Percent of them down when they give up, by Battle.Kind.
const BREAKS_IN_THE_OPEN := 26  ## At a great attack on people with no wall.
const BREAKS_FOR_HOME := 55  ## With their town about to burn.
const LASTS := {0: 780, 1: 560, 2: 560, 3: 120, 4: 900}
const MEN_BREAK := 34
const NOTHING_FOR_THEM := 260  ## When all there is to rob is behind the wall.
const TOO_LONG := 1500
const EACH_TAKES := 2  ## Barrels.
const EACH_BURNS := 1  ## Squares of a crop, each way, that a fire gets from each raider who came for the fields,
const TORCH_SPREADS := 3  ## and from the one that is lit in any other raid.
const LOOTING := 45
const GUNS_FROM := 400  ## The ship's guns, once they have been run out.
const GUNS_EVERY := 45
const GUNS_AT_THE_FORT := Vector2i(100, 18)  ## The same two where the story of the fort is told, so that the first attack is a warning. See fort.gd.
## The one on a bulwark, in Survival. See cards.gd.
const CANNON_CREW := 2
const CANNON_EVERY := 110  ## Ticks.
const CANNON_REACH := 24.0
const CANNON_NEAREST := 3.0  ## It can't be pointed any lower.
const CANNON_HITS := 35  ## Percent of those where it strikes.
const CANNON_DRAWS := 14  ## Cells of wall that are worth as much to raiders as burning it.
const CANNON_ANGERS := 5
const GUN_REACH := 48.0
const GUN_BURST := 1.9
const GUN_SCARES := 8  ## As much as this many men down.
