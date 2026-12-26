# Venture Lord — Game Plan

**The design is [docs/game-mechanics-and-overview.md](docs/game-mechanics-and-overview.md).** It says what the game is. This file says how we get there from the prototype: what was decided beyond the design, what comes next, and what the prototype does and taught us. Where the two disagree, the design wins, except for what is listed under "Decisions beyond the design".

**Fun comes first.** Anything accurate but tedious gets cut. Every choice should cost something, and some should come back months later.

## Decisions beyond the design

- **How often the neighbors come is set by feel, not history.** They came every couple of weeks at first, which felt too often to a player for whom a month was then four minutes. In fact it was more often still at its height: in the winter of 1608, Smith wrote, Powhatan sent presents once or twice a week, and Pocahontas brought food every four or five days (*A True Relation* and *The Generall Historie*). By that autumn many towns had little to sell, or hid. Each visit now brings about twice as much, and parties can go to the town in between.
- **A year is about 82 minutes at normal speed,** at 13.5 seconds a day, to be like RollerCoaster Tycoon. It was 8 and then 12, which were too fast in play.
- **An expedition is one choice, like a building,** where the design has the player pack the food, pick one of three parties and watch them stop to eat. That was a packing puzzle, and a party could fail for a reason nobody had explained. Now each way has one trip at a time, with its price and what it brings on one card. The price is paid when they leave, they neither eat nor stop, and what the card promises is always there. The choice is which trip, and when.
- **The neighbors are neutral at first, and gifts go both ways.** Meeting them is always safe, and leaves them neither friendly nor hostile. They bring a gift only in return for one, on their next visit. What they think still changes with trade, gifts, being sent home with nothing, and the dead lying about.
- **Refactor, don't restart.** The simulation is kept and changed a system at a time. The tests pass after every step.
- **3D with a fixed, angled camera** instead of 2D sprites, so that it still looks isometric. It makes elevation, turning the map, animation and fog easier. The 3D test scene (step 2 below) bore this out on looks, speed and clicking.
- **The report to England is on hold.** The idea was that the player chooses what to tell London, what to hide and what to ask for, and the next evaluation answers it. The evaluation works without it, as in the design, and judges things as they are. See "The Report to England" below for the idea, if it is wanted after all.
- **The Mobile renderer,** not Compatibility, which was about 15 times slower at animating people. The price is that the game can't run in a web browser.
- **One game for all three years,** not a session for each with its own goals and ending. The three years take about four hours at normal speed, 49 minutes at 5 times and 25 at 10 times. Separate years would be easier to balance, and nobody would lose hours to a bad first summer, but what was done in one year has to be lived with in the next, and that is the game. To be split up after some play tests if it proves tedious. The way would then be to give each year its own question and verdict, and to let a game begin at the start of any of them.
- **Lumber camps stay.** The design doesn't say how woodcutting is organized. A camp is where woodcutters are sent and where logs are stacked.
- **Ships come within a window, not on a date.** Waiting for one is part of the tension.
- **Rations are on or off,** as in the design, once there is a storehouse. The prototype's third level, starvation, is only for those who do not work.
- **100 colonists at the start.** To be tuned later toward the numbers history gives.
- **Normal speed should feel real.** How long a day takes, and so how long three years take (about four hours at today's 13.5 seconds a day), is to be settled by playing.

## From the prototype to the design

| | The prototype | The design |
|---|---|---|
| Goal | Three years, with enough reputation left at the end (done) | The same |
| Judgment | A reputation, a written evaluation with each ship, warnings, and being recalled (done). The orders are still the prototype's | The same, with the design's own objectives for each ship |
| Exploring | Real journeys that lift the fog as they go, each one choice with a set price and reward (done) | Food packed by the player, and a choice of three prepared parties |
| Trade | No post. Visits begin once the smoke has been reached, with a choice of gifts in return for one, and parties can go to trade (done). At Jamestown nobody goes to the smoke: the Paspahegh come to the colony in the first week, as they did | The same, but friendly neighbors bring gifts unasked |
| Fishing stages | Locked until explorers find fish. Need fish hooks (done) | Open from the start, but still beside a fishing hole. Need fish hooks |
| Housing | Bunkhouses from the start, as the design has | Done: houses from the start too, as a gamble. Families come with the second ship |
| Kitchens | Cook fires, then kitchens near a well, with bakers | The same (done) |
| Food | Barrels that are fresh or bad, and rot away in the end (done) | Barrels that are fine, contaminated or spoiled |
| Tools | Axes and fish hooks, kept in a store and fetched before work (done). No guns yet | Axes, guns and fish hooks kept in a store and fetched before work |
| Discipline | None | Theft, desertion, the watch house, and rules from the desk |
| The dead | Bodies that lie where people fall until a graveyard crew buries them, as the design has it | |
| Health | Hunger, bad water and sickness | The same, shown for each person, with disease that varies by month |
| Rations | On or off, once there is a storehouse | The same |
| Starting a game | The Jamestown scenario, on land that is the same every time (a first version). Random land only with a flag | Historical scenarios, and a playground with random conditions |

## Roadmap

1. **Split `colony.gd` by system (done).** It was 3,300 lines and is now the state, the clock, the commands and saving, with a file for each system beside it. Ten recorded games of 500 days played out exactly the same before and after.
2. **The 3D test scene (done).** It has served its purpose and is gone. See "What the 3D test showed" below.
3. **The new ground.**
   - *In the simulation (done).* The map is 160×160, up from 96×96. Hills rise inland to 9 steps, kept for the corners of cells. Each step of slope slows walking by half as much again. Buildings and fields need level ground. A bluff, 3 steps or more in one cell, can't be climbed, but none cuts off any land. Marshes, hollows and dark earth lie level, and the coast is low.
   - *As measured* on 24 maps: hills take away about a fifth of the places for a building near the landing place, and a third of those for a field. The start is no more cramped than it was.
   - *The sea on any side (done).* A map is made from a `Place`, which says which sides the sea is on: one for a coast, two for a cape, three for a peninsula, four for an island. Scenarios and the sandbox will each be a `Place`, with more in it.
   - *The 3D view (done).* The whole game is drawn in 3D, and the 2D drawing is gone. The map turns with Q and E, or the arrows on the small map, which turns too. Trees stay solid, and people behind them are outlined. Exploring moved from E to X.
   - *As measured* on an M2 Pro at 3456×1924: 4 to 15 ms a frame with 100 people, and 12 to 17 with 500.
   - *Fog of war (done).* What nobody has seen lies under mist, and can't be built on or cut. There is mist all round the map too, so that it has no hard edge. What has been seen stays, but is dimmed when nobody is near. People see 7 cells, and one more for each 2 steps up a hill. At the start they know the country for 19 tiles round the landing place, which is further than they can see from it, and the water they came by. Behind the landing place there is always some level, open ground to begin building on, and at least 60 trees within 20 tiles. Explorers show the way they went when they are back, and the neighbors can only be seen coming once they are near someone. It costs about 1 ms a frame.
   - *Later, perhaps:* people could dig ground level. It is something that wants many hands and little lumber.
4. **Food and tools (done, but for guns).**
   - *Food* goes from fresh to bad, and then rots away. Bad food turns the barrels beside it faster, and makes people ill: less if it is cooked. People and cooks take fresh food first. The player clears it out of a store by hand, once a sign says that it is there. The days of food in the top bar count only what is fresh.
   - *Rot spreads fast,* so that the rule is a real choice, and more so on the beach or beside marsh. From 190 barrels on the beach, throwing bad ones out left 158 good ones after 40 days, and keeping them 116. With plenty in store it is best to throw them out. With little left it is best to keep them: with 20 good barrels and 15 bad, people lived 3.5 days longer, which may be enough for a ship. On dry ground so little goes bad that it hardly matters.
   - *Tools* lie at the landing place or in a storehouse. People sent to a lumber camp fetch an axe first, and people sent to a fishing stage a set of hooks, and take them back when they are done. Someone who dies drops theirs where they are. Only tools nobody needs can be traded away. Hooks come with the first settlers (24 sets) and on every ship.
   - *Guns* wait for the hunter's camp and the watch house, since nobody would use one yet.
   - *Barrels stacked outside* a storehouse show whether it is up to a third full, two thirds, or more.
   - *The inventory.* A storehouse has 200 slots, and each barrel or tool takes one, seed corn included. Clicking it shows a grid with a picture of each thing inside, in the style of Resident Evil 4, as the design asks. It is only a display: the player arranges nothing. It is sorted by itself, tools first and then barrels, with bad barrels last, in green. The landing place shows the same grid, with no limit, since ships have to unload somewhere. People move everything off the beach: food first, then seed corn, tools and last of all the barrels that have gone bad, so those are what is left if there isn't room. The first goods ashore are 234 things, so one storehouse doesn't hold them all until some have been eaten.
   - *Nothing can be walled in.* A building can't be placed where nobody could reach it, or where it would cut another off. Before, a cook fire with no way in could stop the game.
   - *As measured* with `tools/balance.gd` on 21 maps over 230 days: people lived 138 days on average before this step, and 140 after it, with spoiling slowed by a third and 190 barrels at the start instead of 180. Fewer were alive at the end, 7 of a hundred against 14. Before those two changes it was 131 days. Once rot was made to spread, with less food going bad to begin with, it was still 140 days for a governor who always keeps bad food, and 146 for one who always throws it out.
   - *Not to be trusted too far:* the tool's governor plays badly, and loses most colonies under the old rules and the new. It did so on the flat map too, so the hills are not to blame. It compares versions. It doesn't say how hard the game is for a person.
5. **Expeditions and trade.**
   - *Real journeys (done).* A party gathers, goes to the end of its trip and home by the same way, and is on the map all the while, under a banner. It shows the country as it goes. There are four ways to go: to the smoke, along the shore either way, and up the river.
   - *One trip each way at a time (done).* The card says how many people, for how long, and the food, what they will find, and the chance of losing people. The sim picks who goes: the idle, the fittest first, with those who have a skill kept at home.
     - *The shore* is two trips each way, the near half and then the rest, and each always has fishing spots. *The river* is one, to its head. *The smoke* is one, and after it there is trading in the town.
     - *Risk:* none for now. What a trip risks is the food it takes. There were deaths on the way home, at a chance shown on the card, and `EXPLORING_RISK` in `balance.gd` brings them back.
     - *Overland* is gone: it was vague about what it would find. Outposts are how the land is explored.
     - *As measured* on nine Jamestown games: 85 of 100 alive after 230 days, against 73 before. Nobody died exploring, and trips take less food and fewer people. To be weighed when the balance is looked at.
   - *The neighbors' town (done)* is a real place, 38 to 50 tiles from the landing place, with houses, and smoke that rises above the mist. Its people go about between the houses and the fire, for show only. Nobody else can build near it. Traders walk from there and back.
   - *How far:* the town is 3 to 5 days' walk in Survival and 8 at Jamestown. People cover about 12 tiles a day on a beach and half that in woods.
   - *The first meeting (done).* When a party first reaches the town, the game stops, the camera goes there, and a window says who the Paspahegh are, how they feel, and what is possible now. The camera then goes back to where it was. It comes up once for each people.
   - *Powhatan (asked for, for later).* See "Powhatan, above them all" under Native Neighbors.
   - *Trade without a post (done).* Once a party has been to their town, the neighbors come every 40 to 60 days, which is 8 to 12 minutes at normal speed, to the storehouse closest to it, or to the landing place before there is one. What is bought or given goes straight in.
   - *Gifts (done).* For each gift of copper, their next visit begins with a choice of three. The first costs 5 copper, and each one after 3 more. Five teach something for good: smoking fish over racks (a smokehouse does twice as much, for half the wood a barrel), girdling (fields can be dug among trees, whose wood is lost), weirs (half as much fish again, and more left to breed), beans among the corn (a fifth more, for less hoeing), and a guide (far less danger inland). The others are a deer, corn, seed corn, or being told where the good land is: the two closest patches of dark earth and the two closest springs that nobody has seen are shown on the map, with a sign over each until someone gets there. That last is always among the first three. Hunting is to come with the hunter's camp.
   - *Trading expeditions (done).* A party can go to their town, where there is more to be had. The bargain is struck in the trade window when they get there, out of what the colony has, and they carry home what it buys. A gift taken there pleases them twice as much, and it is the only way to mend things once they won't trade.
   - *As measured* on 21 maps: 157 days lived against 146, and 29 alive at the end against 11. About half of that is from not having to build a post, and half from gifts.
   - *A river (done).* Most maps have one, from the shore up into the country: wide and salt at the mouth, narrow and fresh above the reach of the tide, about 36 tiles up. It lies at the height of the sea all the way, so the hills come down to it. People can wade it only at fords, the first of them 20 to 27 tiles up, so no land is cut off. An island may have no room for one. The neighbors' town is always on the near side.
   - *What it is for:* fresh river water is as good as a sweet well for most of the year, and poor at worst, for kitchens within 24 tiles. There are up to four fishing spots in it. A fifth expedition, up the river, finds all of that and the fords.
   - *As measured* on 42 maps: 147 days lived against 153, and 18 alive at the end against 21. That is about as much as chance would give, and it hasn't been traced.
   - *Boats (done: one shallop).* An open boat with oars and a sail, brought from England in pieces and ready two days after the landing. It is the only way along the shore or up the river, at two and a half times the pace of walking. There is only one, so only one party can be out that way at a time, and the player chooses which trip comes first. Rivers' fords are dragged over, slowly. If nobody is left to bring it home it is lost, and the next ship brings another. It keeps to the water: parties overland and to the neighbors' town still walk.
     - The order to discover the river is true to the Company's instructions, which gave it to forty men for two months under Newport and Gosnold. Walking it wasn't. By boat it is three days up the James to the Chickahominy, where it was nine on foot; Newport was at the falls in two.
     - *Perhaps later:* carrying goods and people to an outpost, landing on the far bank, going to the neighbors' town by water, and a farther people worth reaching.
   - *Bridges* aren't needed while there are fords. Rivers well above the sea would need the water to be drawn at more than one height.
6. **Reputation.**
   - *Judgment (done).* London's opinion of the governor runs from 0 to 100, and starts at 50. With each ship comes a letter that weighs what has happened since the last: orders carried out and not, deaths past the 8% that are expected of a new colony, food in store, the neighbors, the settlers' spirits and the corn brought in. Four tenths of what they thought before fades each time, so praise has to be earned again and old faults can be lived down.
   - *What it does (done).* Below 20 the governor is recalled, and the game is over, but never without a warning the time before. Below 35 the next ship brings less, and from 75 it brings more.
   - *Three years (done).* On 1 May 1610 there is a last judgment. From 75 up it is a governor to remember, and otherwise a term served. The player can play on.
   - *At the desk (done).* A page shows what London thinks, and what it would weigh if it looked today.
   - *As measured* with `tools/balance.gd`: colonies that lived through all three years ended between 42 and 86, two of five praised. One that does nothing it is asked is recalled within five ships, even if nobody dies.
   - *The report to England* is on hold. See "Decisions beyond the design".
   - *The design's objectives for each ship:* church, kitchens, watch house, blacksmith and so on. They wait for those buildings (steps 7 and 8).
   - *Desertion, theft and the Sabbath* are to be weighed too, once they are in the game (step 7).
7. **Order and discipline.** Thoughts that lead to theft and desertion (done), the watch house (done), the chapel (done), burial (done), and the rules at the desk (done). Refusing orders is only the refusing to work there was already.
   - *Theft and the watch house (built).* Anyone with morale under 45 may set out to steal a barrel of food, at most 3 times in 100 a day at morale 0, twice that if hungry, half that with the Sabbath kept, and half for 20 days after a thief is whipped. They go for the landing place sooner than a storehouse, and a store no watch guards sooner than one it does. They carry the barrel somewhere quiet, eat their fill and leave the rest, dressed meanwhile in black with a mask, as the design's joke has it. Word comes that food has gone, and not who took it. A **watch house** (15 lumber, 3 men with muskets, in a soldier's red) has its watch walk round the stores within 18 tiles, stopping at each a while; with any of them on duty, those stores are guarded: a thief is put off seven times in ten, and caught eight times in ten, whipped, and holds it against you for ten days. It looks like an English lock-up with the court of guard Strachey saw in James Fort: a small plank house with a barred window, a sentry's lookout on posts beside it, a lantern at the door, muskets in a rack, and the stocks and a whipping post before it. The watch keeps on through the Sabbath. *As measured* on Jamestown, twelve games: no watch house, 0 to 19 barrels stolen and 57 alive; with one, mostly none stolen, a few caught, 62 alive (before theft, 67).
   - *Desertion (built).* Anyone whose morale has been under 20 for five days running may run off to the neighbors once they are known: 4 in 100 a day, half with the Sabbath kept, half with a watch on duty. They give up what they were doing, keep whatever tool they have, and walk off toward the neighbors' town; out of sight of the colony, 25 tiles off, they are gone. The neighbors think 3 the less of the colony for each, and London counts each against the governor, 2 apiece and at most 14. *As measured* on Jamestown, twelve games: 0 to 6 ran off in each without a watch house; with one, mostly fewer, though in two games of failing colonies 9 and 17.
   - *He who does not work shall not eat (built).* John Smith's rule, at the desk once there is a watch house to see it kept. Those who refuse work, and those who have had none for a week, get starvation rations, and complain of it. The week is there because the game itself sends people home when a building is done or the fish are gone. Women keeping house are at work. It has a good side too: once a day the idle go wherever people are missing, cooks first and then where food is had, but never to work they hate or a place the player sent everyone home from. The desk has one Rules page for rations, bad food, the Sabbath and this.
   - *Reach on the map (built).* While a watch house, chapel or hunter's camp is being placed, or one is chosen, a dashed ring on the ground shows how far it reaches, over the trees and thicker from further off; for a watch house, a lantern hangs over each store it would guard.
   - *The build list (built)* is in tabs, as the design has it: Shelter (lumber camp, storehouse, bunkhouse), Food (cook fire, well, fishing stage, hunter's camp, corn field) and Order (chapel, graveyard, watch house). It opens at the first tab. The pictures are in one strip that scrolls sideways, as in RollerCoaster Tycoon, with the price on a big button: three rows of them had pushed the button off the screen.
   - *What low morale should lead to:* theft from the stores, worst from the landing place (as the design has it), by whoever is hungriest and unhappiest; desertion, men slipping away to the Powhatan, as some did, taking an axe or a musket with them and telling the neighbors how weak the colony is; and refusing orders, a crew that won't go where it is sent. Each starts from thoughts people have, so the player sees it coming.
   - *What holds it back:* the watch house and its patrols, the rules at the desk ("He who does not work shall not eat", and punishments, which cost morale), and the Sabbath, which the design says brings "morale and discipline". Keeping it should make theft and desertion rarer all week, which is the rest of what makes a day without work worth it.
7½. **Before the rest of the buildings, from playing:**
   - *Fishing from the start (done).* The fishing stage is open from the first day, and the spots within 20 tiles of the landing place (up to four) are known; exploring the shore finds the rest. The balance tool's governor explores on the first day anyway, so its games came out the same.
   - *A start screen (done, but for the weather and the neighbors in Survival),* with Survival and Scenarios, so that both can be played without flags. **Survival** is the playground: random land and a few random qualifiers for the run (where the sea is, a river or not, more or fewer settlers, food and tools, a dry summer; later the neighbors' temper and sickness), shown on a card before starting, with a button to roll again and the seed shown so that a run can be shared. **Scenarios** lists the fixed ones, starting with Jamestown 1607. Continue or load, and quit.
   - *The opening (done).* All the men landed together on 14 May 1607 (Percy), so they are not brought ashore a few at a time. Instead a new game opens on London's orders at the desk, with the ship at anchor beside them; closing them sets the clock going at 1x, and the camera stays where it is. The ship lies at the landing place until 22 June, as Newport's did (`Place.ship_stays`), and does nothing there; the first from England is due when it would have been without it. The first year's orders follow the Company's instructions of 1606: before the first ship a storehouse, houses in a line, a watch house and the river above discovered (the country, where there is no river); before the second, fields, friendship and trade, a chapel, and fifty loads of lumber to spare, which the ship takes home as clapboard. Still four orders before the first ship, so that London weighs it as before. The well comes in the second year. The advisers begin with the same things: a cook fire, a roof over the barrels and the river. They bring up a well in June, when the shore turns foul.
   - *After half an hour of Jamestown (done).* People who fall sick stay at their work, where they do a quarter of what they would and walk half as fast; only the dead leave a place, and then it asks for somebody. For a day an idle person took their place instead, but a carpenter could be replaced by a man with no trade, and nobody would know. At Jamestown the river London means is the James, and its two ways are "Up the James" and "Down the James": going up ends where the Chickahominy comes in, about a week's walk, and carries out the order. Before, the order meant the Chickahominy, which nobody could see or was told of. Elsewhere the river is listed before its mouth is found, and says to look along the coast. There are more fishing spots, up to three each way just past the known ones. A stage or hunter's camp that is resting has its own sign, and so has food lying at the landing place with no storehouse to take it to. What parties bring home goes to a storehouse. Hunters' camps show each other's reach, since camps in the same woods share the deer.
   - *More to begin with (done).* The first provisions are 260 barrels, up from 190. Wingfield, the first president, wrote that what was left when Newport sailed would last thirteen weeks and a half, into late September. One storehouse doesn't hold them all at first.
   - *The advisers speak up (done, as an experiment).* Eleven things that end in disaster if nothing is done stop the game, once each: a window with a likeness of Captain Hale or Ned Pascoe, what is wrong and what to do about it. Rot, nobody cooking, the shore turning foul, food running out, hunger, sickness spreading, the dead unburied, theft, low spirits, winter without roofs, and London's displeasure. One a day at most, the most pressing first, and none about what is being seen to already. Each is kept on the desk's Advice page.
   - *Says what is so (built), after a review by someone who had never seen the game.* It found places where the game misled the player. Sickness was always put down to the water: now each cause (water, bad food, marsh, cold, the unburied dead, someone they live with) is counted apart, and the news, the People window and the advisers name it. The desk's advice puts what kills first, and begins with a lumber camp. A cook fire with no wood says so if the lumber is only set aside for building, and the Build window warns of it. Once a place is started the player can choose any smaller crew, and isn't asked for more (`fewer` in `building.gd`), so that a fishing spot can be kept for ever. The desk says that the Sabbath keeps down theft and desertion.
   - *Outposts (done), instead of a frontier kitchen.* A small store in the wilderness, barrels in the open inside a ring of tents, as Smith spread the settlers out in 1609. It does two things: it shows the country round it, and it has food there from the first day. They can be built from the start, since they are the only way to see the country inland.
     - *What one takes:* 20 lumber, 12 people for about two days and the way there, and 24 barrels, which they bring and which still count as the colony's. It can go anywhere that has been seen, however close to home or to another. (It had to be 18 cells from either at first, which only got in the way.) The builders clear any trees on the spot, and are free once it is up.
     - *What it gives:* everything within 24 cells is seen, with the fishing spots. What is caught or grown within 15 cells goes into its 60 slots. It is no cook fire, storehouse or bunkhouse: people eat there cold, nobody lives there, and food spoils as fast as at the landing place, which its look has to make plain.
     - *Eating close to work:* people eat what is within 15 cells of them, even cold, sooner than walk farther to a cook fire. Before, they walked home to eat from anywhere on the map. Nobody ever walks home to sleep: a bunk only counts for mood and health.
     - *Giving way to better buildings:* a cook fire near one uses its food. Once a storehouse stands near it, what is caught and grown goes there instead. "Move to storehouse" in its window sends the rest, and then it can be dismantled.
     - *Tried and dropped:* a dozen people living there on food of their own, who saw farther each day, were called home and kept a share back. It was too much to understand for what it gave.
     - *Balance:* in nine games at Jamestown, 85 of 100 people were alive after 230 days without one, and 77 with one and a hunter's camp near it, never replaced by a storehouse. About 70 barrels were lost instead of 40.
     - *Why not a storehouse:* a field on dark earth gave 130 barrels then, or 44 loads (it is about 90 now). Carrying them home takes about 420 person-days at Jamestown, where the closest dark earth is 4.8 days off, but 130 to 190 in Survival, where it is 1.5 to 2.2. A storehouse takes 250, and 40 lumber. So it pays only where the ground is far, or has more than one field, or where people live beside it and eat there.
   - *Trouble seen on the map, not only told.* First (done): broken barrels and staves left for a few days where a thief ate; a caught thief in the stocks, or at the whipping post, for half a day; turkey vultures circling over the unburied dead; idle men sitting on the ground. Later: idle men smoking clay pipes or at bowls (Dale found them bowling in the street in 1611); those in despair sitting hunched, and those refusing work lying about; flies over barrels gone bad; rats at the landing place's barrels while food spoils (rats ate the corn in 1609); crows, and fresh graves showing bare earth a while; starving men picking along the shore for oysters and roots; someone standing at a friend's grave.
8. **The rest of the buildings:** barracks (done, as the bunkhouse), hunter's camp (done), kitchen (done), smokehouse (done), house (done), then the later ones.
   - *House (done, then rebuilt).* It was the family house, unlocked by the first couples, who come with the second ship and five with each after it. Now it can be built from the start, for the player to weigh against a bunkhouse. It is how the colony spreads: a thriving town should end up with houses only, in small clusters round the work.
     - *An early house is a gamble (built).* It costs 30 lumber and 80 days' work for six, where a bunkhouse costs 45 and 200 for thirty: three times the lumber for each bed. Six people are in better spirits, and sickness goes round among fewer, but their loft takes 12 barrels out of the stores, and until women come nobody keeps the house. As measured over 300 days at Jamestown, six games of each: with houses only, begun in June, 20 died, and only 40 of 86 had a roof at New Year. With bunkhouses only, begun in late August, 22 died and everyone had one. So it is about an even bet on lives, with other risks.
     - *A fire might make it more of one (not built).* The fort burned in January 1608, thatch and all.
     - *A house belongs to a workplace.* People live in the house nearest their work, if one is within 15 cells, as nobody walks home from farther to eat. Six beds are about one crew. Couples stay together. Whoever has no work near makes way, idle families too: in the first version they filled every bed beside a distant camp.
     - *Kitchens come first.* People eat at a kitchen or cook fire within 15 cells, and at home if there is none, or if rations are cut or the stores are down to 20 days. If everyone with a house ate at home, a kitchen beside one would be pointless. A barrel makes 6 meals at home, between 5 cold and 7 at a cook fire. Households find their own sticks to burn.
     - *The loft* holds 12 barrels, about 12 weeks for six. They fill it from the stores while there is food for 20 days, and farmers bring their harvest there before the storehouse. The governor can't count, ration or trade it, and thieves and rats don't get at it.
     - *Water:* they drink from a well or fresh river within 12 cells, or else the shore. A well nearby is not required, as living without one is a mistake worth being able to make. It is said while placing a house and in its window, and in summer a sign hangs over a house whose people eat at home and drink from the shore. Not for a well that has gone foul for the summer, as nothing can be done about that.
     - *History:* Mistress Forrest and her maid Anne Burras came with the second supply in October 1608, and Burras married John Laydon that year. More women and children came in August 1609 ([National Park Service](https://www.nps.gov/jame/learn/historyculture/the-indispensible-role-of-women-at-jamestown.htm)). The houses are those Ralph Hamor saw in 1614, in two rows, of framed timber, two stories high with a garret or corn loft above. They were built about 1611 ([Historic Jamestowne](https://historicjamestowne.org/archaeology/map-of-discoveries/governors-houserow-houses/)). So ours come some years early, and with more women than there were. Whether the lofts kept rats out isn't known: that is the game's.
     - *Women's work.* The laws of 1610 to 1612 speak of a "Launderer or Launderesse" of either sex, appointed to wash for others and fed from the store for it ([the laws](https://encyclopediavirginia.org/primary-documents/articles-laws-and-orders-divine-politic-and-martial-for-the-colony-of-virginia-1612/)). The fort was the worse for having few women, as men often refused laundry, cleaning and tending corn. Later, planters' wives and servant women worked in the tobacco fields too ([Encyclopedia Virginia](https://encyclopediavirginia.org/entries/women-in-colonial-virginia/)). Nothing found says that they felled trees, hunted or went exploring. So ours can do any work, but are the last of the idle to be picked for those three.
     - *Housekeeping.* A woman who lives in a house and has no other work keeps it, without being told to, one to a house. A barrel then makes 7 meals there and not 6 (as at a cook fire, short of a kitchen's 8), and the household fall sick two thirds as often. She isn't idle: "he who does not work" doesn't touch her, and moving goods leaves her at home. The player can still send her to any work, and the house goes without: that is the choice. When people are picked for the player, she comes after everyone idle.
     - *Talked over and not built:* rats as creatures with nests that people hunt, box traps, sweeping, rats that spread disease, and storehouses raised on posts, which don't fit Jamestown. Cats came to Bermuda's plague of rats a few years later. Ours sit by the houses for looks.
   - *Kitchen (done).* A cellar with brick bread ovens, unlocked by the first well and built within 10 tiles of one. It costs 35 lumber and 100 person-days, against 10 and 2 for a cook fire. Its six cooks feed everyone, make 8 meals of a barrel where a fire makes 7, and burn a load of wood for every three barrels, not two. People are gladder of its bread than of a plain hot meal. A baker makes it 9 meals, but none of the first settlers is one: each ship brings one.
     - *History:* archaeologists found an L-shaped cellar about 10 feet from James Fort's first well and set at the same angle, 24 or 25 feet long, with two brick ovens in its walls. It dates from about 1608, may have been the fort's common kitchen, and was filled in when De La Warr had the fort cleaned up in June 1610 ([the ovens](https://historicjamestowne.org/november-2012-2/), [the common kettle](https://historicjamestowne.org/?p=1047)). The [list of colonists](https://en.wikipedia.org/wiki/List_of_Jamestown_colonists) names no baker. The chimney and the roof are guesses.
     - *As measured,* with 100 people and 40 at hard work: two cook fires use 3.3 barrels and 1.7 loads of wood a day, a kitchen 2.9 and 1.0, and one with a baker 2.6 and 0.9. Keeping a fire going beside a kitchen uses 3.4 barrels, since whoever is closer to the fire eats there, so an adviser says to send its cooks to other work.
     - *Old cook fires (done).* Taking one down is the player's choice: they don't turn into kitchens, or close by themselves. Its ready meals go back into barrels, left where it stood with the raw ones: a full fire gives 17. Nobody can unboil a pottage, but it is simple. We first had people finish an old fire's food before the kitchen's, which took two weeks and two visits, and was more to explain than it was worth. People near a fire without cooks still eat what is there, its barrels cold.
     - *A sign for fires that aren't needed (done).* A crossed-out pot hangs over a cook fire that the player can take down: a kitchen near it could feed everyone and, while the fire still cooks, is at least half full. A fire at the edge of a kitchen's ring still feeds people farther out, so there is no sign while anyone works or cuts trees where only the fire is close enough. Its window says how many, and without cooks it asks for people.
     - *Verdicts (done for five kinds).* The windows of cook fires, kitchens, lumber camps, fields and bunkhouses say "Working well", "Could be better" or "Struggling", and up to three reasons, the worst first, each with what it costs, such as "Food is 22 paces away. With a storehouse beside it, it would feed about 30 more." There is no score, as that says nothing of what to do and asks to be brought to 100, when a worse place is often the right choice. Nothing is said of what does no harm: a kitchen that feeds everyone works well, however far its food is. What comes with the place shows while placing it. No signs for any of it: those are for what can't wait. Next: storehouses, watch houses, chapels, fishing stages and hunting camps, if it proves useful.
     - *Is it enough? (done)* Rings show how far people come to eat: 15 cells, past which they would sooner eat cold from a store. Those with no work have the time, and go up to 30 unless they are hungry: otherwise tents a pace outside the ring kept a fire needed. The window says about how many a kitchen feeds, from its cooks and how far they go for food, water and wood, which came within a tenth or so of what they really turned out. Distance matters most: six cooks feed twice as many 9 cells from the food as 21. It also says how many ate cold, and whether they work too far away or not enough is cooked.
     - *Balance:* over nine games at Jamestown of 230 days, 81 of 100 people were alive with a kitchen and 83 without, which is no real difference: nobody starves by then, and it is sickness that kills. But there were 127 barrels left for the winter, not 77. It takes 240 meals and 24 barrels to fill, so the stores look lower for the first weeks.
9. **Scenarios and playground,** each a description of a place (shores, rivers, hills, climate, neighbors, settlers and supplies) that Jamestown or Roanoke sets by hand and the playground picks at random, then real artwork and animation.
   - *Jamestown (done).* `Place.jamestown()` draws the land from `jamestown_land.gd`, the real shape of the place, from the Park Service's map: the island, the Back River and the Thorofare behind it, Sandy Bay and the neck by the Glasshouse, Pitch and Tar Swamp and the other marshes, Powhatan and Mill Creeks, and the far bank of the James. The island is at its true size, about 26 cells to the mile (a building is not to that scale). West of Powhatan Creek the country is squeezed, so that the Paspahegh town, at the mouth of the Chickahominy some five miles off, is on the map, about 64 cells from the fort. Woods, hills, springs, dark earth and fish are made as on other land, from a fixed seed, so all of it is the same in every game, while the people, the weather and the ships are not.
   - *The island:* about half marsh, wettest away from the fort. The only way off on foot is the neck, which people wade slowly, as if at high tide. Its springs are all on the mainland, the closest some 40 cells off. Fish are never put in the creeks. Nobody can reach the far bank or build on it, but they see straight across to it as they come in. Sources: [the Park Service on the site](https://www.nps.gov/jame/learn/historyculture/why-settle-on-jamestown.htm) and [Dennis Blanton on its water](https://jamestown.vcdh.virginia.edu/essays/blanton_essay.html).
   - *What the balance tool made of it:* on the scenario its governor looks for building sites all round the landing place, not only inland, as it would never cross the neck otherwise. Then from 35 to 97 of 100 lived over eight games, mostly on how the corn did.
   - *Closer to the real place, to do:* names for the water when it is pointed at. The neck going under only at high tide, and not always. Hog Island, the Paspahegh's fields, and the other towns of the river.

Steps can be played as they land. The balance runner, `tools/balance.gd`, needs a better governor by step 6, since the old numbers don't hold after steps 3 to 5.

## The first full year, measured (December 2026)

204 games of 460 days, to early August 1608, with different kinds of governor. The first table is the game as it is, eight games each, on average. "Prepared" has corn, bunkhouses, a kitchen, a smokehouse and a goose camp.

| Jamestown | Deaths Aug to Nov | Deaths Dec to Mar | Food at the end |
|---|---|---|---|
| Prepared | 20 | 2 | 853 |
| Without corn | 15 | 1 | 584 |
| Without bunkhouses | 21 | 3 | 832 |
| Without a kitchen, smokehouse or goose camp | 15 | 2 | 740 |
| Without fishing | 92 | 3 | 111 |
| Without a well, corn, hunters or bunkhouses | 42 | 36 | 280 |

- **Late summer kills, and winter doesn't.** It is sickness from bad water, as in 1607. Cold only lowers spirits.
- **Roofs hardly matter for staying alive,** and at Jamestown neither does corn. Even without it, more than 500 barrels are left the next summer.
- **Survival is tighter:** a prepared colony gets down to 142 barrels on average, and 6 at worst.
- **Cold (built because of this).** From October to March it taints anyone without a roof, as bad water does: 24 a day in January. In the trials 34 died at Jamestown from December to July without bunkhouses, where it had been 7, and 2 with them. On Survival land it was 21 against 10, and prepared colonies came out much the same. At 30 a day it was 61, which is too many. An adviser warns of it in September, while there is time to build.
- **Half the ships' food at Jamestown (built because of this).** Nobody starved there for it. On Survival land it isn't halved: a governor with no kitchen or smokehouse lost 29 to hunger, not 14. A sturgeon run of 200% and not 300% made little difference on top of it.
- **Rats and drought (built because of this).** Four games each way with a prepared colony at Jamestown, before and after: the least food from December to June fell from about 250 barrels to 150 (91 in the worst game), and what was left at the end of July from 700 to 515. Rats ate about 150 barrels by then, and the first harvest fell from 208 to 158. One person starved in the four games. On Survival land, which has rats but no drought, four prepared colonies had 130 at the least, and nobody starved. The deaths are within what maps differ by.
- **The second winter is the tight one.** Five games of 760 days with a prepared colony at Jamestown, to the end of May 1609, each played with and without five family houses. Every ship brings more mouths, about 135 to 145 by then. The stores went from about 450 barrels in September 1608 to about 75 at the end of April, and two or three of the five ended with 50 or fewer. One person starved in five games, either way.
- **Towns of houses (after houses were rebuilt).** Four games each at Jamestown, 760 days, with a prepared colony. With no houses, 28 died on average; with five, 27; with houses instead of more bunkhouses as people came, 27; and in a town given a house for every six and no bunkhouses, 32. Within what maps differ by, so houses are neither a trap nor a must. In the town of houses rats ate 192 barrels and not 407, but the stores were down to about 20 barrels at the end of April, not 64, with about 67 in the lofts a month later. One person in each four games starved, whatever was built.
- **Housekeeping,** on the same four maps: 26 died on average with five houses and not 27, and 30 in the town of houses and not 32. That town had 82 barrels in its lofts at the end and not 67. A small help, within what luck does. This governor always has a hundred idle, so keeping house cost him nothing: it is only a hard choice for a player who is short of hands.
- **Room for houses:** dry, level ground within 33 cells of the landing at Jamestown has places for about 50 houses, and about 100 with the trees cleared, before anything else is built. Beside the work itself it ran out after 15 or so.
- *Not to be trusted too far:* maps differ by ten deaths or more, the tool's governor leaves 35 to 50 people idle, and nothing was played past May 1609.

## What the 3D test showed

- **It looks right.** Seen from a fixed angle, with a low sun and plain shapes made by code, it already has the feel the design is after.
- **It is fast enough, but not with the renderer the game used then.** Measured on an M2 Pro at 3456×1924 with 100 animated people and 3,771 trees:

  | Renderer | A frame, at the usual zoom |
  |---|---|
  | Compatibility (then) | 64 ms, 55 of them for the people's skeletons |
  | Mobile (now) | 4 ms, and 11 zoomed right out |
  | Forward+ | about 10 ms |

  Compatibility is the only one that can run in a web browser, and it runs on older machines.
- **500 people are fine, and 1,000 are too many for now.** Drawing takes about 17 ms a frame with 500 (21 at full speed; it was 9 in the test scene) and 20 with 1,000, and the sim 2.2 and 5.7 ms a tick. If it is ever needed: animate people less when they are far off, and work out who is fetching what once a tick, not once for each person who looks for work (`claims.gd`). Measure 500 again after every big step.
- **Clicking on hills works.** Of 10,600 tiles tried from all four sides, every one that could be seen was found.
- **Slopes can't be much steeper.** The camera looks down at 30°. Ground that falls away from it at that angle is only a line on the screen, and can't be clicked until the map is turned. One step of height is 0.4 of a tile, which is about the most that works.
- **Woods hide things.** A building among trees is hard to see from any side. Fading the trees in front of one made the woods look unreal, and the trees hard to make out. So trees stay solid, as in Age of Empires II: people behind a tree or a building get a line round them, and so does the building that is chosen or pointed at. Clicks go through trees, and the player can turn the map.
- **Heights belong to the corners of tiles,** as whole steps, so that a tile is level, a slope or a bluff. Buildings need level ground.

## Notes from playing Survival (December 2026)

What the player ran into, in their first long game on random land. "Done" means built; the rest is being worked through.

1. One Rules page on the desk, with Food in it (done).
2. Stumps go when something is built over them (done).
3. Taking down a lumber camp mustn't look as if its wood is lost (done).
4. The advisers' faces beside their advice, with a red dot on what is new (done).
5. A site is marked out with pegs and a ghost, and only started when Build is pressed in its window, for buildings where the place matters. Closing the window drops it, and nothing is spent (done).
6. Distances in feet and not "paces" (done: a cell is 12 feet, from the real size of the bunkhouse and the chapel).
7. Advice when food is left on the beach although there is a storehouse (done).
8. Only advice about how things are now; what the advisers warned of before isn't kept (done).
9. How well a hunter's camp does, and what felling near it costs (done).
10. Seasons that can be seen: snow and blizzards (done, as snow and hard frosts).
11. Say where people drink from the shore, and show how far a well serves (done).
12. Signs that ask for something stay on the screen when their building is out of sight (done).
13. People say what work they would sooner do (done).
14. How well each building works, in Stores (done).
15. With "He who does not work shall not eat", the idle fill empty places by themselves (done).
16. Hunters who are sent home stop looking like hunters (done).
17. Work for idle hands in the first autumn, from history.
18. The chapel has workers, and a chaplain makes it better (done).
19. Dismantling takes people and time, runs the building backwards, and leaves nothing lying about (done).
20. Word of the geese before they come (done).
21. Girdled trees lose their leaves and stand in the corn, and can still be felled (done).
22. No choosing people for a camp or stage that is resting, and no sign over it (done).
23. Survival is far too easy: 539 lumber, 252 barrels, 61 idle and 11 dead in the first winter.
24. Advice that houses help against rats (done).
25. Corn on gentle slopes (done).

**How easy it is, as measured** (`tools/balance.gd`, Survival on maps 0 to 7, 275 days, with a watch house). On one map its governor caught no fish and everyone starved by New Year. On the other seven, 75 to 93 of the first 100 lived to New Year, 83 on average. On map 2 fifty more then starved in January. The real colony had 38 of 104 left in January 1608. So it is the game that is easy, and not only the player who is good:

- *Hands to spare:* in June and July about 40 of 100 were idle, although it always had something on its list to build. Food, water and wood take about half the colony.
- *Winter does nothing once people have roofs:* in December fewer than one person a map died on those seven. Only running out of food kills then, as on map 2.
- *Lumber has no use after building,* except under the cook fires.
- *A fifth to a third of all the food rotted,* and on most maps it wasn't missed.

**Harder winters and summers (built).** Steve asked for the difficulty to be balanced before anything else is added. Cold used to do nothing before the New Year, so roofs could wait, and only 10 had died by the end of September where the real colony lost about half.

- *Hard frosts kill.* Each night of one, anyone with no roof, or in a home with no fire, may fall sick there and then (`FROST_SICKENS`), and that sickness is over in days and often kills, unless they are in the warm by then (`COLD_KILLS`). News of a frost says how many are in danger.
- *Bad water does more harm* the worse it is (`WATER_HARMS`), and any sickness kills more often: 20 in 100 with a roof and food, up from 15 (`SICK_DIES`).
- *The rule for both:* what kills can be seen coming and put right. The advisers warn in time, and a well in a green hollow, roofs and firewood save most people.
- *As measured* on Survival maps, with `tools/balance.gd`, out of the first 100 and those who joined them:

| Governor | Dead by 1 October | By New Year | By the end of March |
|---|---|---|---|
| Digs in a green hollow at once, builds roofs | 12 | 15 | 30 |
| Digs an ordinary well, late, and builds roofs | 23 | 38 | 49 |
| Digs in a hollow at once, builds no roofs | 12 | 27 | 84 |
| Never digs a well (measured to October) | 53 | | |

  These are maps 0, 1, 5 and 7; the last row is maps 0, 1 and 5. Of the 30 dead under the most careful governor, most were on map 0, where it ran out of firewood in January with some 45 people idle, and lost 47 after the New Year. On the other three it lost 15 to 21 in all. On the Jamestown map (3 games) 26 had died by the New Year with a late well and 29 with an early one, as the island has no hollow. The closest is some 41 cells off on the mainland, so every well there goes foul in July and August. Four maps are few, and its governor plays badly.
- *Food, as measured* on maps 1, 3, 5 and 7 for 340 days, with a well in a hollow and one thing changed at a time. By the New Year 260 barrels came with the colony, 100 by ship, 68 from the neighbors, 388 from fishing, 211 from corn and 46 from hunting. 634 were eaten and 278 rotted, 172 of those by the end of July.

| Changed | Starved by the end of March |
|---|---|
| Nothing | 0 |
| Half the food to begin with | 0 |
| 15% less from each fisher and field | 6 |
| 30% less from each fisher and field | 19, none before the New Year |
| No hunting | 22, all on one map |
| No corn | 80 |
| No trade, and so no seed either | 82 |
| No food from the ships | 83 |
| No fishing | 87 |

  So there is too much food in the first summer, when what rots hides any cut, and just enough after the New Year, when the colony lives on the ships. This governor never builds more stages when food is short, though some 55 people are idle by November. A player can.
- *Less from each fisher and field (built).* 30% less: a barrel takes a fisher 11 days and not 8, and a field gives 70 barrels on fair ground and not 100. London asks for 140 barrels of corn and not 200. The rest is left alone, as the colony already can't do without it.
  - *Fishing spots hold 30% less too,* 28 barrels and not 40, and breed as much slower. Otherwise six slower people couldn't empty one in a season, and overfishing would do no harm.
  - *As measured* on maps 0, 1, 3, 5 and 7 for 340 days: a governor who does nothing about it loses 17 a map to hunger, 69 of the 86 on one map. One who builds more stages and hunter's camps when there are under 60 days of food (`--react=yes`) loses 4. There are only so many fish near the landing place, so most of what it gains is venison.
  - *Jamestown is far deadlier* (3 games each): of about 120 people, 56 and 54 are alive at the end of January, and 44 and 37 at the end of March. Until the New Year it is mostly the summer's water. Then food and firewood run out together, homes go cold, and sickness goes round. Building more stages didn't help there. The real colony had 38 of 104 left in January 1608, so we kept it.
  - *Still to look at:* the second summer. On four maps played to December 1608, with a governor who reacts, 5 a map had starved, and some 860 barrels had rotted.

**Proposed. Only the first is agreed:**

1. *Winter fuel, with snow (built).* From November to March every bunkhouse and house burns wood, which the people who live there fetch from the lumber themselves, never touching what is set aside for a building. A bunkhouse takes about 100 loads a winter and a house about 40. One without is as cold as a tent: people complain, it sickens and kills them as sleeping out does, and a sign hangs over it. Two to four hard frosts come between December and February, five to ten days each. They bring snow, double what the fires burn and what the cold does to those without one, and people walk slower in the snow. The rivers freeze along their banks, but only for looks: there are no fish from 15 November anyway. An adviser warns from the middle of September if there won't be enough, and Stores says how much the homes will burn.
   - *As measured,* on five maps (0, 1, 3, 5 and 7) for 340 days: with about 75 people under roofs in October, the homes need some 270 loads by the end of March. Even a governor who builds more lumber camps for it has none to spare at the end of January. One who doesn't still has none at the end of March, and cooks less for want of wood: 334 barrels eaten cold by then and not 223. Deaths were much the same (21 and 19 a map), as frosts did not kill yet (see "Harder winters and summers"). Five maps are too few to say more.
2. *Work for idle hands (17):* clapboard (built), pitch and tar, and soap ashes, made to send home. Tar kilns burn pine stumps, and so clear them. Newport took trials of all of them, and glass, in 1608. The more goes home, the more the next ship brings.
3. *Orders that aren't done already (23).* London asks only for what the colony hasn't got, and more of it: freight as above, a palisade, stores for the next arrivals.
4. *Fire (23):* rarely, and never without a warning first. On 7 January 1608 it left three houses standing.

Not proposed: keeping buildings back until the second year, which takes choices away in the very months that have too few of them (problems bring them up instead: see below); and slower building, which is only more waiting. The whole fort went up in about a month.

## Notes from playing Jamestown's first year (December 2026)

Balanced well, with real tension in August. What to change, as asked. `[x]` is done.

What history says, where a note asked:
- *The first visit.* On 18 May 1607 the leader of the Paspahegh came with a hundred armed men and made signs that he would give them land. No trade or gift is recorded, and it ended in a quarrel over a hatchet. So the first visit is only a visit, for half a day.
- *The first well* was dug in 1608 or 1609, under Smith, and no earlier try is recorded. So Hale only hopes that England will send someone who can.
- *Help with sickness.* In late May 1607 people up the river showed the English *wisacan*, a root for wounds. In September the neighbors brought corn, bread, fish and meat, which Percy says saved them. The root is a gift now, offered first when five or more are sick: for 40 days half as many of the sick die (`ROOT_LASTS`, `ROOT_SAVES`).
- *Gifts* went both ways, in the towns as well. Leaving them out there is only to keep it simple.
- *Sturgeon and geese* were known from home, but not when they came here, so nobody says so ahead.

*Look and controls*
- [x] A sans-serif font that reads well, not a serif one.
- [x] No forced camera movement when the game starts.
- [x] Minimap: an "N" where north is, and hidden by default.
- [x] Speeds 1x, 5x and 10x.
- [x] Windows with tabs always open on the first tab (Explore too).
- [x] The flicker of windows more subtle.
- [x] "Abandon this site" becomes "Cancel construction".

*Orders and rules*
- [x] First orders: a storehouse; enough bunkhouses for every man; explore up and down the James; more than 50 alive when the supply ship returns.
- [x] Rules: a group of switches, each a short label with a toggle at the right edge, as in macOS settings. No explaining. None that can't be used yet.

*Advice and alerts*
- [x] One piece of advice at the start; the rest as they come up. New advice always at the top.
- [x] None about something that is being built already.
- [x] No "sir". Advisers know no more than a settler of the time, with a little foresight: no dates, seasons or numbers they couldn't know (sturgeon, geese, when the river turns sweet).
- [x] "The river is killing us": as if living it. Perhaps England will send someone who can dig a well. The same for "Somebody is stealing food".
- [x] Sturgeon: announced with excitement, as a discovery. The fishing stage doesn't say when they end.
- [x] "The dead lie unburied": a "New building unlocked" section with a picture of the graveyard and a line about it, and a "Build it" button that opens the Build window on it. Drop "The dead lie where they fall until buried".
- [x] After the first supply ship's orders, an alert that introduces the engineer. His progress moves by the second.

*Building and work*
- [x] Build window: no "to spare" or "idle", no red "You need", icons for what it takes, short descriptions, "Build" and no number on the button, no names under the pictures, no "leaves no lumber to burn".
- [x] No flashing confirmation for fishing stages and lumber camps.
- [x] Lumber camp: only "Choose trees" in its window, which opens a window with how many are chosen, Reset and Done.
- [x] A lumber camp picks woodsmen first, and woodsmen like felling.
- [x] Several people can work on one tree.
- [x] A cook fire by a well that is being built counts as by a well.
- [x] The landing place's sign only once there is a storehouse.
- [x] A sign over a source of food whose water is foul.

*The Paspahegh*
- [x] Smooth frame rate when the hundred come in. No "From now on", nor the paragraph on fair trade.
- [x] No trade on their first visit, if there was none.
- [x] Trade window: food for copper, food for axes, with plus and minus; the totals with icons above "Trade", counting as you click. Nothing about the next price, what they brought, or what a gift may bring.
- [x] They don't come in September when the player is told to go to them. No gifts when trading in their town.
- [x] One more axe at the start. Axes in use can be sold, with a warning.
- [x] They come less often, and early gifts matter when they come. Some soft help with sickness.
- [x] A hunting camp can take people for the geese.

*Sickness, death and morale*
- [x] "Sick", not "waiting", at a job. Make plain why some lie down and some stand.
- [x] Graveyard: people walk round it; different gravestones, a stone wall and an arched gate; shows how many places are left; a sign over full ones while the dead lie about; its people go home when it is full, and none can be sent.
- [x] Morale falls fast and climbs slowly: near despair by August and September.

*Fire*
- [x] Don't say what it can jump to. It jumps only to buildings right beside it.

*Spoiled food*
- [x] Instead of the rule, a sign over a store with 2 or more barrels going bad, and a "Remove spoiled food" button in its window.

*To think through, not to build yet*
- A Trash Heap, which sickens, spoils and breeds rats near it. Recommended: not for now. Clearing out by hand gives the player the choice already, and a heap is put far away once and never thought of again.
- A sign for a building that isn't doing well, such as a cook fire that can't keep up. Recommended: `effectiveness.gd` already gives every verdict and its reasons, so hang one sign over a building that has been "Struggling" for two days, only when the player can do something about the worst reason, and open its window when it is clicked.
- Work for thirty idle men from November to the supply ship. Splitting clapboard is built: see below. A palisade is built, of any shape, with the first attack: see "Fighting". Gathering oysters is dropped for now: Steve wants nothing more that brings in food, as he had 50 to 96 barrels left when the first ship came.

**After a second playthrough (built, December 2026).** Steve had 16 alive when the first ship came on 13 February, after a hungry January.
- *Everyone eats at a fire or from the stores.* Fishers and hunters no longer eat their own catch, so no foul-water signs hang over stages and camps, and where to put fires matters. Hunters far from a fire lose about half their time to walking, and the game says so while the camp is placed and in its window. Measured on ten Jamestown games to the first ship, with a governor who plays none too well: about the same are alive as before if the camp is near a fire (40, and 36 with the old rule), and about a third fewer if it is far off (25, and 38).
- *Buildings keep a cell away from the water,* but for fishing stages and diggings. Near the landing place that leaves 13 places for a bunkhouse on dry ground with the trees standing, where there were 24, and 52 with them felled, where there were 62. The island needn't be bigger.
- *An easier first winter,* as the gap from the water cost lives (27 alive). Summer water does a fifth less harm, the neighbors bring food to the starving, and the first ship comes by 31 January. Now 45 are alive when it comes, from 27 to 55, with about 10 barrels of food left. On ten other versions of the land it is 44. Steve wants a fair player to come through with barely half.
- *Clapboard waits for the ship to sail.* Newport says farewell, and asks for it if there is time.
- *Rewards for exploring.* Fishing spots are no reward to a colony with few hooks, so there are other towns to buy corn from now: see below. Not built, from what Newport and Smith did in 1607: sassafras to dig and send home, and a chart of the river that pleases London.
- *The food count* takes in every barrel again, with those waiting at stages and camps. Steve only wanted to know where they all were, which its tooltip and Stores say.

**The Chickahominy (built, December 2026).** At Jamestown only, past the edge of the map (`sim.others`). The day after the first ship from England comes in, smoke is seen far up their river. Until then the only trips are to the Paspahegh and up and down the James, as the smaller river had nobody to find. (It was 1 September 1608 before Steve's fourth playthrough.) It has a card, first to go and meet them, and then to trade.

- *One close people, and one far one.* The Kecoughtan, at the mouth of the James, were built too, and taken out again. They had little corn and bargained as the Paspahegh do, so they added a trip and no new choice. Steve worried that three peoples would draw the player away from the one the game begins with. So the Paspahegh have the months until that ship to themselves, and are the only ones who visit, take gifts and teach. The Chickahominy only sell corn. They are for a colony that the Paspahegh have no corn for, or won't deal with.
- *Powhatan comes next* of the people here. The Paspahegh were under him and the Chickahominy were not, so he adds to the story there is, and should judge the governor by how he has treated them.
- *The trade-off:* 11 days there and back against 5, and there is one shallop. They have more, and ask the same of the hungry. Whoever has lately sold corn for copper wants more for the next.
- *Fed by their hosts.* A party that goes by boat to trade takes no food with it. It used to need a few barrels, and a colony with bare stores could not go for corn just when it had to.
- *History.* Smith went to them in November 1607, and came home with boatloads. They had elders and no weroance. The numbers are the game's, and so is waiting for the first ship.
- *Not built:* nothing that is done to one people is heard of by the other.

**After a third playthrough of Jamestown (built, December 2026).**

- *A quiet start.* The advisers say nothing for ten days, on the desk or by stopping the game, so that the player can look at the orders and at what can be built.
- *Trips keep their secrets.* A card shows only what a trip costs.
- *Rot that can be read.* Fish and meat, other food, and corn each go bad as a barrel of their own, and an "i" beside the button that clears them out opens a window on the causes and cures. Cook fires and kitchens show their barrels as stores do.
- *Choosing workers* for a building that is short ticks only those who are there already.
- *As measured,* twenty games to the first ship: 45 alive, with 11 or 12 barrels left, much as before.

**Clapboard (built).** Work for the idle once the ship that brought them has sailed, and more of it than anyone can finish (`clapboard.gd`).

- *The yard.* An open patch with chopping blocks and stacks of boards, for 4 lumber and up to 15 men. One man takes 10 days to split a load. It needs no tools and no engineer. It is hard work, so they eat more, and it takes any lumber that isn't set aside for building, even what the homes will burn that winter. The yard's window says how much that is, and an adviser speaks up when it runs short.
- *A bonus in the first year.* London's first letter adds, "if you can", to have 20 loads ready for the supply ship. If it is there when the ship lands, it wins favor (5, where an order wins 3), makes the next ship bring as much more as an order would, and half fills the ship, so that she sails sooner. If it isn't, nothing is lost. From the first letter on it is an order: 40 loads for each ship. What is loaded from the desk while a ship waits counts toward it, and is worth twice as much as lumber.
- *On the walls.* Once a ship has come, a bunkhouse's window offers to board its walls, for 20 loads and about 60 days' work between up to 8 people. It then burns a third less wood, about 34 loads a winter. The third is invented. Houses may follow; nothing else does. It is no help against fire.
- *History.* Newport took clapboard home in 1607, and again in 1608. The first buildings were mud and stud under thatch, or bark from 1608; clapboard walls came in over the century.
- *As measured* in twenty games of Jamestown to the first ship, with 90 barrels added on 1 October to stand for a governor who feeds people well: about 36 of 100 alive with a yard from 1 October and 40 without, as its men are not there to bury the dead or cut firewood. At the end of the last month before the ship, 12 of the 20 had all 20 loads.

**Less food left over (built).** The yard uses up very little of it. So the corn that the Paspahegh give unasked in the first autumn now goes by need: all of it to a colony with 30 days of food or less, none with 60 or more (`B.RELIEF_NEEDED`). It can still be had later that autumn, if things get worse. In ten games, a well-fed colony had 16 barrels left when the ship came and not 32, about two weeks of food; a hungry one was no worse off (38 alive, as before). Fishing and hunting are as they were.


## Specialized buildings, for later

Steve likes these, and they are for later. Each is unlocked by a person who arrives or a problem that comes up, not by a number of days. They would also give the second year something to spend its idle hands and spare food on. In the order proposed:

| Building | Unlocked by | What it does | What it costs |
|---|---|---|---|
| Tar kiln | The third ship, when London asks for pitch and tar | Burns pine stumps into tar to send home, and clears the land | People, and firewood wanted for winter |
| Infirmary | The first bad outbreak, or a surgeon | Takes the sick out of the bunkhouses, so that less goes round and more get well | Lumber, and healthy people to nurse |
| Blacksmith | A smith on the second ship | Mends axes and hooks | Tools have to wear out first |
| Glasshouse | The same ship or the next, when London asks for glass | A dear thing to send home, which wins favor | A great deal of firewood, for little at first |
| Palisade with bulwarks (built) and powder magazine | The first attack | Guard people and stores | A great deal of lumber. Pointless until the neighbors can attack |

When the real ones came is under "What the real ships asked for and brought", below.

**The engineer (built, then simplified).** Steve wanted the first months to feel more rudimentary and brutal, and the finer buildings to come as answers to problems. So a problem comes up, an adviser stops the game and suggests a building for it, and only then does it show in the Build window, grayed out. The player asks Tobias Reeve, the engineer, who is made up, to work it out (`research.gd`). He takes one at a time, does nothing unasked, and stops the game when he is done. Nothing else is ever grayed out.

| Building | What brings it up | Days to work out |
|---|---|---|
| Well | The shore's water turning foul, or anyone sick of bad water | 14 |
| Watch house | A theft | 14 |
| Smokehouse | Five barrels of fresh catch gone bad | 10 |
| Chapel | Eight deaths in thirty days | 20 |
| Kitchen | A quarter of everyone still eating cold, or a cook fire with no wood, once there is a well for it to stand by | 20 |
| House | Five sick at once from each other, or the first families | 20 |

- *From the start:* lumber camp, cook fire, storehouse, bunkhouse, fishing stage, hunter's camp and outpost. The graveyard shows, ready to build, with the first death, and corn fields with the first seed.
- *Two rules, and no more (Steve agreed).* Problems bring up what keeps people alive, as in the table: `BUILDS` in `warnings.gd`. Ships bring what London wants: when a ship brings an order that takes a building, it brings the means to make it too (`TAKES` in `orders.gd`), and its window says so. The first ship brings a cooper (cooperage), irons and a lantern (watch house) and a bell (chapel), unless trouble has brought those up already. The engineer still has to be asked. A reminder of orders after 90 days, and a building as a reward for orders done, were both built and then taken out, as this does the work of both.
- *The orders changed with it.* The watch house moved from the first orders to the first ship's. London no longer asks for a well, which nothing in the records says it did. Barrel staves took the place of lumber as what it wants sent home.
- *When they come up,* in eight games: the well on 1 June, the smokehouse in the middle of June, the chapel in July or August, the watch house with the first theft or the first ship, houses from the end of September and the kitchen in winter.
- *As measured* on maps 0, 1, 3, 5 and 7, with a governor who asks for each as soon as it comes up, digs in a hollow and reacts to hunger: 19 dead by 1 October and 47 by the end of March, against 10 and 29 with everything known from the start. At Jamestown (3 games), 29 and 66. Nearly half of the real colony were dead by that September.
- *Tried first:* an engineer who chose for himself, with every building grayed out from the start. It left the player nothing to notice, and too much to read.
- *History:* the first well in the fort was only dug in about 1609 ([Historic Jamestowne](https://historicjamestowne.org/archaeology/map-of-discoveries/james-forts-first-well/)), and the first to land lived in tents before there were houses.

**The cooperage (built).** While someone is at work in one, half as much of the dry food rots in the stores within 15 cells, and rats get half as much there (`coopering.gd`). It does nothing for the fresh catch. Its three people also split lumber into staves, a load to a bundle, for London's order of 30, and make no more than that. They leave whatever wood the homes will need until spring. The cooper, one with each ship, makes them twice as fast.

- *As measured* on maps 0, 1, 3, 5 and 7, to December 1608, against the same games without one: 463 barrels of dry food rotted and not 584, rats ate 187 and not 212, and 367 were left in store and not 200. It saved no lives: that food is lost in the second year, when there is enough.
- *The order is a test of winter lumber.* The governor who plays badly has none to spare until March, with 40 people idle, and so has no staves for the second ship. It was 40 bundles when that was measured.
- *With the new rules,* and no cooperage, 18 were dead by 1 October and 44 by the end of March.

**Problems with no building to answer them.** The rest are answered by a building, by what is there from the start, or by the desk (rations, bad food, the Sabbath). These are left:

- *Sickness going round.* Houses help, slowly. An infirmary would be the answer.
- *Rot in dry stores, and rats.* A second storehouse helps. The cooperage is the answer, from the first ship on.
- *Idle hands, and little to send London.* A tar kiln would be the answer.
- *The wood running out in winter.* Only more lumber camps. A sawpit, getting more lumber from each tree, could be the answer.
- *People hating their work* is put right by moving them. *Drought* can't be put right, and needn't be.

## What the real ships asked for and brought

Steve asked for this, to decide which buildings ships unlock. The game's ships come at close to the real times.

| Ship | In the game | What London wanted | Who came with it |
|---|---|---|---|
| The landing, May 1607 | May 1607 | Goods to pay for the voyage. Newport took home clapboard, and ore that proved worthless | 2 surgeons, a blacksmith, carpenters, a mason and bricklayers |
| First supply, January 1608 | January or February 1608 | The same. It took home masts, cedar, walnut, clapboard and more worthless ore | A cooper, a blacksmith, a surgeon, 2 apothecaries, 4 refiners, a jeweler, a pipe maker |
| *Phoenix,* of the same supply, April 1608 | April to June 1608 | Not found | No list found |
| Second supply, about October 1608 | September or October 1608 | Goods to pay for the voyage, gold, a way to the South Sea, a survivor of Roanoke, and Powhatan crowned. It took home trials of pitch, tar, glass and soap ashes, with clapboard and wainscot | "Eight Dutchmen and Poles" to make them, and the first two women |
| Gates's orders, May 1609 | 1609 | Pitch, tar, soap ashes, iron, steel, pipestaves, sturgeon, wine and silk grass; forts, a church and a storehouse in each town, a common store of corn, and night sentries | |

- *Sources:* the [lists of colonists](https://en.wikipedia.org/wiki/List_of_Jamestown_colonists), the [supply missions](https://en.wikipedia.org/wiki/Jamestown_supply_missions), [the colony's industries](https://www.gutenberg.org/files/40080/40080-h/40080-h.htm) and [Gates's instructions](https://gutenberg.org/cache/epub/36181/pg36181-images.html).
- *London didn't ask for a well,* in anything found. That order is ours.
- *What is built:* the first ship's part (see the two rules, above). *Next:* the third asks for tar and glass and brings those who can make them (tar kiln, glasshouse). In 1609 London asks for forts (guardhouse, palisade), once the neighbors can attack.

## Jamestown, ship by ship (chapters 1 and 2 built, the rest proposed)

Steve asked how to bring in new buildings, gifts, features and natural events with the later ships and years. The proposal is that each stretch between ships is a chapter with **one question** the player has to answer. Each brings at most two buildings, one lesson from the neighbors, one new thing to do and one event, and all of them bear on that question. Nothing comes only because time has passed.

**The ships come when the real ones did,** within some weeks, instead of every four months. This makes the gaps part of the story: ten months without a ship before the summer of 1609, then none in the last winter.

| Chapter | The question | Buildings | From the neighbors | New to do | Event |
|---|---|---|---|---|---|
| 1. The first summer, May to December 1607 (built) | Can you keep them alive? | Only the rudest seven, listed below | Wisacan for the sick; corn for whoever goes to their town in September | Exploring, trading | The salt river |
| 2. First supply, January 1608 (built, but for the beads) | Gold for London, or food? | Well, chapel, watch house, cooperage, smokehouse, kitchen, outpost, corn fields | Blue beads win a great deal, while they are few | Send people to dig for gold. The ship stays until she is loaded, and her sailors eat from your stores | Fire in a hard frost |
| 3. The *Phoenix*, April 1608 | Can you feed yourselves? | Blacksmith, sawpit | Girdling, beans and weirs, in time for planting | Hatchets made to trade, once copper is cheap. Hogs and hens | Drought |
| 4. Second supply, October 1608 | Goods for London, or wood for winter? | Tar kiln, glasshouse; houses, with the first wives | Powhatan asks for swords | Crown Powhatan as London orders, or refuse | A hard winter |
| 5. The hungry spring, 1609, with no ship | Hold together, or scatter? | Blockhouse at the neck | Oysters and wild roots | Send parties away to live off the land | Rats and rot in the corn |
| 6. Third supply, August 1609 | How do you take in so many? | Palisade, guardhouse | They stop coming, unless you kept their friendship | Found a second settlement | The hurricane that scattered the fleet |
| 7. The last winter, to May 1610, with no ship | Can you last behind the walls? | None | None, or corn in secret from old friends | Hold the fort, or break out for food | The siege |

*Three more events for chapters 1 to 3,* ideas for now: a party taken captive in December 1607, an exchange of young men with Powhatan in February 1608, and stolen tools and prisoners that spring. See "Powhatan, above them all" under Native Neighbors.

*What makes the chapters hang together:*

- *Feeling safe is what hurts next.* The well saves people who then need food. The ship brings food, and mouths. Tar for London burns the winter's wood. A big store of corn feeds the rats. The third supply is the most help and the most trouble.
- *The last winter is the exam.* What was done in the six chapters before decides how bad it is: the regard of the neighbors, corn in store, hogs, the palisade, and whether there is a settlement elsewhere. A governor who has done well should be able to avoid the siege, or come through it.
- *Lessons should come in season,* girdling and beans before planting and smoking before the sturgeon, and not at random as now.
- *Swords* buy corn in chapter 4 and are turned on the colony in chapter 7.

*Known* (Smith's *Generall Historie*, on [Project Gutenberg](https://www.gutenberg.org/files/56347/56347-h/56347-h.htm), unless said):

- *First supply.* The town burned by accident soon after they were lodged, thatched with reeds, in "that extreame frost", with arms, bedding and provisions. The ship stayed 14 weeks and ate their food, while there was "no talke, no hope, no worke, but dig gold". The gold was worthless.
- *Second supply.* It brought Poles and "Dutch-men" for pitch, tar, glass, mills and soap ashes, about seventy more without victuals, and orders to crown Powhatan. Smith thought that this only made him think more of himself, and trade less.
- *Early 1609.* In three months: tar, pitch and soap ashes, a trial of glass, the fort's first well "of excellent sweet water, which till then was wanting", some twenty houses, a blockhouse in the neck of the island, and thirty or forty acres planted. Three sows had become more than sixty pigs, kept on Hog Island, and there were near 500 chickens. "He that will not worke shall not eate" is of that winter.
- *Then the rats.* The casked corn was half rotten, and the rest eaten by thousands of them. Sixty or eighty people were sent down the river to live on oysters, and twenty to fish at Point Comfort. For 16 days the country people brought a hundred squirrels, turkeys and deer a day.
- *Third supply.* Nine ships, with their leaders wrecked on Bermuda, landed 200 to 300 people and little food in August 1609. Powhatan's siege began that November. About 60 were alive in May 1610 ([Historic Jamestowne](https://historicjamestowne.org/history/history-of-jamestown/the-starving-time/)).

*Still to look up:* what the *Phoenix* carried, whether smiths at the fort made hatchets to trade, and the new settlements of 1609 at the falls and Nansemond. *Only the game's:* the sawpit's place in it, that friends might bring corn in secret, and that a good governor can avoid the siege.

*The ending (agreed, to build with chapter 7).* The scenario ends in June 1610, when Lord De La Warr's ships come up the river, and not with a letter on 1 May. It is six weeks more, about 10 minutes, and the whole is a little over 4 hours at normal speed. Until chapter 7 is built, 1 May stays.

1. *The last winter,* with no ship, is the exam.
2. *Gates arrives from Bermuda* in late May. He looks like rescue, but brings over a hundred more mouths and little food.
3. *Leave or hold on.* If food is short, Gates urges the governor to give the place up. Leaving saves the people and ends the colony. Staying risks starving, as nobody knows when help will come. A colony with full stores is never asked, and that is its reward.
4. *De La Warr lands* and takes over as governor, which is why the term ends. He walks through the town that the player built, and the camera goes with him.
5. *The last page* sets the player beside history: how many are alive against the 60 or so there really were, the three years as a line of time (ships, fire, winters), and which of the first to land still live. There are four endings: Lost, Abandoned, Held and Flourishing. What London thinks is a second verdict, so one can save the people and still disappoint the Company, or the other way about. The player can play on.

It doesn't go on to 1614 and tobacco, which would take over nine hours and is about profit and not survival. That could be a second scenario, which begins where this ends.

*Known:* Gates's people found about 60 alive and the fort in ruins. Everyone left on 7 June, met De La Warr's ships off Mulberry Island on the 8th, about ten miles down the river, and turned back. He was governor from 10 June ([Library of Congress](https://www.loc.gov/collections/thomas-jefferson-papers/articles-and-essays/virginia-records-timeline-1553-to-1743/1610-to-1619/), [the marker at Mulberry Point](https://www.hmdb.org/m.asp?m=10336)). *To look up:* how many days of food they had left. *Only the game's:* that the governor has the choice, and that a colony could be flourishing.

*To settle when building it:* Gates can come as late as 5 June in `voyages.gd`, which leaves no time for the choice. De La Warr's day has to be uncertain, or whoever knows the history only has to wait.

*Built: the limits of the first year (December 2026).* Steve asked that the player be limited before the first supply, "but only just", so that it plays much as it went. Survival isn't limited.

- *Before a ship:* lumber camp, storehouse, cook fire, bunkhouse, fishing stage, hunter's camp, and a graveyard at the first death. There are 11 axes, 18 sets of hooks and 4 muskets, enough for two lumber camps, three stages and one hunter's camp. So the tools are the limit, and not a number of buildings.
- *With the first supply:* well, chapel, watch house, cooperage, smokehouse, kitchen, outpost and corn fields. The finer ones still go through the engineer. *With the second supply:* houses, as the first wives come then. The table is `OPENS` in `voyages.gd`. The neighbors neither sell nor give seed corn, or teach what is no use, until then.
- *The advisers:* of the river, one says that nobody can dig a well yet, and that food, a dry bed and good heart are what bring the sick through. From 15 September another warns that the fish leave in November, and to build a hunter's camp. Without one, every colony tried was dead before the ship came.
- *London expects the first summer:* in the first letter, only deaths past 40 of every 100 count against the governor, and not past 8. Without that, 6 of 10 governors were recalled over the second supply for deaths that they could not have prevented. With it, 1 of 10 was.
- *Measured* with the balance tool's governor, who plays badly: about 35 of 100 are alive when the first supply lands, from 23 to 53 over twenty games. It was about 55 before the limits, and in truth 38 of 104. With two stages and not three it was 18, and some colonies starved, so there are three. About 86 are alive in mid-September 1608, against 124 before.
- *History:* a rough church was there in 1607, and the fort's first well was dug early in 1609. So the chapel comes late here and the well early, for the game's sake. The numbers of tools are the game's. The palisade of 1607 is missing until chapter 6.

*Built: exploring and trading in the first year (December 2026).* Steve asked whether these should be limited too. Exploring isn't, as Newport went up the James within weeks. Trading follows the seasons, at Jamestown only.

- *They come first.* Wowinchopunck and his men come on 5 May or so, and the window that introduces them opens at the colony (`Trading.comes_first()`). There is no card for the smoke. This departs from the design, where trading opens with that expedition, and Survival keeps it.
- *Little to sell before the harvest.* From March to August they have a few barrels to spare (`LEAN_TO_SPARE`), and don't mind if nobody buys them. So copper is worth saving for the autumn. The gift of corn in September is as it was.
- *Going for corn by boat.* The town is close to the bank, so a party of 6 goes up in the shallop and is back in about 5 days, where 12 people walked for 17. Food costs 30% less there, as nobody has to carry it to the colony, and visitors bring less in the autumn than elsewhere. An adviser says from 10 September that the harvest is in. A quick second trip doesn't make them better friends.
- *An axe buys half of what it does elsewhere.* Otherwise one was worth 15 barrels in the town, and a barrel feeds one person for 49 days.
- *Measured* over ten games: 34 of 100 alive at the first supply, as before. The tool's governor makes one to three trips, and buys 16 barrels where it bought 12.
- *A hundred armed men (December 2026).* All hundred are drawn that first time. The game says so when they come out of the woods, in a column three abreast; they stand round the camp with their bows while the window is open, and walk home behind him. It is for show: nothing they do costs the colony anything yet. After that three come, as in Survival (`band_view.gd`).
- *History:* Wowinchopunck came on 18 May with a hundred armed men, and offered land by signs. It ended in anger over a hatchet ([Virtual Jamestown](https://jamestown.vcdh.virginia.edu/paspahegh/timeline.html)), and within weeks the fort was attacked. Both are built now: see "Fighting". The other towns that Smith went to, Kecoughtan, Warraskoyack and the Chickahominy, aren't in the game. The prices, and what they can spare, are the game's.

*Built: the real people (December 2026).* At Jamestown, 87 of the 100 who land, Robert Hunt included, and 70 of the 100 of the first supply, have the names and trades of men who were there (`planters.gd`). Whoever the lists leave out as "divers others" has a made-up name.

- *It changes nothing in the balance.* Names go to people by what they are good at already. The lists have five carpenters, two bricklayers and a mason, which are the 8 builders the game starts with, and 14 laborers, of whom 10 are its woodsmen. The proud are gentlemen and captains.
- *Trades with no use yet:* surgeons, apothecaries, James Read and Richard Dole the blacksmiths, refiners, tailors. Read is for the blacksmith's shop in chapter 3.
- *The blacksmith (an idea for later, not agreed).* One workshop, for James Read, from the ship of April 1608 on. The player decides what to make of each bar of iron:
  - *Axes,* for more lumber camps, or to trade for corn once copper has lost its worth. *Fish hooks,* for more stages. *Not muskets:* their barrels and locks came from England, and few of them is better for the game.
  - *The iron comes by ship,* a few bars each time. To smelt ore takes a furnace and a great deal of charcoal, and Virginia had no real ironworks until about 1620. Ore that is dug could only be cargo.
  - *Tools don't wear out.* That would be upkeep without a choice, though the design mentions it.
  - *The danger* is too much food: few bars, and neighbors who pay less for each axe as they get more of them.
- *Left out:* Edward Maria Wingfield, the first president, as the player has his place; Edward Brookes, who died on the way; and the second Anthony Gosnold and William Johnson, as two people can't share a name.
- *Nobody knows* who of the first supply came in which ship. The refiners and the jeweler are put with Newport, as the gold was dug that winter, and the rest are parted by the game.
- *For later:* the dates on which many of them died are known, mostly from George Percy, so the last page could tell what became of each. The second supply is listed too, and brought the first two women, Mistress Forest and her maid Anne Burras.
- *Sources:* Smith's list of 1624 ([Encyclopedia Virginia](https://encyclopediavirginia.org/primary-documents/the-original-jamestown-settlers-an-excerpt-from-the-generall-historie-of-virginia-new-england-and-the-summer-isles-by-john-smith-1624/)), the [Park Service's list](https://www.nps.gov/jame/learn/historyculture/the-first-residents-of-jamestown.htm), and for the first supply [Wikipedia's](https://en.wikipedia.org/wiki/List_of_Jamestown_colonists), which hasn't been checked against Smith.

*Built: the calendar and chapter 2.*

- *Five ships* (`voyages.gd`): the first supply between 20 December and 31 January with 60 people, the *Phoenix* in the spring with 40, the second supply in the autumn of 1608 with 70, the third in August 1609 with 200, and Gates after the governor's term. The people are history's and always come. The food is the game's, and the goods go from 60% to all of it by how many orders were carried out.
- *The Phoenix brings no letter.* She left England beside Newport. When she did judge the governor, on orders 80 days old, it cost 24 points of London's opinion, and one governor in six was recalled for it. So the orders of the first supply stand until the autumn.
- *The gold* counts as an order done (+3, against −6 for one missed), and costs 4 points when London learns that it was dirt. Lumber fills her as well, and earns up to 4. The sailors ate for 14 weeks in 1608; a barrel a day is the game's.
- *Gold that is found (an idea for later, not agreed).* Steve's: the player finds what looks like gold on a trip, digs for it, delights London, and pays for it afterwards. Now diggings can go anywhere by the water, and nothing is discovered.
  - The trip up the James finds "yellow earth that glitters". The game never says that it is gold, and one adviser doubts it, so that the player was warned.
  - Diggings can only go beside that place, and only once the first supply ship has come for gold. It is away from the town, so the diggers camp in the cold. They aren't fishing or hunting, and her sailors eat the stores until she is full. Lumber or clapboard can still fill her.
  - London's next letter is delighted, and that ship brings more. The one after says that it was dirt, and takes away more than was gained: about 10 points up and 14 down to begin with, where it is 3 and 4 now.
  - It has to stay a real choice for whoever knows the history: a rise now for a worse fall later, which may tempt a governor about to be recalled.
  - To settle first: whether the place can be reached on foot from the island, and what becomes of the order for gold if nobody has been up the river.
- *The fire* comes once, 4 to 10 days after the first supply lands, at the first hard frost if there is one, and only where a hearth is lit in a home. Whoever leaves gaps wider than two cells loses one building. A site's window warns of roofs too close.
- *Measured:* eight games with the balance tool's governor, who never loads the ship. 50 of 100 were alive before the first supply came. The two ships made them 150, and 126 were alive at the end of August 1608, so about 25 died, from 14 to 40 by the map. In truth about 28 of 158 did. Nobody was recalled. (This was before the limits above.)
- *Left:* blue beads. The history says that the fire took the palisade, arms and bedding too. In the game only buildings and what is in them burn.

*In the order to build:* (1) the real ship calendar (built); (2) chapter 2, the fire, the gold and the ship that stays (built); (3) chapter 3, hatchets and hogs; (4) chapter 4, with Powhatan; (5) chapter 5; (6) chapters 6 and 7 together with the ending, as attacks on the colony are the largest piece. Each can be played as it lands. Survival keeps its ships every four months, and gets the buildings but not the story.

## Year 1 checked, and year 2 proposed (December 2026)

Steve asked for both. The dates and numbers come from Smith's [*A True Relation*](https://encyclopediavirginia.org/primary-documents/a-true-relation-of-such-occurrences-and-accidents-of-note-as-hath-hapned-at-virginia-since-the-first-planting-of-that-collony-by-john-smith-1608/) (1608), his [*Generall Historie*](https://www.gutenberg.org/files/56347/56347-h/56347-h.htm) (1624) and [Percy](https://encyclopediavirginia.org/primary-documents/the-dying-time-an-excerpt-from-observations-gathered-out-of-a-discourse-of-the-plantation-of-the-southerne-colonie-in-virginia-by-george-percy-1625/), unless said. Smith tells it all to his own credit, and nobody wrote down the Powhatan side.

### Year 1, as the game has it

| Event | In the game | What is recorded | |
|---|---|---|---|
| The landing | 1 May | 14 May | Two weeks early, and so is the first visit |
| The first visit | About 5 May, a hundred men | 18 May, four days after landing | Right |
| The great attack | 24 to 28 May, 200 men; about 11 hurt and 1 or 2 dead | 26 May. A boy killed and 13 or 14 hurt (1608), or 17 (1624). Smith says 400 men, and [Historic Jamestowne](https://historicjamestowne.org/history/jamestown-timeline/) 200 | Right |
| Arrows from the grass, then peace | Some weeks, sooner with a wall | Alarms for six or seven days after. The fort was done on 15 June, and peace offered that week | Right |
| Newport sails | 22 June | 22 June, leaving food for 13 or 14 weeks | Right |
| The dying | About 41 dead by 10 September, mostly of the river | About 46. Percy blames the river too, but says that most died of "meere famine", and a few of wounds | Right in number. Hunger has too small a part |
| Corn from the neighbors in September | Brought to the colony, once | They brought it to the fort themselves | Right (it was given only to a party that went to their town) |
| Going out for corn | From September, by shallop | The same, that autumn | Right |
| The Chickahominy | Found after the first ship comes | Smith went on 9 November 1607, and came home with boatloads | **Two months late,** on purpose |
| Smith taken captive | Not there | December 1607 | **Missing** (planned) |
| First supply | 20 December to 31 January | Newport, early January | Right |
| The fire | 4 to 10 days after. One home, and what stands close to it | 5 or 6 days after. Nearly the whole town, the palisade and much of the food | Right day, **far too mild** |
| Gold | The ship waits for it until 10 April, and her sailors eat | The same: 14 weeks, "no talke, no hope, no worke, but dig gold" | Right |
| Copper loses its worth | When her sailors trade | The same | Right |
| Savage and Namontack exchanged | Not there | About February 1608 | **Missing** (planned) |
| Thefts and prisoners | Not there | Spring 1608 | **Missing** (planned) |
| The *Phoenix* | 15 April to 10 May. Would be glad of cedar, and stays until 2 June | 20 April. She loaded cedar, and sailed on 2 June | Right (she stayed 10 days, and wanted nothing) |

*Different on purpose:* the well comes a year early and the church late, and there are no fields before the first supply. The English did sow corn in their first weeks, and by 15 June it stood as high as a man (Percy). What it brought in wasn't found.

*To put right, small ones first:*
1. *Built:* in September the neighbors come with the corn. Whoever is well fed, or has made enemies of them, gets none.
2. *Built:* the *Phoenix* stays until 2 June, and is glad of 20 loads of lumber, as a bonus.
3. The fire can take a storehouse, and jumps farther. It has to be measured, as it comes when food is shortest.
4. The Chickahominy open on 9 November, if the capture is built. Without it, leave them.
5. The thefts, for the empty spring.

### Year 2, May 1608 to April 1609

*What happened:*
- *Summer.* Smith was away in the barge from 2 June to 21 July and again until 7 September, to map the bay. In July he found the newcomers "all sicke". Food was wasted, and more was spoiled by rain. On 10 September he became president.
- *Autumn.* The second supply, about 1 October, brought some seventy people and hardly any food, to a colony of about 130. London wanted a lump of gold, the way to the South Sea or a survivor of Roanoke, and Powhatan crowned. The crowning made him ask more for his corn. Newport took 120 men past the falls to the Monacans, in the weeks when corn was to be had, and they came back "halfe sicke" with nothing. Meanwhile the ship's sailors bought the colony's tools on the sly: of two or three hundred, scarcely twenty were left in six or seven weeks.
- *Winter.* The neighbors' harvest was poor, and Powhatan told his people to sell nothing. Smith got corn from the Nansemond by burning a house. In January Powhatan asked a basket of corn for each sword. The builders sent to him changed sides and gave him weapons, and he moved farther off. Eleven men drowned in a skiff.
- *Early spring.* Smith took Wowinchopunck prisoner, who escaped from his chains. The English burned houses and killed six or seven people. Okaning spoke for peace: his people could plant anywhere, he said, but the English could not live without their harvest.
- *Spring.* A well, some twenty houses, a blockhouse, and thirty or forty acres dug. Three sows had become sixty pigs in 18 months. Then the corn in the casks was found half rotten and the rest eaten by rats, and people were sent off to live on oysters and fish.
- *All told,* Smith counts seven dead of 200 in nine months, besides those who drowned.

*The question of the year:* **whose colony is it: London's, Powhatan's or your own?** The first year was about staying alive. In the second there are enough hands, and three parties want them.

*Seven events.* Each is a choice, shows its price, and comes back later. 1, 2 and 4 are built (see below). The rest are proposed and not agreed, and their numbers are still to be set.

| | When | What happens | The choice | What comes of it |
|---|---|---|---|---|
| 1. Three sows | May 1608, with the *Phoenix* | Hogs are landed | Eat them, or pen them and leave them be | A few barrels now, or many by the next spring. Hungry people steal them, and raiders kill them |
| 2. The newcomers' summer | June to September | Whoever came since the last summer falls sick twice as easily | None in a window. Wells and roofs for them, or a harder summer | It asks for building in the spring, when the ship's food makes one feel safe |
| 3. The crown and the falls | October, second supply | London orders Powhatan crowned, and a march past the falls | Do both, one or neither. Each takes men and the shallop in the weeks when corn is cheap | London's favor, against dearer corn and an emptier store all winter |
| 4. The sailors' trade | While that ship lies there | Axes, hooks and guns leak away to her sailors | Forbid it (a rule, which needs a watch house), hurry her off with a small cargo, or let it be | Tools lost and copper worth less, against sailors who sell the colony food |
| 5. A sword for a basket | January 1609 | Powhatan stops all trade, and offers corn for guns, axes and builders | Pay, seize corn from a town, or go hungry | A full store now, and better armed raiders in the third year. Seizing brings war |
| 6. Their leader in chains | February, if there is trouble with the Paspahegh | After a raid is beaten, or a theft, their leader is taken | Let him go, trade him for tools, or hold him | Regard; or tools; or quiet while he is held, with guards all the time, and war if he escapes |
| 7. Scatter | April 1609 | Rats and rot are in the corn | Send people to the oyster banks, to fish at the point, to live with the neighbors if they are friends, or keep them together | Fewer mouths at home, but no work from them, and they are alone if there is trouble |

- *What they have in common:* 3 and 4 empty the store, so that 5 tempts. What is paid in 5 is met again in the last winter. 1 and 6 decide how bad 7 is.
- *What makes it bite:* the second supply lands 120 barrels in the game, about 12 weeks of food for its 70 people. In truth it was next to nothing. It should be about 20, once the rest is there, and the balance measured again.
- *Real people.* Wowinchopunck and Powhatan had good reasons for all they did, and the game should let them say so. Okaning's speech belongs in 6. That Smith nearly drowned Wowinchopunck in a fight is Smith's story, and stays out.
- *Left out:* the drowned skiff, as it is a death without a choice; Ratcliffe's "palace", as the player is the governor; the voyages up the bay, as they would take the shallop and the player's eyes away all summer. London could have a map as a bonus.
- *Not found:* the day in 1609 when the rats were discovered.
*As built (December 2026):*
- *The sows* (`hogs.gd`). Three come with the *Phoenix*, and an adviser stops the game: build a pen, eat them or not now. Two barrels each if eaten. In pens they breed, 3 to about 55 in 18 months if there is room, at 30 to a pen, so that a second is wanted in the end. Without a pen one strays every few weeks. The hungry steal them, and raiders who have their way take a third.
- *The newcomers' summer* (`Health.is_first_summer()`). Whoever landed since the last one falls sick twice as easily from June to September. Captain Hale says so in May, while there is time to dig a well and build roofs.
- *The sailors' trade* (`sailors.gd`). The second supply lies there until 1 December. Tools go to her a few at a time, for a barrel of food each (two made it a bargain, and forbidding it never worth while). The player hears of it once two are gone: let it be, forbid it, which takes a watch house with people in it, stops four fifths of it and is minded, or send her home at once, which London holds against the governor. What the sailors sell on also makes axes worth less to the neighbors.
- *As measured* on five maps, with the test governor. The neighbors bringing the September corn leaves year 1 as it was: 49 dead by the New Year, 52 before. The newcomers' summer costs about 7 lives by October. Eight hogs by December 1608 are on the way to some 55 by the last winter. Without a rule, about 30 tools go to the sailors, half of what there is. At that point the colony has as much food either way, so the choice is between tools and content people.
- *Taken as a whole* they are small, on purpose. The year has no middle yet: that is Powhatan's.

- *In what order:* 4, 2 and 1 came first, as they need nobody new. Next is Powhatan, with 3 and 5, which make the year. Then 7 and 6.

## Fighting (built on trial, December 2026)

Steve wanted a violent force to deal with, so that there is a reason for a palisade and a militia, and wanted to be able to take it out if it doesn't feel right. He played it and liked it: the first attack comes so soon that one has to choose between a palisade and everything else. So that stays early.

**Choose, then watch.** The player decides who, where and with what, and then watches. Nobody moves soldiers about: that would be another game. Fights are rare, quick and costly.
- *Before:* a palisade with bulwarks, men to stand at them, and drill on Saturdays, a rule at the desk. All of them take people from other work.
- *The alarm:* the game stops for one order. Shut the gates (or fall back to the houses), go out to meet them, or offer copper. Captain Hale gives his opinion of each, never a number.
- *Attacking:* 10 or 18 men in the shallop, or 30 on foot, go to demand corn, to seize it or to burn the town. It takes 10 men from the bulwarks to lead them.
- *What keeps attacking from being the best way:* the neighbors stop trading, raid, and find the colony short of men while a party is out. Peace costs copper or corn, and driving them out costs more: see below.
- *What decides a fight:* numbers, muskets, drill, health, spirits and cover.
- *Two kinds of gun.* 20 matchlocks are for fighting and never hunt. Each man at a bulwark has one. Hunters and the watch house have fowling pieces, and bring them if they are near enough to hear the alarm.
- *They are not villains.* The first attack is because the English settled on their land. After peace, every raid has a cause that the player gave and can read.

**Growing tension** (December 2026). Steve wanted the neighbors to see the colony spreading and to like it less as time goes on. It rises and falls: gifts, kept promises, guards and walls always buy some quiet, and growth makes that quiet dearer. In both Jamestown and Survival.
- *What they mind:* outposts, felled trees, fields of corn, buildings far from the camp, and more people with every ship. In 1608 Powhatan said as much to John Smith.
- *First they say so.* Whoever comes to trade names what troubles them most: "You said that you would go home. Now you plant corn."
- *Then they ask.* The game stops for an answer: take that outpost down within a month, or start no field or outpost and build nothing far out for four months. The governor gives their word, pays copper for the land, or refuses. They ask for more copper each time.
- *Then they come.* Raids follow a refusal, a broken word, or anything that no promise would mend, such as blood.
- *A promise* can be looked up on the Neighbors page, and the window for placing a building says if it would break it.

**Burning their town** (December 2026). Steve wants alternate history to be possible, at Jamestown too: a governor who is aggressive can stop the raids for good, and loses those they traded with.
- *They have so many men* (`FIGHTERS`): 40 at Jamestown, as Smith counted, and 24 to 30 in Survival. Every raid that is beaten leaves fewer, and they mend slowly.
- *A burned town* is built again in two months, by people who are angrier. With a third of their men or fewer, they go to live with others and don't come back. Their families are in the woods before anyone gets there, nobody is cheered for it, and the smoke over the trees is gone.
- *What it wins:* no more raids from them, the corn in their houses, and their clearing, which is dark earth.
- *What it costs:* trade, seed corn, gifts and what they teach, at Jamestown the corn they give the hungry, men, London's favor, and the trust of the Chickahominy. A month or two later their friends come once, in force. At Jamestown that attack stands in for Powhatan until he is built.
- *The ending* says what the player did to them, beside what really happened.
- *Survival's neighbors are made up,* so that nobody burns a real people's town there. They are named after a river or a wood, such as the Blackwater people, and their leaders have no names, as any name would be a guess at a real language.

**The palisade.** Rebuilt in December 2026 from Steve's design. There is no militia house or guard post any more: the bulwarks are the garrison.
- *Drawing.* A click for each corner, in a window of its own that adds up the length, lumber, time and men. It needn't go right round: one wall across a gap will do. Clicking the first corner again closes it, and Escape stops drawing and leaves the window open. A corner can be dragged, or clicked to move it, give it a bulwark or take it out, and a stretch of wall clicked for a gate or one more corner. The plan is kept if the window is closed, so that trees in its way, which show red, can be cut first. It keeps a cell away from buildings.
- *Paying.* A plan can be begun without the lumber for it. The builders take what comes in that homes won't need to burn, and can be told to stop for now. A load makes two cells, a gate takes 2 loads and a bulwark 6. Forty men take about 8 days over a wall for the camp.
- *Bulwarks.* Two men with matchlocks at one keep anyone from climbing 12 cells of wall, each way. One man covers half that. More, up to six, only make it stronger. The unprotected part shows red, with a sign over each stretch, while the wall is planned or chosen. The men do nothing else, and leave to eat one at a time. If one dies, a sign over it asks for another.
- *Changing* a wall takes down only what no longer fits, for half its lumber, and then builds the rest. There is a gap till then.
- *Gates* keep 3 cells from any corner (`GATE_CLEAR`), so that there is always room for a bulwark. One is only asked for if the wall would shut people in, and then it has to lead somewhere: Steve put one onto a strip of bank with the creek behind it, and wasn't told why it didn't count. Now it goes to the nearest place where people can get through, and the game says so (`Palisade.gate_through()`). Bits of bank under 60 cells with nothing on them don't need one (`SCRAP`). Where no bulwark protects a gate, it can be broken in. Raiders who set out for somewhere inside before the gates shut used to walk on through them. Now they stop there (`Fighting._is_stopped()`). Each gate is shut once nobody else is coming in by it, or when raiders are within 4 cells (`GATE_NEAR`), and whoever is too late hides where they can. If the order is to go out and meet them, the gates stay open and anyone can come in.
- *No inside or outside.* Steve asked what happens if a wall divides a town in half, and whether raiders shouldn't simply have an objective, with a wall in the way of it or not. So in December 2026 forts, yards inside them, and falling back from one to the next were taken out. The game now only asks which land raiders could walk to with the gates shut (`approach.gd`). Walls still join up with each other, with water and with bluffs, and a wall within another is one more in the way. In place of "Way in", the window says what raiders could still walk to, such as "The storehouse, bunkhouse 2 and bunkhouse 3", and each has a red line round it. Which side the platform is on is only for looks. It is one side for the whole wall, away from where raiders come from or from whatever stands near it (`PalisadeView.ways_out()`).

**The great attack** (`Battle.is_all_out()`) has to feel hopeless, which Steve asked for after playing it. All 200 come out of the woods round the camp and shoot, about 150 of them at any one time, where it used to be 34 while the rest hung back. Nothing the colony can do without a wall stops them. Then the ship runs her guns out (`GUNS_FROM`), and two or three shots break them, as in 1607. With so many arrows only a few hit (`HIT_AS_MANY`), so it costs about 11 hurt and 1 or 2 dead, as it did then. Going out to meet them costs a few more. With a wall and men at its bulwarks hardly anyone is hurt. Over 8 games each, 46 were alive at the New Year without a wall and 45 with one, where it was 49 and 48.

**When they leave,** each runs for a place of his own among the trees, away from the camp (`Fighting._way_off()`), or to the canoes.

**What raiders do.** They pick a place, and then the shortest way to it.
- What they pick is worth more the more people live there and the more food it has, and less the harder it is to get to (`W.EASE`): everything if they can walk there, 70% by water, 60% over a wall that nobody protects and 25% if all of it is protected. A wall through a town sends them to the open half, unless the other is worth far more. They don't stop on the way to shoot at men on a wall.
- Round the end of a wall, if that isn't far out of their way (`WAY_ROUND`). If they can't walk there, they come in canoes, to any shore on that side that isn't within 16 cells of a bulwark with men at it.
- If not, over it where no bulwark protects it, or through a gate there.
- If all of it is protected, a small raid gives up, and one of 40 or more may rush the bulwark with the fewest men.
- They go for people near them first, and then take food or set fire to a building. Six of them carry fire, and only someone right in front of them stops them. A raid burns one, or two if there are 60 of them, but never one with food in it, and people with buckets can save what is next to it. The first attack at Jamestown burns nothing.

**Hiding** (December 2026). Whoever has no gun runs for the nearest roof that they would get to before the raiders, and goes up to 25 cells farther for one that raiders can't walk to. A bunkhouse holds 30, and anything else 10. The rest crowd together behind a wall, or by the stores. In the first weeks there is no roof, so everyone crowds by the ship, as before. Nobody can shoot at people indoors, but fire drives them out to look for another roof. So a building is not as good as a wall: with 80 beds, 100 raiders hurt about 19 and burned a home in most fights, and with a wall and men at its bulwarks they hurt one or two and burned nothing.

*For testing:* the Dev panel sends 3, 30 or 200, from any side.

**Survival.** The start screen asks for friendly or aggressive neighbors.
- *Friendly:* the fighting is there, but they put up with nearly anything but blood.
- *Aggressive:* they come in the second week and tell the colony to go, and about 110 attack around day 19. After that they come again every month or two, for the fields and stores, as long as they want the land back. Friendship, guards and a wall each make them think again (`LAND_ANGERS`).

**As measured** with `tools/balance.gd`. Games differ far more by luck than by any of this, so only the direction is to be trusted.
- *Jamestown,* 24 games each, alive at the New Year: 55 without a wall (median 48), and 50 (median 48) for a governor who puts everything off to build one at once, with two men at each bulwark. The wall cuts the dead from fighting and wounds from 3 to almost none, and costs more than that in sickness. So it is a real choice there.
- *Survival, aggressive,* 10 games each, alive at the New Year, with a governor who digs a sweet well at once and builds more fishing stages when food runs short: 69 without a wall (median 74), with raids after the first attack in seven games of ten, and 84 with one (median 85), with none. So there the wall pays.
- *After raids were rebuilt round a target,* 8 games each, alive after 235 days: Jamestown 50 with a wall and 46 without, as before. Survival, aggressive, 82 with a wall (median 88) and 75 without (median 85), where it was 88 and 87. Three of those games without one lost people to hunger, as some did before. A wall that is half built when they come is no better than none: they walk through the gap.
- *Survival, friendly,* 12 games, before the bulwarks: nobody was attacked, and it went as well as with no fighting at all.
- *Three ways to govern,* 8 games each, alive on 22 October 1608, played by a governor who isn't good at it. The numbers swing widely from game to game, so only large differences mean anything.

| | Trades, keeps its word | Builds a wall, keeps its word | Builds a wall, refuses | Burns the town |
|---|---|---|---|---|
| Survival, aggressive | 37 | 69 | 48 | 50 |
| Survival, friendly | 66 | | | 40 |
| Jamestown, at the New Year | 49 | 48 | | 37 |

- *Burning is a real choice and never the best one.* With aggressive neighbors it does better than no wall at all, and worse than a wall and kept promises. With friendly ones, or at Jamestown, it costs a quarter to two fifths of the living. They die of hunger more than of arrows: the men who guard and march don't fish, and nobody sells them corn. It takes two burnings as a rule, and they are gone by day 45 to 160.
- *Refusing* brings about four fights in 18 months, where keeping one's word brings one.
- *The friends' attack* kills next to nobody if there is a wall with men at it, and the governor who burns always has one. If playing shows that it is no threat, raise `FRIENDS_SIZE`.
- *What a wall costs* is lumber, and longer ways to the trees. A governor whose gates faced away from them got next to no lumber for weeks, so it needs a gate toward them.
- *Stores are never burned.* When they were, a colony lost 188 barrels on day 19, and that was the end of it.

**To turn it off:** `ON` in `scripts/sim/war_balance.gd`, or `-- --fighting=no` for one game, or Fighting in the Dev panel.

**To take it out:** delete the files below, and then what names them: Godot says where, as each is a `preload()`. `git grep -nE "War|Fighting|Militia|Palisade|Battle|W\."` finds the rest.
- `scripts/sim/`: `war.gd`, `war_state.gd`, `war_balance.gd`, `patience.gd`, `town.gd`, `battle.gd`, `fighting.gd`, `militia.gd`, `palisade.gd`, `approach.gd`
- `scripts/view/`: `war_window.gd`, `war_cards.gd`, `war_words.gd`, `wall_tool.gd`, `wall_menu.gd`, `palisade_window.gd`
- `scripts/view/map/`: `war_models.gd`, `battle_view.gd`, `palisade_view.gd`
- `tests/test_war.gd`, `tests/test_war_windows.gd`, `tests/test_patience.gd`, `tools/rings.gd`

**History.**
- The visit of 18 May ended in anger over a hatchet, and attacks followed from 26 May to 14 June ([Virtual Jamestown](https://jamestown.vcdh.virginia.edu/paspahegh/timeline.html)). About 200 men of five peoples came on 26 May ([Virtual Jamestown](https://jamestown.vcdh.virginia.edu/Wowinchopunk.html)), and wounded 11 and killed one or two ([Historic Jamestowne](https://historicjamestowne.org/history/jamestown-timeline/)).
- They shot from the woods and long grass, and vanished. A man could loose several arrows while a musket was loaded ([Encyclopedia Virginia](https://encyclopediavirginia.org/entries/first-anglo-powhatan-war-1609-1614/)).
- The palisade was of upright logs some 14 feet high, set in a trench ([Historic Jamestowne](https://historicjamestowne.org/archaeology/map-of-discoveries/palisades/)): a triangle of 100, 100 and 140 yards ([Colonial Williamsburg](https://research.colonialwilliamsburg.org/Foundation/journal/Summer11/jamestown.cfm)), up in 19 days ([HMDB](https://www.hmdb.org/m.asp?m=100110)). It wasn't always square: it had five sides by 1609, and at Henricus in 1611 one ran right across the neck of the peninsula ([Virginia Places](https://virginiaplaces.org/settleland/henricus.html)). What Plymouth's looked like isn't known ([Plymouth Archaeology](https://www.plymoutharch.com/?p=777)).
- *James Fort, looked up in December 2026.* It was finished on 15 June 1607. The river side was 140 yards and the others 100. Logs or planks and strong posts went 4 feet into the ground and stood 14 or 15 feet above it, with a ditch before them. The main gate faced the river, there was another at each bulwark, and a demi-culverin stood at each. Streets 8 to 10 yards wide ran inside the walls, and the guardhouse, storehouse, chapel and market place were in the middle ([National Park Service, from Percy, Smith and Strachey](https://www.npshistory.com/publications/colo/james-fort.pdf)). A heavier post stood every 20 feet ([Historic Jamestowne](https://historicjamestowne.org/archaeology/map-of-discoveries/palisades/)).
- *Bulwarks* were raised, stood out from each corner like a half moon, and had a gun or two each. They mattered because nobody on a wall can shoot at whoever is within 20 feet of its foot: only guns that stick out from the corners can ([Noel Hume, on Martin's Hundred](https://stsmith.faculty.anth.ucsb.edu/classes/anth3/studyguide2/11.SG_assign9.pdf)).
- *A small fort:* Martin's Hundred, about 1619, was 93 by 130 feet at most, with posts every 9 feet, rails, and planks on them ([1994 field report](https://historicjamestowne.org/wp-content/uploads/94report.pdf)), a watchtower at one corner and a gun at another. Noel Hume guessed at pales 7 and a half feet high, with a step about 3 feet high to shoot from. The Powhatan burned the houses there in 1622 ([Maryland Archaeological Conservation Laboratory](https://apps.jefpat.maryland.gov/diagnostic/SiteSummaries/Site44JC115.aspx)).
- *Blockhouses* had garrisons of their own: at the neck of Jamestown island and on Hog Island in 1609, and the whole company drilled every Saturday outside the west bulwark ([Smith](https://www.gutenberg.org/files/56347/56347-h/56347-h.htm)). The two small forts at Hampton had 15 soldiers each and no cannon in 1613, and the one at Point Comfort 25 men and four guns in 1611 ([Hatch](https://www.gutenberg.org/files/30780/30780-h/30780-h.htm)). How many stood watch at Jamestown isn't known.
- *From memory, and still to be checked:* the envoy of peace in June, and how long a musket took to load.
- *The game's own:* every number, the marches of 10 or 18, and that peace has a price in copper.

**Potential idea, for later: blockhouses.** A small, strong house with a garrison of its own, standing alone with no wall, to hold a frontier outpost or a neck of land. Jamestown had them at the neck of the island and on Hog Island. Not to be built until the palisade and its bulwarks have been played.

**Next, if it stays:** Powhatan, who should judge how the Paspahegh were treated, and then the blacksmith. London could order a palisade.

## Set aside, to try if playing calls for it

The worry is that players forget what is only in a menu, such as the rules and exploring. Ideas talked over and not chosen for now: setting each rule at the building it belongs to, a governor's tent that is improved instead of built twice, exploring camps that parties set out from, so that where one stands matters, and a trading post after all. Signs on the map and advisers who speak up help whatever is chosen.

## History for the player to read (asked for, to build)

The player should be able to read what really happened, in a page of the desk or a window of its own, and plan by it. What they read has to be true, and true in the game as well: whoever learns that the sturgeon come in summer should find them there. Each note is short, says who wrote it, and says what is known and what is only the game's. This is what we have so far, with where it comes from. Add to it whenever something is looked up.

**The year in Virginia**

| When | What there is | The source |
|---|---|---|
| March to May | Shad, herring and alewives run up the rivers to spawn. The Powhatan eat migrating fish and plant. Late winter and early spring are their hungry time | [Encyclopedia Virginia](https://encyclopediavirginia.org/entries/diet-in-early-virginia-indian-society/) |
| May to October | Sturgeon, "plentiful" in the James. "From May to September, those that escaped lived upon sturgeon, and sea crabs" (Smith, of 1607) | [Historic Jamestowne](https://historicjamestowne.org/collections/artifacts/sturgeon/), [Smith](https://www.sageamericanhistory.net/colonial/docs/johnsmith.html) |
| Late summer | Harvest. By September "the sturgeon gone", the provisions spent, and the neighbors bring food (Smith) | [Smith](https://www.sageamericanhistory.net/colonial/docs/johnsmith.html) |
| Late November to January | The Powhatan leave their towns for the forest, to hunt "large numbers of deer" together and gather nuts | [Encyclopedia Virginia](https://encyclopediavirginia.org/entries/diet-in-early-virginia-indian-society/) |
| Winter | Geese, ducks, swans and cranes. "The rivers became so covered with swans, geese, ducks, and cranes that we daily feasted" (Smith, of 1607) | [Smith](https://www.sageamericanhistory.net/colonial/docs/johnsmith.html) |

**Food**

- *Sturgeon.* Smith in 1609: "We had more sturgeon than could be devoured by dog and man, of which the industrious by drying and pounding, mingled with caviar, sorrel, and other wholesome herbs, would make bread and good meat." They grow to 12 feet. The Company sent "dressers of sturgeon" to make a trade of it, and by 1630 had given up, as it was too hard to keep in the summer's heat ([Historic Jamestowne](https://historicjamestowne.org/collections/artifacts/sturgeon/)).
- *Wildfowl.* About 180 bones of Canada geese have been found at Jamestown, some of them cut, burned or gnawed by people. They wintered in Virginia and went north in summer ([Historic Jamestowne](https://historicjamestowne.org/?p=74182)). The ducks were mallards, wood ducks, black ducks and others ([Historic Jamestowne](https://historicjamestowne.org/collections/artifacts/duck-bones/)). Alexander Whitaker, a minister: in winter the rivers and creeks are "over spread every where with water foule" ([Ducks Unlimited](https://ducks.org/hunting/duck-hunting-stories/waterfowling-in-a-new-world)).
- *Smoking.* Smith: "Powhatan their great King, and some others that are provident, rost their fish and flesh upon hurdles as before is expressed, and keepe it till scarce times" (*The Generall Historie*, on [Project Gutenberg](https://www.gutenberg.org/ebooks/56347)). The households of leaders smoked meat to have some for guests in the lean months, and the English called it "barbecuting" ([Encyclopedia Virginia](https://encyclopediavirginia.org/entries/cooking-in-early-virginia-indian-society/)). These are about the Powhatan peoples; nothing we have found says so of the Paspahegh by name. The Powhatan prepared and stored meat for the end of winter, and smoked oysters were traded up the James ([Encyclopedia Virginia](https://encyclopediavirginia.org/entries/diet-in-early-virginia-indian-society/)). We know of no smokehouse in the fort: that is the design's.

What this file says elsewhere of the kitchen, the chapel, the wells, the neighbors and the island belongs there too, with its sources.

**What ate the food** (the drought and the rats are in the game, the rest is not)

The real colony never built up a store like the game's. It lived from ship to ship, and on what the Powhatan gave, sold or had taken from them ([Encyclopedia Virginia](https://encyclopediavirginia.org/entries/jamestown-settlement-early/)).

- *Drought.* 1606 to 1612 was the driest seven years in 770, by the rings of bald cypresses, and worst in the Tidewater ([Stahle and others](https://cypress.uark.edu/?p=665)). The neighbors were short of corn too. *Built:* Jamestown gets three fifths of the usual rain, by longer dry spells (`Place.rainfall`), for its corn and the neighbors'. It isn't built that wells and the river get worse for it, though the river was saltier. Less rain also means faster building and fewer barrels spoiled on the beach.
- *Rats.* They came with the ships. In 1609 Smith found the casked corn "halfe rotten", and the rest eaten by thousands of them ([Historic Jamestowne](https://historicjamestowne.org/collections/artifacts/rat-bones/)). *Built:* they come ashore with the first supply, everywhere and not only at Jamestown. A place keeps as many as the square of its food, up to 200 barrels, so two storehouses half full lose half as much as one that is full. People share food out among storehouses near each other once there are rats. Cats come with the families, but only for looks.
- *Casks.* The barrels in the game are coopers' casks already, and so was the corn that rotted and was eaten in 1609. So they are no cure. John Lewes, "a Cooper", is in Smith's list of the first supply, and staves were an early thing to send home ([a booklet on the colony's industries](https://www.gutenberg.org/files/40080/40080-h/40080-h.htm)). Idea: a cooper who comes by ship, as the baker does, and has a workshop: tight casks go bad more slowly, and staves are freight for London.
- *Fire.* On 7 January 1608, days after the first supply landed, the fort burned with its storehouse and most of its provisions ([timeline](https://historicjamestowne.org/history/jamestown-timeline/)). *Built* for Jamestown, once, a few days after the first supply: see "Jamestown, ship by ship".
- *Bad grain.* Smith wrote that the first wheat and barley had lain 26 weeks in the hold, and had as many worms as grains. A man got half a pint of each a day.
- *Poor fishermen.* The settlers showed little will or skill to hunt, fish or farm ([Encyclopedia Virginia](https://encyclopediavirginia.org/entries/starving-time-the/)). Fishing brings the game's colony about 500 barrels before its first winter, more than anything else does.

**Corn from the neighbors** (from Smith's own books, *A True Relation* of 1608, on [Encyclopedia Virginia](https://encyclopediavirginia.org/primary-documents/a-true-relation-of-such-occurrences-and-accidents-of-note-as-hath-hapned-at-virginia-since-the-first-planting-of-that-collony-by-john-smith-1608/), and *The Generall Historie* of 1624, on [Project Gutenberg](https://www.gutenberg.org/files/56347/56347-h/56347-h.htm). He tells it his own way, and the second was written long after.)

- *Given first.* In late summer 1607 the neighbors brought corn before it was half ripe, unasked. About 46 men were dead by 10 September. With twenty days of provisions left, they brought "great store both of Corne and bread ready made".
- *Then bought.* That autumn, with less brought to him, Smith went out by boat: 16 bushels from Kecoughtan, nearly 30 from Warraskoyack, about 10 from the Paspahegh, and several bargeloads from the Chickahominy. Captain Martin went to the Paspahegh twice more, for 8 or 10 bushels each time.
- *For copper and hatchets*, above all, and beads. At Kecoughtan a hatchet or a piece of copper was at first worth only a handful of beans and a little bread, as they could see he was starving.
- *Blue glass beads.* Early in 1608 Newport gave Powhatan twelve great pieces of copper for as much corn as Smith had got elsewhere for one smaller one. Smith then made out that his few blue beads were very rare, and got 200 or 300 bushels for a pound or two of them.
- *Copper lost its worth.* When the first supply came, the sailors were let trade as they liked, and soon what had cost an ounce of copper could not be had for a pound.
- *Swords.* Newport gave Powhatan twenty for twenty turkeys. Smith refused him the same. In the next winter Powhatan asked forty swords for forty baskets of corn.
- *Tribute.* In 1609 Smith proposed terms at the falls by which every house would pay a bushel of corn for an inch square of copper.

**The least that keeps half of Jamestown alive, as tested** (December 2026, a copy of the game, 16 games, up to the first ship): one lumber camp, storehouse and cook fire, two fishing stages, and graveyards as they fill, with no well, field or bunkhouse. With river water up to three quarters more harmful from June to August, sweet from September to April, and three gifts of 30 barrels from the middle of September, 59 of 100 were alive on 10 September and 37 on 2 January. In truth it was 58 and 38 of about 104. A well made it 63 on 2 January. Without the gifts it was 36, but 29 when the ship came instead of 34, and as few as 2 when it was late.

*Built* (December 2026), for Jamestown only: the river as tested; one gift of 30 barrels, for which they set out on 10 September; prices up to twice as high for a colony that is short of food or starving; and copper that buys half as much once the first ship's sailors have traded it, with an adviser's warning from 20 September. As measured with the bare list (16 games): 59 alive on 10 September and 35 on 2 January. With a well as well and nothing more to eat, 54 were alive on 2 January, but the larger colony then starved in four games of the 16 before the ship came: a well saves people who then have to be fed. A governor who builds everything, badly, had about 50 at the New Year.

**Only the game's:** the Paspahegh teaching the English to smoke fish; the sturgeon run is a peak of about six weeks, not the whole summer; fish leave altogether in winter; the days the geese come and go are chosen, as our sources say only "winter"; deer have no season, though winter was the time for them.

## Questions the design leaves open

- **Who the neighbors are in the sandbox.** Jamestown has the real Paspahegh. Random games are to have invented peoples, so that no real ones are shown doing what they never did. Every map has the Paspahegh until there are scenarios (step 9).
- **Final title.** Candidates: *God, Gold, and Glory*, *A True Relation*, *The Next Supply*, *The Starving Time*.

---

# The prototype, and what it taught us

Everything from here on describes the game as it is in the code today, with older ideas for later. "Built" means it is in the code, not that it stays: the table above says what changes. The measurements were taken on the old flat map. Ideas marked "later" that aren't in the design are only ideas.

## Time
Modeled on the first RollerCoaster Tycoon. The calendar runs continuously, with real dates and seasons, while people move at a speed that's fun to watch. The two are deliberately not to scale.
- About 8 seconds per day at normal speed, with pause and fast-forward (3×, 8×).
- You can give any order while paused, including building.
- No day/night cycle. People eat about once a week, because walking isn't to scale: each visit to a kitchen stands for a week's food.
- Winter is played, not skipped.

## Economy
**Labor is the real currency.** 100 people, and never enough hands.
- **Idle people** keep to their bunkhouse, or to a tent if they have no roof, and aren't drawn. There is a tent for every five people without a roof, round the storehouses, evenly, or at the landing place until there is one, so the town has a center that moves as it grows, and the tents say how many still need a bunkhouse. Those in despair still sit where they can be seen. It is true to the place: in January 1608 the survivors were living in soldiers' tents and holes in the ground ([National Park Service](https://www.nps.gov/parkhistory/online_books/hh/2/hh2b2.htm)).
- **Directing settlers:** people are a cost, like timber. The player chooses who works on a building from a roster of everyone in the colony. They do everything it needs, then go back to being idle. Nobody is ordered about step by step.
- **The Build window** works as the design has it: tabs, a picture of each building, and what the chosen one is for and takes. Its Build button is shut, and says why, while the colony can't start one. Pressing it closes the window and shows the grid, to put the building somewhere. Work starts at once with the best people for it. A lumber camp goes straight on to choosing its trees.
- **The window for one building** opens when it is placed, or clicked on. It shows how things are going, and is where the player changes who works there. The clock only waits while they choose. It can be dragged aside, and the map still works behind it.
- **The roster** opens from that window. The first time, the best idle people are already ticked, right skill first, but nobody counts until the player confirms them. Only idle people can be given a job, so nobody is ever taken off one by accident. Busy people are listed below, greyed out, with where they work. They are freed where they work, by unticking them or sending everyone home. A site left with too few people stops, and shows that it needs more.
- **Skills:** carpenters build twice as fast and woodsmen fell trees twice as fast. Skilled people are few (8 and 10 of the first 100), so where they go matters. More specialists later.
- **Buildings are paid for up front (built, an experiment).** Each kind has one price in lumber, the same for the first as for any other: cook fire 10, fishing stage 15, storehouse 40, bunkhouse 45. Lumber camps and wells take none, only people (and axes, for a camp), so there is always a way to get more lumber and the game never has to warn anyone to keep some back. The colony must have all of it before starting, and it is then set aside, so a site never runs out and cooks can't burn it. The ship leaves 45: enough for the storehouse the investors want, but 5 short of a cook fire as well. So the first choice is on the first day: a cook fire first puts the storehouse off by a week or two, and a storehouse first means eating cold food for a while.
- **What can be built grows with what the colony does (built).** Camps, cook fires, the storehouse and bunkhouses from the start; exploring the shore opens up fishing stages; finding the neighbors' town brings them to trade; the first corn bought opens up fields. Branches, not a line: the player picks which to follow first. Later, fishing could lead to drying racks. What is locked stays in sight, saying what it waits for.
- **Set crews (built).** Every building takes a set number of people as well as its lumber: 40 for a storehouse, 12 for a bunkhouse, 6 for a fishing stage, 5 for a lumber camp or a field, 4 for a cook fire. The best idle people are picked, and the player can swap them but not send more or fewer. All must be idle for it to start. If it loses some later, the rest carry on more slowly, and it asks for others when there are idle people to send. Only exploring parties, people moving barrels, and the bigger buildings vary in number. The choice is which buildings to run, not how many to put in each.
  - *The bigger buildings can be started by fewer:* a storehouse by 10 of its 40, and a well, bunkhouse, chapel or outpost by 4. It is the same work, so 40 are about 6 days at a storehouse and 10 about 25. An outpost gets its 24 barrels however few go. When it took all 40 to start, a colony that had fallen below that could never build one again, and ships bring only 5 to 20 people.
  - *As measured:* 11 to 30 people are idle on the fifth day, but 35 to 75 by June, since lumber runs short long before people do. Worth fixing with something that wants many hands and little lumber.
- **Turning buildings (built).** R, or a button, turns what is being placed a quarter of the way round, and the next building starts the same way, so that a row is quick to lay. Only the chapel, bunkhouse, kitchen, storehouse and outpost cover other cells when turned. The rest can be turned for looks, but for fields and fishing stages.
  - *Why not square sites, with yards inside them:* clear, level ground is scarce. Within 25 cells of the landing place at Jamestown there are 216 places for a chapel lying long and 198 turned, but 57 for a square one; 276, 259 and 123 for a bunkhouse. The player makes the yards, by how the buildings are arranged.
- **Yards (built).** Finished buildings look lived in. A path is worn from each door to the nearest older building, along the way people would walk, and firewood, benches, washing, barrels, a chopping block or a drying hide lie by the walls, where there is room. It is only for looks: the simulation knows nothing of it, people walk through it, and it goes when something is built or put down there. A new kind of building gets its things in `THINGS` in `yards_view.gd`.
- **Dismantling (built).** Any finished building but the landing place can be taken down from its window, after a question that says what it gives and costs. It gives back half the lumber, and a field gives back its seed unless corn is growing. This is how a colony moves inland: the first bunkhouses and fields can be given up for better ones.
  - *It takes people and time.* The idle are sent, one for every four loads there will be to carry, and it goes four times as fast as building. They first carry what is inside to the nearest storehouse or the landing place, then take it down, stage by stage backwards, and carry its lumber to the nearest lumber camp or the landing place. The wood in a lumber camp goes too. Nothing is left lying about.
  - *A site that is abandoned* gives back everything, and is cleared the same way.
- **Marking out a site (built).** What is placed is pegged out first, and its window says what is good and bad about the spot before anything is spent. It isn't done for a chapel, graveyard, watch house or outpost, where little depends on the place.
  - A storehouse has to be emptied first. "Move everything out" sends everyone idle, as at the landing place and an outpost, to carry it all to the closest storehouse with room, or else to the landing place, and nothing new is put in meanwhile.
- **Build order, as measured.** In scripted games on three maps, opening with a storehouse, a second camp, fishing or a trading post all held up, and which did best varied (0 to 21 dead by New Year). A storehouse first saves about 10 barrels from spoiling. It only works because the ship leaves enough lumber for it and it takes a big crew; with 30 lumber and 15 people it was the worst opening every time.
- **Building is a commitment.** A storehouse takes about 250 person-days and a bunkhouse about 200, so every building means something else isn't getting done. The cost in people and days is shown before you place it. A half-built storehouse protects nothing.
- **How many people:** each kind of building takes a set range (30–40 for a storehouse, 5–12 for a bunkhouse). More finish sooner. With fewer than the fewest, building stops until there are enough again.
- **A site's people do all of its work:** fetching its timber and building. They are done when it is.
- **More than one storehouse** should be worth having: for the harvest, for shorter walks, and so that one fire or plague of rats can't take everything.
- **Carrying is part of every job.** There are no haulers. Whoever needs something fetches it, and whoever produces something brings it in, so distance costs time in every job.
- **What comes off a ship waits at the landing place** until the player sends people to move it to a storehouse, as a job of its own. Nothing moves it automatically, not even when a storehouse is finished; a message and a sign over the landing place point it out.
- **Lumber camps:** no tree can be felled until there is a camp to bring the timber to. It is a drop zone, not a building: staked-out open ground where logs are stacked, so it takes little more than the walk there to lay out. A lumber mill is a likely later building. A camp takes up to five people. The player chooses them and its first trees before it is built. The same people lay it out, cut those trees and carry the logs to the nearest camp. When the trees run out they wait there, and the camp shows that it needs more. A camp can't take trees marked for another. Each person at a camp needs an axe, even while waiting. Builders fetch timber from the handiest camp. As the forest recedes, a new camp closer to it saves walking.
- **Building:** its people carry over what was set aside, two loads at a time, and work goes as far as the timber delivered allows.
- **Trees last.** One gives nine loads, a load at a time, and takes about 12 days of one person's work, half that for a woodsman.
- **Nothing is built on trees.** Early on the player builds on open ground. To grow past that, they send woodcutters to clear more, for buildings and later for fields, so land is something to plan for and earn. Forest becomes timber, then cleared ground, then fields.
- **Growing the lumber trade:** a camp stays at five people, so producing more means another camp, and a choice of where. Twenty axes allow four full camps, until a ship brings more or some are traded away. A lumber mill, later, is the reward that lets one camp do the work of several.
- **Eating (built).** Cooks fetch provisions and turn them into meals ahead of time. People go to the closest kitchen by themselves when they need to: after about ten days of rest, or five of hard work. They finish what they are carrying first, and go back to work after. If no meals are ready they eat cold food; see below. There was a dinner bell, which called everyone at once, but it stopped the whole colony and left those who missed out hungry for a week.
- **Cold food (built).** With no cook fire, or one whose cooks can't keep up, people eat straight from the barrels at the nearest storehouse or the landing place. Nobody starves beside full stores, but a barrel feeds 5 that way and 7 when cooked. Nobody touches seed corn. The game doesn't warn about it: the days of food in the top bar tell the story, and an adviser should (see below).
- **Rations (built):** full or short, for everyone, once there is a storehouse. Full lets people catch up after going hungry. Short saves a fifth of the food, and can be lived with for about two months. There was a third level, starvation, which now only those who don't work are given. The toolbar says how many days the meals that are ready will last, in red when it is fewer than two.
- **A kitchen close to the work** saves long walks, and one kitchen can't hold meals for everyone (120), so a colony of 100 wants two. As measured with 40 of them at hard work, one fire cooks 2.3 barrels a day of the 3.4 they need, and 14 people in 100 last ate cold; with two nobody does. A third does nothing but save walking. A kitchen (step 8) feeds everyone by itself.
- **Hard work takes food (built).** Building, felling and carrying use twice what resting does, and the building window says what a job will cost. At rest, 100 people get through about 2 barrels a day.
- **Hunger (built).** Two weeks without food (one if working hard) makes someone hungry, and twice that starving. The starving work at half speed, and after about 40 days without food people die, by name.
- **Morale (built).** It takes the place of health, and works like the guests' thoughts in RollerCoaster Tycoon. It is full unless someone has something to complain about, and **everything anyone complains about can be put right**: hunger and rations, cold food (a cook fire), sleeping outside and in the rain (a bunkhouse), a job they hate (another job), a friend who died (hot meals and time), and many dying at once.
- **Good spirits (built).** Being content is no longer the top of it. For anyone with morale of 90 or more, what they are glad of adds up to good spirits, up to 10: a hot meal 3, a roof 2, work they are good at 3, the harvest in 4, explorers home safe 2, a comfort in prayer 3, the Sabbath itself 6, and being rested after it 4. Each point is a point of work speed over 100, and three points off the odds of falling sick. Low morale works the other way: at morale 0 people fall sick half as often again, and those who are sick are 10 points likelier to die of it. "In high spirits" is said of anyone with 5 or more.
- **London and the Sabbath (built).** From the second ship on, the Council orders "Build a church, that God be duly served, and keep the Sabbath", as the Company's instructions and the laws of 1610 did. Like any order, it is weighed in the letter and brings more on the next ship.
- **The dead (built).** Whoever dies at the colony lies where they fell; those who die out exploring are buried by the party. Unburied, they make those within 5 tiles likelier to fall sick (up to two bodies count), grieve everyone within 14 tiles ("The dead lie unburied", eased by a chapel), make food within 4 tiles spoil twice as fast, and if the neighbors see them at the meeting place, they think the colony weaker. A **graveyard** opens after the first death: 3 tiles square, 5 lumber, a crew of 1 to 4 in mourning black, with a linen cloth over their faces, who carry the dead in and come to no harm by it (the cloth is our invention, so that they can be told apart), a third of a day to dig each grave, 36 graves to a yard. It can never be taken down. As the Company wished, it goes inside the fort, out of the neighbors' sight. *As measured* on Jamestown, twelve games: from 66 alive to 55, with the colonies that were already failing now failing completely, as in the Starving Time; the balance tool's governor staffs the graveyard before anything else, and its crew, who can't sicken from the dead, keep at it. On made-up land, one half of the maps came out a little better, and the other worse.
- **The sturgeon run, winter fishing and the smokehouse (built).** While they run, the water boils with splashes at every fishing spot that is known, and sturgeon leap there. Fresh fish and venison are a good of their own, the catch, which goes bad at 15% a day wherever it is stored, but not at the stage or camp. Cooks use it first, and parties never take it with them. From 15 June to 31 July the sturgeon run: stages catch three times as much, and it takes nothing from their spots. From 15 November to 1 March there are no fish. The player hears of the run three weeks ahead, long enough to get stages and a smokehouse up.
  - *The smokehouse:* 20 lumber, 3 people, unlocked by a finished hunter's camp. It leaves the cooks a day's worth, and smokes the rest at three barrels a day and a load of timber for two. It asks for nobody when there is nothing to smoke.
  - *A second one, or a lesson:* most of a smoker's time goes on carrying, so what the neighbors teach doubles the load as well as the pace. In a test of the first 90 days with four stages, always staffed, the food left was 59 barrels with no smokehouse, 107 with one, 137 with one and the lesson, and 163 with two. With two stages, one smokehouse is enough and neither adds anything. It isn't part of the kitchen, as getting ready for the run is the choice, and the lesson doesn't unlock it, as gifts come too late for the first run.
  - *Why the run came with it:* the cooks alone get through what a colony usually catches, so without a glut there was nothing to smoke, and a smokehouse was only a cost.
  - *As measured, on four maps for 330 days:* 57 to 139 barrels smoked, and 26 to 87 fewer gone bad. On one map 75 starved without a smokehouse and one with it; on the others deaths were much the same. The food left at the end is about what it was before there were seasons, as the empty winter costs what the run gives. Four maps are too few to say more.
- **Winter geese (built).** From 1 November to 15 February geese and ducks are on the water, and a hunter's camp goes after them whenever that is quicker than deer. How good a place is depends on how much of the country within 12 tiles is marsh or water: best at 60%, none under 10%. That is shown while the camp is being placed. They can't be thinned out, but camps close together get in each other's way. So a camp by the marsh is worth more in winter, and spares the deer, while one deep in the woods is worth more the rest of the year. After 15 February there are neither geese nor fish until March, which is when the Powhatan went short too.
  - *As measured, on four maps:* a camp put by the water in October brought in 12 to 41 barrels of fowl, where a colony eats about two a day. It helps a winter and doesn't feed one. Jamestown is so wet that almost any camp there does well.
- **Muskets and hunting (built).** Muskets are a third tool, beside axes and fish hooks: 12 come ashore at the start (those for war aren't counted), ships bring a few more, and each hunter fetches one. A **hunter's camp** (8 lumber, 4 hunters, from the start) is a brush lean-to with a fire and a rack for the meat. Deer are counted by squares of the map 10 cells across, up to 6 in a square of woods, none within 10 tiles of a building (a hunter's camp doesn't count), fewer as trees are felled, and fawns come on 1 June. Hunters go out where the deer are thick and the walk is short, within 16 tiles, for a day at a time, and eat at the camp, roasting some of the venison there; a deer is a barrel of venison, which keeps no better than anything else in the open. Left to it, one hunter takes a deer in about 16 days, half what a fisher brings in, for the English were poor hunters; a guide from the neighbors makes it half as good again. The camp's window says how many deer there are about it. *As measured* on Jamestown, twelve games: 53 alive, much as before, with 9 to 16 deer taken in each; the balance tool's governor puts its camp where the window shows most deer.
- **Living off the catch (built).** Fishers and hunters eat at their stage or camp from what they have caught, cooked over a fire there, and walk home to eat only when there is nothing there; they keep a barrel back for it. What they eat there goes as far as a meal from a kitchen, and comes off the catch, so they are not fed for nothing. When a spot is down to two barrels of fish, or there are no deer left within a camp's reach, its people carry in what is there, are sent home with word of it, and the place doesn't ask for anyone until there are eight barrels of fish again, or deer. *As measured* on Jamestown, twelve games: from 53 alive to 67, with hunger deaths from 17 to 5; on made-up land, much as before.
  - **Everyone puts a complaint the same way,** so that seeing "I don't like cold biscuits" again and again tells the player what to do. The people window lists them with how many say each, whatever costs the most morale first. Clicking one shows who.
  - **They only speak up when it matters.** A small complaint counts, but isn't said, so a new one on the list means something. **Good thoughts** are listed after the complaints: a good hot meal, a roof overhead, work they were made for, the harvest, explorers home safe. They are worth nothing in themselves, but show that a fix has worked.
  - **Demeanor** decides how hard each one hits: steady, moody (takes deaths hard), jolly, hardy (doesn't mind the weather), fussy (can't stand cold food) or proud (hates hard labor). About one in five can't stand one kind of work. The worker list says so, and never suggests them for it.
  - **Friends:** everyone has two or three. A death hits them hard, and everyone else only if there are several.
  - **What it does:** sets how fast people work, from 100% down to 60%, but not how fast they walk, which would count twice.  Good news, a harvest or explorers safely back, only cheers people up faster. Below 10 they refuse to work until it is back to 20.
  - Left out on purpose: being worn out by hard work, since it would mean moving crews about by hand.
- **Bunkhouses (built, in place of the cottages there were before).** Mud and stud, like the one dug up in James Fort, which was about 18 by 54 feet. Each sleeps 30 and costs 45 lumber, and can be built from the start. The unhappiest move in first, by themselves. Sickness goes round in one: each night, whoever sleeps beside someone sick may catch it, about once for each who has it when it is full. So one big roof is the cheapest way to shelter people, and the likeliest to spread a sickness. Sleeping outside hardly matters in spring and matters most in midwinter, so autumn is the time to have them done.
- **The chapel (built).** The "pretty chapel" of 1608, as William Strachey called it in 1610: 64 feet by 24 as its postholes were dug up in 2010, so 5 tiles by 2, with broad shuttered windows and two bells at the west end, where its door is ([Historic Jamestowne](https://historicjamestowne.org/archaeology/map-of-discoveries/1608-church/)). Smith's first church, a barn of crotched posts, sedge and earth that burned in January 1608, has no known size. From the start, for 40 lumber. Within 24 tiles of one, grief, mourning and sickness weigh 60% as much, and 35% while the chaplain is free to serve it, which he is when he has no other work. So taking him off to labor costs something. The first hundred bring one chaplain: at Jamestown, Robert Hunt, by name, as history has it. Once a chapel stands, the desk can **keep the Sabbath**: on Sundays nobody works but the cooks, and the fishers and hunters, who are out at their posts living off what they catch. Whoever else is at work puts it down, unless they have something in their hands to take where it is going, and everyone gathers at the chapel. Morale comes back faster that day, and in the week after everyone works faster: half as fast again on the Monday, less by 8 points a day, to a tenth on the Saturday. Only the work itself goes faster, not the walking to it. Working through it, with a chapel standing, is a small grumble on Sundays. The game begins on Friday 1 May 1607, by the Julian calendar England kept. *As measured* on Jamestown, twelve games each, before good spirits and London's order: no chapel 73 alive; a chapel worked through 80; the Sabbath kept, 51 before the boost and 76 with it; kept, with the boost and fishing going on through Sundays, 86. A day without fishing is hard to win back: the stages hold only so much, and the catch has to be carried in. With them: no chapel 66, worked through 65, kept 67, with a quarter fewer dead of sickness and more of hunger. Discipline, when it comes, should tip it further. Once fishers and hunters lived off their catch and kept at it through Sundays: a chapel worked through 56, the Sabbath kept 62 (and no chapel, in another run, 67).
- **Gentlemen (after bunkhouses).** About a third of the first 100. Poor at hard labor, which lowers their morale, but good at leading: a party with one does better at the native town. They have friends in England, so how they are treated reaches the investors.
- **Fishing (built).** Up to four spots within reach of the landing place and four more further along the shore, shown by ripples, and a stage has to stand beside one. Fish breed fastest when a spot is half full, about 1.4 barrels a week, and hardly at all once it is nearly empty. Two people can fish a spot for ever; six fish it out in about three months. The spots within reach give about half of the 15 barrels a week the colony eats, so fish buys time and can't be the answer. The catch goes to the closest storehouse with room, or else to the landing place. In winter the fish should leave.
- **Firewood (built).** A cook fire burns a load of timber for every 14 meals, so eating depends on axes, woodcutters and a forest that keeps moving further away. Cooks fetch it from whatever lumber isn't set aside for building, so spending it all can leave the kitchens cold, and both the Build window and the fire say when that is why. In winter, people should need fires for warmth too.
- **The landing place** is where provisions are kept until they are moved, and fish too when no storehouse has room. Cooks fetch food from there or from a storehouse, nowhere else.
- **Corn fields (built).** A field is a kind of building: 4×4 tiles of open ground, 2–5 people and 1 barrel of seed corn, so that any seed at all is enough to start. The ground is dug into small hills, as the Powhatan taught the English to do, and planted between 1 April and 30 June. It is hoed all summer, ripe after 100 days, and has to be picked before the frost on 1 November kills what is left. The same people do all of it, and are free again once the harvest is in. Marsh right beside a field costs up to 40% of its harvest, and its outline turns yellow there. About 100 barrels is a good harvest; a dry summer gives as little as 40% of that and a wet one 120%. Four people keep the weeds down, and an unhoed field still gives a quarter. The window says what a field is likely to come to with the people there now. **Seed corn is not food:** cooks never touch it and it doesn't spoil. Every harvest leaves next year's seed in the ground. Only when there is nothing else at all can the player have it cooked. Planted too late, it isn't lost: it waits in the ground until spring, and the outline of such a field is yellow. English grain, which failed at Jamestown, is left out: a crop made to fail is no fun.
- **What corn is for.** In scripted games on four maps, colonies without fields had lost between 5 and 83 people by New Year, and more than 60 on three of the maps. With three fields planted the first spring, none had lost more than 16. But the corn runs out in spring, well before a second harvest: a gap for the ship to fill.
- **Feeding itself.** A colony should be able to live without the ships in the end, and a player who knows how real ones managed it should do better. A hundred people eat about 900 to 1,000 barrels a year. Six fields on dark earth give about 550, and fishing, hunting and trade the rest. The first relief ship is what gets them through the first spring; later ones matter for axes, copper, orders and new people.
  - **Saving seed (built).** In scripted games on six maps, keeping double brought in 413 barrels on average in the second year, against 195. So two barrels of every harvest are kept, one to sow the field again and one for another. The player used to be asked, but there was only one good answer. Only corn the colony grew is saved, so that cheap food corn can't be bought and planted. What is bought in the first year still matters: 1 barrel makes 1 field, then 2, then 4; 3 barrels make 3, then 6, which is about enough.
  - **Oysters (later).** In hungry months, send people along the shore to live on oysters. They feed themselves and do nothing else. Jamestown did this. It gives idle people a use.
  - **Lessons from the neighbors (later).** Friendly neighbors teach planting beans and squash among the corn, for better harvests: a lasting reward for friendship.
  - **Private plots (later).** A rule for the desk: people who farm for themselves work harder, but less reaches the common store. Both Virginia and Plymouth grew more once they did it.
- **Provisions and corn (built).** "Provisions" are what the ships bring and what has been smoked, and "food" is the count of everything. "Victuals" is for London's letters. What the neighbors sell or give is corn, the same as what is grown: it keeps as well, but is eaten last, after the provisions, and the lofts of houses are filled with it first.
- **What trade is for, as time goes on.** In the first year it keeps people alive, with seed and food. In the second it is a safety net. After that the trade turns round (with the ship): the neighbors are short of food every spring, and pay for corn with furs and deerskins, which England wants.
- **Later crops:** tobacco, worth a lot to England, which nobody can eat and which wants the same land and hands.
- **Spoilage (built):** food in the open goes bad at about 0.45% a day, twice that in the rain, and faster the more bad barrels there are beside it. A storehouse on dry ground loses about an eighth of that, and one beside marsh up to five times as much as on dry ground (its outline turns yellow there). Timber is stacked in the open at the lumber camps; storehouses hold food and tools. Until there is a harvest to keep, a storehouse saves only about 10 barrels in the first cycle, so it needs another look when balancing.
- **Shelter:** bunkhouses keep people alive. Anyone without a home sleeps rough, so they fall sick more often and recover more slowly. The risk is small in spring and deadly by winter, so bunkhouses are easy to put off and painful to have skipped. Housing everyone takes 4 bunkhouses (800 person-days and 180 loads of timber), more than the colony can spare at first, so the player decides how many to shelter before the cold. A bunkhouse beside marsh is less healthy than one on dry ground. The sick are housed first automatically; the player never assigns beds.
- **Tools (axes and fish hooks built):** axes and hoes come only from England, and limit how many people can work at lumber camps or farm. Later, axes can also be traded to the native neighbors (see "Native Neighbors").
- **Exports (not in the design):** a saw pit turns timber into boards for the investors. That work feeds nobody, but sending too little gets you fired.
- **Tar (later):** a tar kiln burns pine stumps and waste wood slowly under earth to make tar, which England wants for its ships. It gives the player a reason to go back over cut land, and competes with food for the same workers. Period-correct: Jamestown sent trial samples of pitch and tar home in 1608.
- **The people window (built)** lists everyone with their trade, what they are doing, hunger and morale, in the spirit of RollerCoaster Tycoon's guest list. It can be sorted and filtered, shows who has died, and finds anyone on the map.

## Systems

### 1. The Supply Ship Deadline
- **Arrival window, not a date.** e.g. "expected between days 90 and 140." Narrows as news comes in (fishing boat sightings, rumors).
- **Delays with warning signs.** Storms, war with Spain (the 1588 Armada stranded Roanoke), a backer losing interest. Telegraph them ("Letters speak of Spanish fleets massing") so the player can react.
- **Spoilage and pests.** Stores decay; rats can destroy grain (Jamestown, 1609). Storage buildings and guards matter.

- **The first version of the ship (built).** Kept simple on purpose.
  - The first comes between 20 December and 15 February, and the next 95 to 135 days after each one sails, so about three a year. The desk says about when, which narrows every month. People begin to talk of it 60 days before, and a sail is seen the day before it lands.
  - The first brings 400 barrels of food, 10 axes, 40 copper and 20 settlers. Everything lands on the beach. New settlers have to be fed and housed, and work like anyone else.
  - When it arrives, the orders on the desk are checked, each either done or not. The next ship brings from 150 barrels and 5 settlers, for none of them, to 450 barrels and 20 settlers for all four. It also brings a new list: first a storehouse, finding the neighbors, fishing and homes; then homes, a well, four fields and friendship; after that homes, 140 barrels of corn, 100 barrels in store and friendship, every time.
  - *As measured* on eight maps: a colony that follows its orders meets the first ship with 74 to 100 people on seven of them, and mostly under 12 barrels of food left. One that doesn't build houses, dig a well or find the neighbors is wiped out or down to ten. The second spring is the hardest time, with more mouths than fields.
- **To add to it later:**
  - *What the player admits:* for each real trouble, such as deaths, hunger or angry neighbors, tell London or play it down. The truth worries them but brings help. Hiding it keeps them happy, until a settler's letter gives the player away.
  - *What the player asks for:* two things out of food, axes, copper, skilled workers or more settlers.
  - *Sending goods home:* lumber first, as the first ship from Jamestown took, carried to the beach before it sails. Then furs, boards and tar.
  - *What London thinks:* pleased, patient, doubtful or angry, and a new governor if they stay angry for two ships running.
  - *Ships that are late,* with signs of it beforehand.

### 2. The Report to England (on hold)
On hold, and not built (see "Decisions beyond the design"). Kept here as an idea.
- **The letter of instructions (a first one is on the governor's desk, with four orders and no dates; the rest comes with the ship).** The game opens with a letter from the investors, and its orders are the mission's objectives. Each is plain and has a date: "Have a storehouse and 5 barrels of grain by 1 October 1607." The player can read them again at any time and see how each is going. Meeting them pleases the investors when the ship comes; missing them costs support and cargo. They pull against survival: a storehouse first is poor for food but good for favor.
  - Modeled on the real instructions of 1606: build the storehouse before any private house, plant and fortify, explore, trade for corn early, avoid thick woods and wet ground, send a full report, and let nobody write anything discouraging.
  - Later letters, after each report, set new orders: sturgeon, tar, iron, boards. Some should be worth refusing, such as the order of 1609 to take Powhatan prisoner or make him pay tribute.
- **How England judges the colony (with the ship).** Borrowed from the park rating in RollerCoaster Tycoon. Some things count twice: a death hurts morale at once, and hurts again when the investors read of it; so do hunger and people left without homes. And there is some forgiveness: a new colony is expected to lose a few people, and only past that do the investors turn on the player.
- **Player authors the report.** The game shows the true state; the player chooses what to highlight, downplay and request.
- **Lying as a resource.** Exaggerating gold samples or harvests brings more investment and colonists, but raises expectations. New arrivals, inspectors or sailors can expose you. Tracked by a **Credibility** stat.
- **Multiple backers with different wants:**
  - *Investors* — sellable goods: sassafras, furs, timber, ore, later tobacco.
  - *The Crown* — forts, claims, exploration, pressure on Spain.
  - *The Church* — chapels, observance, converts.
  - *Your patron* — reputation; don't embarrass them at court.
- **You don't control the cargo.** You send a request list; England sends what it thinks you need. That may include gentlemen who won't work, glassblowers, odd orders (Jamestown's 1608 supply brought glassmakers and a crown for Powhatan), or a new leader to replace you.

### 3. Colonists as People
- **Social class.**
  - Gentlemen: authority and legitimacy, little labor.
  - Laborers / artisans: do the work, little say.
  - Soldiers: defense, eat a lot.
  - Specialists (surgeon, smith, metallurgist, interpreter): irreplaceable.
- **Traits and relationships.** Hard worker, sickly, troublemaker, devout, skilled hunter. Small factions form around grievances.
- **Site-based sickness.** Brackish water and swampy ground cause steady deaths (Jamestown). Nothing pulls the player inland yet, so everything gets built on the beach. History went the other way: a landing first, then a real town somewhere better (Jamestown, then Henricus upriver in 1611). The coast keeps the landing place and the fish, so the choice is one crowded town on the shore, or a healthy one inland with a fishing outpost.
  - **Wells and fresh water (built).** Every barrel cooked needs water, and cooks fetch it by themselves. The shore is poor in spring, foul in June and September, and unbearable in July and August. The worse it gets, the further cooks will walk to a well. Without one they use the shore: water never stops a fire. Anyone eating cold food drinks from a well close by, or from the shore.
    - Digging takes 10 people about 4 days and no lumber, and can't be done on the beach or in a marsh.
    - *Ordinary ground* (yellow outline) gives sweet water, except in July and August, when it goes foul.
    - *Green hollows* (green outline) are sweet all year. There are about six on each map, drawn as lush ground with ferns and rushes, the first 16 to 24 tiles from the landing place.
  - **Sickness (built).** Bad water adds up with each meal and wears off slowly, so people complain of the taste from about 10 June and fall sick from about the middle of July. The sick get little done for 10 to 20 days, and some die. Hunger and having no home make both likelier. Those who get better go back to their place if it is still open.
  - *As measured, before bad water was made worse (see "Harder winters and summers")*, in scripted games on three maps to 1 October: without a well 11 to 23 died of sickness; with an ordinary well 0 to 4; with one in a hollow 0 or 1. A hollow's well far from the kitchen means more cold meals, and on a map short of food that can starve people.
  - **Far crews (built).** Crews at fishing stages, hunter's camps and outposts carry water from the best well there is, as a well by each stage made no sense. Whoever works more than 15 cells from their bed sleeps in a tent by their work, and catches sickness only from their own crew. Before, someone far down the shore could infect a bunkhouse they never went near. A chosen well shows a drop over whatever it serves.
    - *As measured,* dead by 1 October, before and after: 20 and 4 with a well in a hollow at once (eight maps), 34 and 34 with an ordinary well, dug late, and 48 and 50 with none (four maps each). So nothing changes until there is a good well, and then nearly everyone lives through the summer. By the end of March it is 57 and 45, as hunger takes some of those it saved.
    - *Water that goes stale on the way,* a grade worse than in the well, was tried and left out (9 dead by 1 October with a well in a hollow). It would be a hidden rule only there to make things harder. Crews drink the town's water, good or bad.
    - *Tents are cold (built).* From October to March far crews are as badly off as anyone with no roof, so they have to be brought in, or have a bunkhouse or house built near them. *As measured* on the same eight maps: 47 dead by the end of March and not 45, and 24 fallen sick of the cold and not 17.
  - Left out on purpose: a thirst meter, doctors and medicine, and a limit on how many a well serves.
  - **A marshy shore (built).** A thin beach, then a band of marsh 3 to 6 tiles deep with dry ways through it, then firm ground. One dry way is always close to the landing place. Anything but a well can be built on marsh, with a yellow outline where it matters: homes there make people sick more often, food in a storehouse spoils faster, and corn does badly. People move off it by themselves when there is a bed on firm ground.
    - *As measured* to New Year, ten maps: homes in the marsh meant 45 fell sick and 7 died of it, against 22 and 5 with homes on firm ground.
    - *What it doesn't do:* pull the whole town inland. Moving kitchens and stores well inland in the first year halved the fish brought in, since every meal and load meant a long walk, and colonies that did it often starved. All the food comes from the shore until there is corn. So work belongs by the sea and homes behind it, until something inland feeds people.
  - **A log road over the marsh (later):** a big job for idle people, with an obvious reward.
  - **Dark earth (the pull, built).** About four patches on each map, under big oaks that grow nowhere else, the first 10 to 20 tiles from the landing place and near a green hollow, so that every map has a good place for a town. A field gives about 90 barrels on dark earth (green outline), 50 on ordinary ground and 28 on marsh (both yellow), and something between where it is mixed. Each patch has one open clearing, someone's old cornfield, big enough for a field in the first year. The rest has to be cleared by a lumber camp first.
    - *As measured:* about even with ordinary ground in the first year. With more seed and land cleared by the second spring, the two scripted games that used it properly brought in 574 and 631 barrels, against 448 and 403.
    - Seed is the limit in the second year: there is copper for only three or four barrels until a ship brings more.
    - *For the ship:* the colonies in these games needed about 700 barrels brought in between New Year and the second harvest.
  - *Later:* soil that wears out after a few harvests, and neighbors who object to being crowded.
  - **Exposure (later):** bunkhouses by the sea get the winter wind ("I hate this wind"), and later Spanish ships.
  - **A river (much later)** would be the most authentic, with deep water at the door far from the sea, but means reworking the map.

### 4. Laws and Policies (toggles with costs)
Only rations are built. The design's "Rules from the Desk" replaces this list.
- **Rations:** full or short — food vs. morale and hunger.
- **Common store vs. private plots:** productivity vs. equal feeding and cohesion.
- **Discipline:** lenient vs. martial law (modeled on Jamestown's 1610 code) — order and output vs. resentment and desertion.
- **"He that will not work shall not eat":** forces gentlemen to labor; costs their support.

### 5. Leader Authority
Not built, and not in the design, which has one reputation with the Company and the Crown. Only ideas.
- **Legitimacy stat.** Falls with deaths, unpopular rulings and broken promises. Low enough and the council deposes you (Jamestown's first president lasted months).
- **Your time is a resource.** Lead an expedition, negotiate with neighbors, or stay to keep order — one at a time. Things go wrong when you're away.
- **Councillors with agendas.** They advise, plot or quietly do good work. One may report to a rival backer.
- **Title progression** (doubles as reputation):
  - *President of the Council* — elected by the council, can be voted out.
  - *Governor* — earned with good reports.
  - *Lord Governor* — more authority, fewer checks.
  - Bad reports can bring a replacement governor on the next ship.
  - Other period roles for NPCs: Marshal (discipline), Captain (military / expeditions), General (fleet commander), Assistants (council).

### 6. Native Neighbors
Each neighboring people has its own leader, needs and seasonal food stores — not a single hostility meter. They are actors with their own goals, not a threat to be managed.
- **Trade depends on their surplus.** In drought they have no corn to spare at any price. (Tree-ring records show severe droughts during both Roanoke and early Jamestown.)
- **Visits (built).** The seed says when to plant it. It is dear in planting season and cheap for the rest of the year, for anyone who can wait. When visitors arrive the game stops and a trade window covers everything, so a visit can't be missed: it shows who has come, what they have brought and what they want, and the player strikes one bargain or sends them home. Either way they then leave. Copper is finite until a ship brings more, and every axe traded is one less person who can work at a lumber camp.
- **They are people, not a shop (built).** One named person leads the traders and comes back each time. They want copper more on some visits and axes on others; the more they have had of either lately, the less it buys. Corn is dear in spring and cheap after their harvest, which depends on the summer's rain. They remember being traded with, given gifts or turned away, and it changes what they bring, what they ask, and whether they come at all.
- **The Paspahegh (built).** The neighbors are the people whose land Jamestown was built on. What the game says of them keeps to what is known:
  - Wowinchopunck was their weroance (leader) in 1607, and Ocanindge the orator who spoke for him in 1609. Namontack, whose name the prototype used, was Powhatan's envoy and not theirs.
  - Guests were seated in silence, offered a pipe and perhaps fed before anyone spoke of business. In May 1607 they brought the English a deer. Weirs fed families every day in the warm months, and the English found them hard to build.
  - In August 1610 the English attacked and burned their town and killed the weroance's wife and children. He was killed the next winter, and those who were left went away. The Neighbors page says so.
  - Sources: [Encyclopedia Virginia on the war](https://encyclopediavirginia.org/entries/first-anglo-powhatan-war-1609-1614/), [on manners](https://encyclopediavirginia.org/entries/manners-and-politeness-in-early-virginia-indian-society/) and [on fishing](https://encyclopediavirginia.org/entries/fishing-and-shellfishing-by-early-virginia-indians/), and [Wikipedia on the Paspahegh](https://en.wikipedia.org/wiki/Paspahegh).
  - A story that two captives taught the English to plant corn couldn't be confirmed, so it is left out.
  - Descendants of the Powhatan peoples live in Virginia today. Before release, ask them to look at how the Paspahegh are shown.
- **Powhatan, above them all (asked for, to build later).** The Paspahegh were one of 28 to 32 peoples, some 15,000 people, who paid tribute to Wahunsonacock, called Powhatan, the paramount chief (mamanatowick) of Tsenacomoco. The game never says so. He is not a second shop, but a power above the neighbors, with reasons of his own: the English were taking land and corn, in a drought. The third year needs him, as by then a player may have solved food.
  1. *Hints:* the Paspahegh speak of a greater chief whom they answer to.
  2. *The summons, in the first winter:* he asks the governor to Werowocomoco, on the York River, a long trip. He offers corn and protection if the English will live as one of his peoples. London wants the opposite: in 1609 it ordered that he be taken or made to pay tribute.
  3. *What he makes of the governor:* his own opinion, from how the Paspahegh are treated, how much land is taken, and whether he gets the copper and weapons he asks for. Nobody can please both him and London for long.
  4. *The last winter:* if he has turned against the colony, trade stops, and hunting, felling and outposts are dangerous. If not, his corn can carry it through.
  - *To begin with:* 1 and 2, as the last winter only works if the player knows him by then.
  - *In the code:* there is one `Neighbors` and one town on the map, so both would have to become lists. Going by river suits it, as that is how the English went.
  - *What is known:* in December 1607 his people took John Smith to Werowocomoco and offered him a weroance's title. Gifts of food kept the colony alive for its first two years. In the winter of 1608 he offered a shipload of corn for guns, swords, copper and a house; it went badly, and in 1609 he moved to Orapax, farther off. In November 1609 he cut off trade and the woods, and by spring about 160 colonists were dead, three in four. He took in colonists who deserted. Sources: Encyclopedia Virginia on [Powhatan](https://encyclopediavirginia.org/entries/powhatan-d-1618/), [Tsenacomoco](https://encyclopediavirginia.org/entries/tsenacomoco-powhatan-paramount-chiefdom/) and [the war](https://encyclopediavirginia.org/entries/first-anglo-powhatan-war-1609-1614/).
  - **Three events that lead up to him (ideas, asked for in December 2026, not built).** They are real, fall in the quiet stretch after the peace of June 1607, and each gives the player something to decide. How they play is a proposal, and every number is still to be set. Real people, so keep to what is known of them.
    - *The capture, December 1607.* A party that has gone up the Chickahominy for corn doesn't come back, and word comes that its leader is held. The governor can pay for him, wait, or march. It could take the place of the summons above, as the way the colony first meets Powhatan. Today nobody is harmed on a trip (`EXPLORING_RISK`), and the Chickahominy can't be reached until the first ship from England has come, so both would have to give.
      - *History:* Smith was taken by Opechancanough and, he says, 200 men. He was told that the rest of his company there were dead. He was led from town to town, and came before Powhatan about the New Year: on 29 December ([Historic Jamestowne](https://historicjamestowne.org/history/jamestown-timeline/)), or about 5 January by the editor's note to [*A True Relation*](https://encyclopediavirginia.org/primary-documents/a-true-relation-of-such-occurrences-and-accidents-of-note-as-hath-hapned-at-virginia-since-the-first-planting-of-that-collony-by-john-smith-1608/). He was home in early January, to be blamed for the deaths. That Pocahontas saved him is his own later story, and most historians doubt it ([Historic Jamestowne](https://historicjamestowne.org/history/jamestown-timeline/)). The game shouldn't tell it as fact.
    - *The exchange, February 1608.* Powhatan offers one of his people for one of the settlers, a boy. Whoever goes is gone from the colony, and learns the language: better prices, and word before a raid. But the one who comes sees how many are sick and how little is in store, and Powhatan hears of it. Refusing costs some of his regard. If things go badly, the boy is in danger. This is what "Interpreters", below, would start from.
      - *History:* Newport left Thomas Savage with Powhatan and took Namontack, who sailed to England with him on 10 April. Smith thought that he was sent "to know our strength". That spring Savage was sent back, suspecting a plot from their secret talks, and Powhatan asked again and again to have him or another boy ([*A True Relation*](https://encyclopediavirginia.org/primary-documents/a-true-relation-of-such-occurrences-and-accidents-of-note-as-hath-hapned-at-virginia-since-the-first-planting-of-that-collony-by-john-smith-1608/)).
    - *The thefts, spring 1608.* Tools go missing from the colony, axes first. The governor can let it pass, trade for them back, or seize some of the thieves. With prisoners, their people seize settlers found in the woods, and then Powhatan sends his daughter to ask for them. Letting them go wins his regard, and keeping them brings a raid. The window and the answers of a demand (`patience.gd`) would suit it, and it needs spare axes in the game to be worth stealing.
      - *History:* tools were taken almost daily, and a man with two stolen swords was put in irons. The English seized a number of men, and two Englishmen were seized in return. The English burned towns that night, and the two were set free. They frightened the prisoners with the rack and muskets to make them talk. In May Powhatan sent Pocahontas, "a child of tenne years old", with his messenger Rawhunt, a deer and bread, and the prisoners were let go to her ([*A True Relation*](https://encyclopediavirginia.org/primary-documents/a-true-relation-of-such-occurrences-and-accidents-of-note-as-hath-hapned-at-virginia-since-the-first-planting-of-that-collony-by-john-smith-1608/)). All of this is Smith's side of it: the English were on their land, and Smith had refused Powhatan swords.
    - *In what order:* the thefts first, as they need the least that is new. The capture and the exchange go with Powhatan himself.
  - The descendants who are asked about the Paspahegh should be asked about him too.
- **Interpreters as key characters.** Figures like Manteo, or exchanged boys at Jamestown, unlock diplomacy; losing one shuts it down.
- **Long memory.** Coercion works short term and poisons relations for years. A choice like Lane's preemptive attack on Wingina should echo for the rest of the game.
- **Diplomatic actions:** gifts, envoys, exchanging people to learn languages, alliances against a rival people.

### 7. The Spanish Threat
Not built, and not in the design. Only ideas.
- **Spanish Attention meter.** Rises with privateering, visible coastal forts, and boastful reports. High attention brings a ship looking for you.
- **Fight or hide.** Lookouts at the inlet, fortifications, relocating inland, dousing fires and going quiet.
- **Privateering** as high risk / high reward. A captured prize thrills investors and draws Spain.

### 8. Exploration
- **Exploring parties (built).** Nothing is known at first but the landing place and the smoke. It needs no lumber or axes, so it is work for idle people from the first day, as the orders of 1606 had it. The game stops for their report when they are back. See step 5 of the roadmap for how journeys work.
- **Quests (built).** The Explore window lists what can be seen from the landing place, as the governor sees it: "A column of smoke", "Along the coast". Each is a card with its cost, its gain and one button. There is no calling them back.
- **Advice for everything (built, and will grow).** A page of the governor's desk for general advice and tips, from the same two men, at most three things at once and the worst first: Captain Hale on people, danger and neighbors, and Ned Pascoe on ships, fish and weather. Others could join them, such as someone who knows farming, or cooking: the first thing for a cook to say is that people are eating cold food, and that a cook fire, more cooks or more firewood would make it go further.
- **What happened comes out in the report:** what was found, who was lost, and what can be done now.
- **The shore, north and south (5 days each).** Finds fishing spots on that side.
- **Inland, toward the smoke (8 days).** Finds the neighbors' town. The smoke is always in sight, so luck can't cost the player the corn season.
- **How many to send (built; to become a choice of three parties).** Each quest wants something different. The coast wants numbers: about one fishing spot for every 6 people, the nearest first, so 10 find one or two and 30 find them all; a party can go back for the rest. The town wants judgment: 16 to 25 are respected, fewer aren't taken seriously and may be attacked, and more look like an attack. A party in trouble can lose a third of its people. Going to neighbors who hate the colony is dangerous however many go.
- **Later:** the hills, for ore and sassafras, once there are investors to please; a wreck to salvage; a passage to the Pacific; a boat landing for longer trips. Event cards: great finds, disasters, or nobody comes back.

### 9. Weather
- **Rain (done).** It rains about one day in six, for one to three days, after a day's warning. Players never need to react: builders go on at half speed.
- **Bad weather slows building.** In the rain it goes at half speed, and people eat as much as for a full day's work. It used to stop altogether, which only meant waiting. Felling and carrying go on as usual. Snow does the same. A storm, later, may still stop it. (Rain and frost cost Plymouth's builders many working days in the winter of 1620–21.)
- **Rain should cut both ways (with food and sickness).** It spoils food left on the beach faster and makes people without homes ill, but crops need it, so a dry spell is a worry too.
- **Snow and hard frosts (built).** See "Winter fuel" in the notes from playing Survival. When the frosts come is worked out from the seed, so nothing about them is saved but the snow that lies.
- **Later:** storms, and more rain in some seasons than others.

## Interface

As built. The design keeps this layout, with goals added to the bottom bar and copper and colonists to the top one.

Laid out like RollerCoaster Tycoon: two slim bars, and everything else in windows that the player opens, so the map stays clear.

- **Top bar:** speed buttons; a button for each window (Build, People, Stores, Explore, Desk); three numbers that are always in sight (lumber, days of food, idle people); then the small map, the menu and, in debug builds, Dev.
- **Bottom bar,** short: the colony's mood on the left, messages and what is under the mouse in the middle, the date and weather on the right.
- **Windows:**
  - *Build:* every kind of building with a picture on the left and what it is for and costs on the right. What is locked is greyed out and says why. Picking one closes the window and puts its outline under the mouse. Right-click cancels.
  - *People:* everyone, their thoughts, how they are and where they work, and a **Jobs** tab: every place with work, how it is going and what it needs. It takes over from the list on the left of the map. The People button shows in red how many places need something.
  - *Stores:* two tabs. Goods (lumber, food, corn, seed, axes, copper) and Buildings. Clicking a building goes to it.
  - *Explore:* three tabs. Expeditions, Neighbors (how they feel, visits, prices), and Reports and rumors.
  - *Governor's desk:* the letter of orders from England, rations and other rules, and advice from Captain Hale and Ned Pascoe.
  - *Menu:* save, load, start again. The sim can be saved already; the game has no way to do it yet.
- **The clock stops only when the player is committing to something:** placing a building, choosing people, trading, or reading a report. Otherwise it runs on while windows are open.

**Building it, in three steps:**
1. **(Done.)** The two bars and the Build window. News still pops up just above the bottom bar, since it can run to several lines.
2. **(Done.)** Stores, and the Jobs tab. People opens on Jobs when a place needs something.
3. **(Done.)** The desk, the tabs in Explore, and saving. There is one saved game, and an autosave at the start of each month. The orders have no dates, and nothing hangs on them, until there is a ship. Rumors have nothing in them yet, so that tab is only Reports.

## Technical Direction
- **Engine:** Godot 4.8, GDScript, Mobile renderer. Chosen for agent-friendliness: text scene files, headless CLI for tests, and shared conventions with other Godot projects.
- **View:** 3D, with a fixed, angled orthographic `Camera3D` that pans, zooms in steps and turns by quarter turns.
- **Simulation separate from presentation:** the colony sim is plain, deterministic, seeded data advanced by fixed ticks and changed only by player commands. Scenes only read it and draw it. This allows headless tests, automated balance runs across many seeds, and simple save/load.
- **Square logical grid** in the sim, with a whole-number height for each cell. Only the view turns cells into places in the 3D world. Pathfinding with `AStarGrid2D`, if it can be made to respect slopes and cliffs, and otherwise `AStar2D`.
- See **CLAUDE.md** for coding rules and project layout.

## Art Direction
- **Inspired by Age of Empires II:** a detailed, naturalistic look seen from a fixed angle, now with 3D models lit and shaded to feel like it, rather than pixel art.
- Rich, naturalistic terrain (grass, forest, shoreline, marsh); small units with readable silhouettes and class visible at a glance; buildings that grow in detail as the colony develops.
- UI styled like period documents: parchment, wood and iron, with sans-serif lettering. What London writes looks like a letter.
- All art original; the style is the inspiration, not the assets.
- Likely pipeline: Blender models brought in as glTF, with one skeleton and one set of animations shared by everyone. Clothes and tools are swapped on it. Placeholder shapes until then.
- **The ground changes with the seasons (built, but for blossom, corn and murky shallows),** so that the time of year is plain without reading the date, and winter can be seen coming:
  - *Spring:* fresh green, with blossom and bare earth where fields are dug.
  - *Summer:* deep green, going dry and yellow in a drought. The shallows look murkier as the water gets worse.
  - *Autumn:* the broadleaf trees and oaks turn and drop their leaves, the pines stay green, and corn stands gold.
  - *Winter:* dull brown grass, bare branches, frost, and snow on the ground and roofs at times.
  - Green hollows, dark earth and marsh must still be easy to tell apart in every season. Snow lies thinner on them for that reason.
