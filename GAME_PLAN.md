# Venture Lord — Game Plan

**The design is [docs/game-mechanics-and-overview.md](docs/game-mechanics-and-overview.md).** It says what the game is. This file says how we get there from the prototype: what was decided beyond the design, what comes next, and what the prototype does and taught us. Where the two disagree, the design wins, except for what is listed under "Decisions beyond the design".

**Fun comes first.** Anything accurate but tedious gets cut. Every choice should cost something, and some should come back months later.

## Decisions beyond the design

- **How often the neighbors come is set by feel, not history.** They came every couple of weeks at first, which felt too often to a player for whom a month is four minutes. In fact it was more often still at its height: in the winter of 1608, Smith wrote, Powhatan sent presents once or twice a week, and Pocahontas brought food every four or five days (*A True Relation* and *The Generall Historie*). By that autumn many towns had little to sell, or hid. Each visit now brings about twice as much, and parties can go to the town in between.
- **A year is about 49 minutes at normal speed,** at 8 seconds a day. In RollerCoaster Tycoon a day is about 12.8 seconds, but its year is only March to October, so it lasts about as long.
- **Refactor, don't restart.** The simulation is kept and changed a system at a time. The tests pass after every step.
- **3D with a fixed, angled camera** instead of 2D sprites, so that it still looks isometric. It makes elevation, turning the map, animation and fog easier. The 3D test scene (step 2 below) bore this out on looks, speed and clicking.
- **The report to England is on hold.** The idea was that the player chooses what to tell London, what to hide and what to ask for, and the next evaluation answers it. The evaluation works without it, as in the design, and judges things as they are. See "The Report to England" below for the idea, if it is wanted after all.
- **The Mobile renderer,** not Compatibility, which was about 15 times slower at animating people. The price is that the game can't run in a web browser.
- **Lumber camps stay.** The design doesn't say how woodcutting is organized. A camp is where woodcutters are sent and where logs are stacked.
- **Ships come within a window, not on a date.** Waiting for one is part of the tension.
- **Rations are on or off for now,** as in the design. The prototype's three levels go when the desk's rules are built.
- **100 colonists at the start.** To be tuned later toward the numbers history gives.
- **Normal speed should feel real.** How long a day takes, and so how long three years take (about two and a half hours at today's 8 seconds a day), is to be settled by playing.

## From the prototype to the design

| | The prototype | The design |
|---|---|---|
| Goal | Three years, with enough reputation left at the end (done) | The same |
| Judgment | A reputation, a written evaluation with each ship, warnings, and being recalled (done). The orders are still the prototype's | The same, with the design's own objectives for each ship |
| Exploring | Real journeys that lift the fog as they go, with food packed by the player and a choice of three prepared parties (done) | The same |
| Trade | No post. Visits begin once the smoke has been reached, with gifts to choose from, and parties can go to trade (done) | The same |
| Fishing stages | Locked until explorers find fish. Need fish hooks (done) | Open from the start, but still beside a fishing hole. Need fish hooks |
| Housing | Bunkhouses from the start, as the design has | Family houses after women arrive |
| Kitchens | Cook fires | Cook fires, then kitchens near a well, with bakers |
| Food | Barrels that are fresh or bad, and rot away in the end (done) | Barrels that are fine, contaminated or spoiled |
| Tools | Axes and fish hooks, kept in a store and fetched before work (done). No guns yet | Axes, guns and fish hooks kept in a store and fetched before work |
| Discipline | None | Theft, desertion, the watch house, and rules from the desk |
| The dead | Bodies that lie where people fall until a graveyard crew buries them, as the design has it | |
| Health | Hunger, bad water and sickness | The same, shown for each person, with disease that varies by month |
| Rations | Full, short or starvation | On or off, once there is a storehouse |
| Starting a game | The Jamestown scenario, on land that is the same every time (a first version). Random land only with a flag | Historical scenarios, and a playground with random conditions |

## Roadmap

1. **Split `colony.gd` by system (done).** It was 3,300 lines and is now the state, the clock, the commands and saving, with a file for each system beside it. Ten recorded games of 500 days played out exactly the same before and after.
2. **The 3D test scene (done).** It has served its purpose and is gone. See "What the 3D test showed" below.
3. **The new ground.**
   - *In the simulation (done).* The map is 160×160, up from 96×96. Hills rise inland to 9 steps, kept for the corners of cells. Each step of slope slows walking by half as much again. Buildings and fields need level ground. A bluff, 3 steps or more in one cell, can't be climbed, but none cuts off any land. Marshes, hollows and dark earth lie level, and the coast is low.
   - *As measured* on 24 maps: hills take away about a fifth of the places for a building near the landing place, and a third of those for a field. The start is no more cramped than it was.
   - *The sea on any side (done).* A map is made from a `Place`, which says which sides the sea is on: one for a coast, two for a cape, three for a peninsula, four for an island. Scenarios and the sandbox will each be a `Place`, with more in it.
   - *The 3D view (done).* The whole game is drawn in 3D, and the 2D drawing is gone. The map turns with Q and E, or the arrows on the small map, which turns too. Trees in front of buildings fade. Exploring moved from E to X.
   - *As measured* on an M2 Pro at 3456×1924: 4 to 15 ms a frame with 100 people, and 12 to 17 with 500.
   - *Fog of war (done).* What nobody has seen lies under mist, and can't be built on or cut. What has been seen stays, but is dimmed when nobody is near. People see 7 cells, and one more for each 2 steps up a hill. At the start they know the country for 19 tiles round the landing place, which is further than they can see from it, and the water they came by. Behind the landing place there is always some level, open ground to begin building on, and at least 60 trees within 20 tiles. Explorers show the way they went when they are back, and the neighbors can only be seen coming once they are near someone. It costs about 1 ms a frame.
   - *Later, perhaps:* people could dig ground level. It is something that wants many hands and little lumber.
4. **Food and tools (done, but for guns).**
   - *Food* goes from fresh to bad, and then rots away. Bad food turns the barrels beside it faster, and makes people ill: less if it is cooked. People and cooks take fresh food first. A rule at the desk says whether to keep it or throw it out. The days of food in the top bar count only what is fresh.
   - *Rot spreads fast,* so that the rule is a real choice, and more so on the beach or beside marsh. From 190 barrels on the beach, throwing bad ones out left 158 good ones after 40 days, and keeping them 116. With plenty in store it is best to throw them out. With little left it is best to keep them: with 20 good barrels and 15 bad, people lived 3.5 days longer, which may be enough for a ship. On dry ground so little goes bad that it hardly matters.
   - *Tools* lie at the landing place or in a storehouse. People sent to a lumber camp fetch an axe first, and people sent to a fishing stage a set of hooks, and take them back when they are done. Someone who falls sick or dies drops theirs where they are. Only tools nobody needs can be traded away. Hooks come with the first settlers (24 sets) and on every ship.
   - *Guns* wait for the hunter's camp and the watch house, since nobody would use one yet.
   - *Barrels stacked outside* a storehouse show whether it is up to a third full, two thirds, or more.
   - *The inventory.* A storehouse has 200 slots, and each barrel or tool takes one, seed corn included. Clicking it shows a grid with a picture of each thing inside, in the style of Resident Evil 4, as the design asks. It is only a display: the player arranges nothing. It is sorted by itself, tools first and then barrels, with bad barrels last, in green. The landing place shows the same grid, with no limit, since ships have to unload somewhere. People move everything off the beach: food first, then seed corn, tools and last of all the barrels that have gone bad, so those are what is left if there isn't room. The first goods ashore are 234 things, so one storehouse doesn't hold them all until some have been eaten.
   - *Nothing can be walled in.* A building can't be placed where nobody could reach it, or where it would cut another off. Before, a cook fire with no way in could stop the game.
   - *As measured* with `tools/balance.gd` on 21 maps over 230 days: people lived 138 days on average before this step, and 140 after it, with spoiling slowed by a third and 190 barrels at the start instead of 180. Fewer were alive at the end, 7 of a hundred against 14. Before those two changes it was 131 days. Once rot was made to spread, with less food going bad to begin with, it was still 140 days for a governor who always keeps bad food, and 146 for one who always throws it out.
   - *Not to be trusted too far:* the tool's governor plays badly, and loses most colonies under the old rules and the new. It did so on the flat map too, so the hills are not to blame. It compares versions. It doesn't say how hard the game is for a person.
5. **Expeditions and trade.**
   - *Real journeys (done).* A party gathers, walks to where it is going and home by the same way, and is on the map all the while, under a banner. It shows the country as it goes, stops for a meal round a fire about every five days, and turns back when what is left will only just get it home. There are four ways to go: to the smoke, along the shore either way, and overland.
   - *Three prepared parties:* 6 scouts, a party of 18 or a company of 30. More are safer, see further and eat more. The sim picks who goes: the idle, the fittest first, with those who have a skill kept at home. The player only chooses which, and how many barrels. An adviser can judge how far off the smoke is, but not what lies along the shore or inland.
   - *The neighbors' town (done)* is a real place, 38 to 50 tiles from the landing place, with houses, and smoke that rises above the mist. Its people go about between the houses and the fire, for show only. Nobody else can build near it. Traders walk from there and back.
   - *As measured:* the town is 3 to 5 days' walk, so 18 people need 6 to 9 barrels and are gone 8 to 13 days. People cover about 12 tiles a day on a beach and half that in woods. Over 21 maps the balance hasn't moved.
   - *The first meeting (done).* When a party first reaches the town, the game stops, the camera goes there, and a window says who the Paspahegh are, what they made of the size of the party, how they feel, and what is possible now. The camera then goes back to where it was. It comes up once for each people.
   - *A farther people (an idea for later).* The Paspahegh are close on purpose: their town was about 6 miles from the fort, and near neighbors in the game too. The long and risky journey could be to a second town much farther off. For Jamestown that would be Werowocomoco, where Powhatan lived until 1609, the paramount chief to whom the Paspahegh and some 30 other peoples paid tribute. It would want its own smoke, first meeting, regard and gifts, and what one people thinks could reach the other. The code has one `Neighbors` and one town on the map, so both would have to become lists. It would go well with rivers, since going by boat is how the English got there.
   - *Trade without a post (done).* Once a party has been to their town, the neighbors come every 40 to 60 days, which is 5 to 8 minutes at normal speed, to the storehouse closest to it, or to the landing place before there is one. What is bought or given goes straight in.
   - *Gifts (done).* If they think at least fairly well of the colony, every visit begins with a choice of three. Four teach something for good: girdling (fields can be dug among trees, whose wood is lost), weirs (half as much fish again, and more left to breed), beans among the corn (a fifth more, for less hoeing), and a guide (far less danger inland). The others are a deer, corn, seed corn, or being told where the good land is: the two closest patches of dark earth and the two closest springs that nobody has seen are shown on the map, with a sign over each until someone gets there. That last is always among those offered on their first visit. Taking one and giving nothing back costs more than turning them away. Hunting is to come with the hunter's camp.
   - *Trading expeditions (done).* A party can take copper and axes to their town, where there is more to be had, and carry home what it buys. A gift taken there counts double, and it is the only way to mend things once they won't trade.
   - *As measured* on 21 maps: 157 days lived against 146, and 29 alive at the end against 11. About half of that is from not having to build a post, and half from gifts.
   - *A river (done).* Most maps have one, from the shore up into the country: wide and salt at the mouth, narrow and fresh above the reach of the tide, about 36 tiles up. It lies at the height of the sea all the way, so the hills come down to it. People can wade it only at fords, the first of them 20 to 27 tiles up, so no land is cut off. An island may have no room for one. The neighbors' town is always on the near side.
   - *What it is for:* fresh river water is as good as a sweet well for most of the year, and poor at worst, for kitchens within 24 tiles. There are up to four fishing spots in it. A fifth expedition, up the river, finds all of that and the fords.
   - *As measured* on 42 maps: 147 days lived against 153, and 18 alive at the end against 21. That is about as much as chance would give, and it hasn't been traced.
   - *Boats (next, perhaps).* Going up the river and along the shore by boat, which is faster and carries more, and is how the English got about. They would make a farther people worth reaching.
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
   - *He who does not work shall not eat (built).* John Smith's rule, at the desk once there is a watch house to see it kept. Those with no work, and those who refuse it, get starvation rations, and complain of it. The desk now has a Food page (rations, bad food) and a Rules page (the Sabbath, and this).
   - *Reach on the map (built).* While a watch house, chapel or hunter's camp is being placed, or one is chosen, a dashed ring on the ground shows how far it reaches, over the trees and thicker from further off; for a watch house, a lantern hangs over each store it would guard.
   - *The build list (built)* is in tabs, as the design has it: Shelter (lumber camp, storehouse, bunkhouse), Food (cook fire, well, fishing stage, hunter's camp, corn field) and Order (chapel, graveyard, watch house). It keeps to the tab last chosen.
   - *What low morale should lead to:* theft from the stores, worst from the landing place (as the design has it), by whoever is hungriest and unhappiest; desertion, men slipping away to the Powhatan, as some did, taking an axe or a musket with them and telling the neighbors how weak the colony is; and refusing orders, a crew that won't go where it is sent. Each starts from thoughts people have, so the player sees it coming.
   - *What holds it back:* the watch house and its patrols, the rules at the desk ("He who does not work shall not eat", and punishments, which cost morale), and the Sabbath, which the design says brings "morale and discipline". Keeping it should make theft and desertion rarer all week, which is the rest of what makes a day without work worth it.
8. **The rest of the buildings:** barracks (done, as the bunkhouse), hunter's camp (done), smokehouse, kitchen, then the later ones.
9. **Scenarios and playground,** each a description of a place (shores, rivers, hills, climate, neighbors, settlers and supplies) that Jamestown or Roanoke sets by hand and the playground picks at random, then real artwork and animation.
   - *Jamestown (done).* `Place.jamestown()` draws the land from `jamestown_land.gd`, the real shape of the place, from the Park Service's map: the island, the Back River and the Thorofare behind it, Sandy Bay and the neck by the Glasshouse, Pitch and Tar Swamp and the other marshes, Powhatan and Mill Creeks, and the far bank of the James. The island is at its true size, about 26 cells to the mile (a building is not to that scale). West of Powhatan Creek the country is squeezed, so that the Paspahegh town, at the mouth of the Chickahominy some five miles off, is on the map, about 64 cells from the fort. Woods, hills, springs, dark earth and fish are made as on other land, from a fixed seed, so all of it is the same in every game, while the people, the weather and the ships are not.
   - *The island:* about half marsh, wettest away from the fort. The only way off on foot is the neck, which people wade slowly, as if at high tide. Its springs are all on the mainland, the closest some 40 cells off. Fish are never put in the creeks. Nobody can reach the far bank or build on it, but they see some of it as they come in. Sources: [the Park Service on the site](https://www.nps.gov/jame/learn/historyculture/why-settle-on-jamestown.htm) and [Dennis Blanton on its water](https://jamestown.vcdh.virginia.edu/essays/blanton_essay.html).
   - *What the balance tool made of it:* on the scenario its governor looks for building sites all round the landing place, not only inland, as it would never cross the neck otherwise. Then from 35 to 97 of 100 lived over eight games, mostly on how the corn did.
   - *Closer to the real place, to do:* names for the water ("the James", not "the coast"). The neck going under only at high tide, and not always. Hog Island, the Paspahegh's fields, and the other towns of the river.

Steps can be played as they land. The balance runner, `tools/balance.gd`, needs a better governor by step 6, since the old numbers don't hold after steps 3 to 5.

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
- **Woods hide things.** A building among trees is hard to see from any side. So trees in front of a building fade.
- **Heights belong to the corners of tiles,** as whole steps, so that a tile is level, a slope or a bluff. Buildings need level ground.

## Set aside, to try if playing calls for it

The worry is that players forget what is only in a menu, such as the rules and exploring. Ideas talked over and not chosen for now: setting each rule at the building it belongs to, a governor's tent that is improved instead of built twice, exploring camps that parties set out from, so that where one stands matters, and a trading post after all. Signs on the map and advisers who speak up help whatever is chosen.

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
- **Idle people** gather around the storehouses, evenly, or at the landing place until there is one, so the town has a center that moves as it grows.
- **Directing settlers:** people are a cost, like timber. The player chooses who works on a building from a roster of everyone in the colony. They do everything it needs, then go back to being idle. Nobody is ordered about step by step.
- **The building window:** picking a spot opens a window named after the building, in the spirit of RollerCoaster Tycoon. It sets out the requirements: lumber, axes, people and days, leaving out anything that building doesn't need. Then the player makes the choices: who works there and, for a lumber camp, which trees. It says what that will cost the rest of the colony, so starting is a weighed decision. Start building lights up once enough is chosen. Red is only for what stops them starting. Nothing is placed until then, and Cancel leaves nothing behind. The clock waits meanwhile. It can be dragged aside, the map still works behind it, and clicking a building opens it again to show how things are going.
- **The roster** opens from that window. The first time, the best idle people are already ticked, right skill first, but nobody counts until the player confirms them. Only idle people can be given a job, so nobody is ever taken off one by accident. Busy people are listed below, greyed out, with where they work. They are freed where they work, by unticking them or sending everyone home. A site left with too few people stops, and shows that it needs more.
- **Skills:** carpenters build twice as fast and woodsmen fell trees twice as fast. Skilled people are few (8 and 10 of the first 100), so where they go matters. More specialists later.
- **Buildings are paid for up front (built, an experiment).** Each kind has one price in lumber, the same for the first as for any other: cook fire 10, fishing stage 15, storehouse 40, bunkhouse 45. Lumber camps and wells take none, only people (and axes, for a camp), so there is always a way to get more lumber and the game never has to warn anyone to keep some back. The colony must have all of it before starting, and it is then set aside, so a site never runs out and cooks can't burn it. The ship leaves 45: enough for the storehouse the investors want, but 5 short of a cook fire as well. So the first choice is on the first day: a cook fire first puts the storehouse off by a week or two, and a storehouse first means eating cold food for a while.
- **What can be built grows with what the colony does (built).** Camps, cook fires, the storehouse and bunkhouses from the start; exploring the shore opens up fishing stages; finding the neighbors' town brings them to trade; the first corn bought opens up fields. Branches, not a line: the player picks which to follow first. Later, fishing could lead to drying racks. What is locked stays in sight, saying what it waits for.
- **Set crews (built).** Every building takes a set number of people as well as its lumber: 40 for a storehouse, 12 for a bunkhouse, 6 for a fishing stage, 5 for a lumber camp or a field, 4 for a cook fire. The best idle people are picked, and the player can swap them but not send more or fewer. All must be idle for it to start. If it loses some later, the rest carry on more slowly, and it asks for others when there are idle people to send. Only exploring parties, and people moving barrels, vary in number. The choice is which buildings to run, not how many to put in each.
  - *As measured:* 11 to 30 people are idle on the fifth day, but 35 to 75 by June, since lumber runs short long before people do. Worth fixing with something that wants many hands and little lumber.
- **Dismantling (built).** Any finished building but the landing place can be taken down from its window, at once, after a question that says what it gives and costs. It gives back half the lumber, left in a pile where it stood; a field gives back its seed unless corn is growing. Abandoning an unfinished site still gives back everything. This is how a colony moves inland: the first bunkhouses and fields can be given up for better ones.
  - A storehouse has to be emptied first. "Move everything out" sends up to ten people to carry it all to the closest storehouse with room, or else to the landing place, and nothing new is put in meanwhile.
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
- **Rations (built; the design has one switch):** full, short or starvation, for everyone. Full lets people catch up after going hungry. Short saves a fifth of the food, and can be lived with for about two months. Starvation saves half, and people start to die after about six weeks. The toolbar says how many days the meals that are ready will last, in red when it is fewer than two.
- **A kitchen close to the work** saves long walks, and one kitchen can't hold meals for everyone (120), so a colony of 100 wants two. The first is only a cook fire. A proper cookhouse may come later.
- **Hard work takes food (built).** Building, felling and carrying use twice what resting does, and the building window says what a job will cost. At rest, 100 people get through about 2 barrels a day.
- **Hunger (built).** Two weeks without food (one if working hard) makes someone hungry, and twice that starving. The starving work at half speed, and after about 40 days without food people die, by name.
- **Morale (built).** It takes the place of health, and works like the guests' thoughts in RollerCoaster Tycoon. It is full unless someone has something to complain about, and **everything anyone complains about can be put right**: hunger and rations, cold food (a cook fire), sleeping outside and in the rain (a bunkhouse), a job they hate (another job), a friend who died (hot meals and time), and many dying at once.
- **Good spirits (built).** Being content is no longer the top of it. For anyone with morale of 90 or more, what they are glad of adds up to good spirits, up to 10: a hot meal 3, a roof 2, work they are good at 3, the harvest in 4, explorers home safe 2, a comfort in prayer 3, the Sabbath itself 6, and being rested after it 4. Each point is a point of work speed over 100, and three points off the odds of falling sick. Low morale works the other way: at morale 0 people fall sick half as often again, and those who are sick are 10 points likelier to die of it. "In high spirits" is said of anyone with 5 or more.
- **London and the Sabbath (built).** From the second ship on, the Council orders "Build a church, that God be duly served, and keep the Sabbath", as the Company's instructions and the laws of 1610 did. Like any order, it is weighed in the letter and brings more on the next ship.
- **The dead (built).** Whoever dies at the colony lies where they fell; those who die out exploring are buried by the party. Unburied, they make those within 5 tiles likelier to fall sick (up to two bodies count), grieve everyone within 14 tiles ("The dead lie unburied", eased by a chapel), make food within 4 tiles spoil twice as fast, and if the neighbors see them at the meeting place, they think the colony weaker. A **graveyard** opens after the first death: 3 tiles square, 5 lumber, a crew of 1 to 4 in mourning black, with a linen cloth over their faces, who carry the dead in and come to no harm by it (the cloth is our invention, so that they can be told apart), a third of a day to dig each grave, 36 graves to a yard. It can never be taken down. As the Company wished, it goes inside the fort, out of the neighbors' sight. *As measured* on Jamestown, twelve games: from 66 alive to 55, with the colonies that were already failing now failing completely, as in the Starving Time; the balance tool's governor staffs the graveyard before anything else, and its crew, who can't sicken from the dead, keep at it. On made-up land, one half of the maps came out a little better, and the other worse.
- **Muskets and hunting (built).** Muskets are a third tool, beside axes and fish hooks: 12 come ashore at the start (those for war aren't counted), ships bring a few more, and each hunter fetches one. A **hunter's camp** (8 lumber, 4 hunters, from the start) is a brush lean-to with a fire and a rack for the meat. Deer are counted by squares of the map 10 cells across, up to 6 in a square of woods, none within 10 tiles of a building (a hunter's camp doesn't count), fewer as trees are felled, and fawns come on 1 June. Hunters go out where the deer are thick and the walk is short, within 16 tiles, for a day at a time, and eat at the camp, roasting some of the venison there; a deer is a barrel of venison, which keeps no better than anything else in the open. Left to it, one hunter takes a deer in about 16 days, half what a fisher brings in, for the English were poor hunters; a guide from the neighbors makes it half as good again. The camp's window says how many deer there are about it. *As measured* on Jamestown, twelve games: 53 alive, much as before, with 9 to 16 deer taken in each; the balance tool's governor puts its camp where the window shows most deer.
- **Living off the catch (built).** Fishers and hunters eat at their stage or camp from what they have caught, cooked over a fire there, and walk home to eat only when there is nothing there; they keep a barrel back for it. What they eat there goes as far as a meal from a kitchen, and comes off the catch, so they are not fed for nothing. When a spot is down to two barrels of fish, or there are no deer left within a camp's reach, its people carry in what is there, are sent home with word of it, and the place doesn't ask for anyone until there are eight barrels of fish again, or deer. *As measured* on Jamestown, twelve games: from 53 alive to 67, with hunger deaths from 17 to 5; on made-up land, much as before.
  - **Everyone puts a complaint the same way,** so that seeing "I don't like cold biscuits" again and again tells the player what to do. The people window lists them with how many say each, whatever costs the most morale first. Clicking one shows who.
  - **They only speak up when it matters.** A small complaint counts, but isn't said, so a new one on the list means something. **Good thoughts** are listed after the complaints: a good hot meal, a roof overhead, work they were made for, the harvest, explorers home safe. They are worth nothing in themselves, but show that a fix has worked.
  - **Demeanor** decides how hard each one hits: steady, moody (takes deaths hard), jolly, hardy (doesn't mind the weather), fussy (can't stand cold food) or proud (hates hard labor). About one in five can't stand one kind of work. The worker list says so, and never suggests them for it.
  - **Friends:** everyone has two or three. A death hits them hard, and everyone else only if there are several.
  - **What it does:** sets how fast people work, from 100% down to 60%, but not how fast they walk, which would count twice. Low spirits make exploring more dangerous and find less. Good news, a harvest or explorers safely back, only cheers people up faster. Below 10 they refuse to work until it is back to 20.
  - Left out on purpose: being worn out by hard work, since it would mean moving crews about by hand.
- **Bunkhouses (built, in place of the cottages there were before).** Mud and stud, like the one dug up in James Fort, which was about 18 by 54 feet. Each sleeps 30 and costs 45 lumber, and can be built from the start. The unhappiest move in first, by themselves. Sickness goes round in one: each night, whoever sleeps beside someone sick may catch it, about once for each who has it when it is full. So one big roof is the cheapest way to shelter people, and the likeliest to spread a sickness. Sleeping outside hardly matters in spring and matters most in midwinter, so autumn is the time to have them done.
- **The chapel (built).** The "pretty chapel" of 1608, as William Strachey called it in 1610: 64 feet by 24 as its postholes were dug up in 2010, so 5 tiles by 2, with broad shuttered windows and two bells at the west end, where its door is ([Historic Jamestowne](https://historicjamestowne.org/archaeology/map-of-discoveries/1608-church/)). Smith's first church, a barn of crotched posts, sedge and earth that burned in January 1608, has no known size. From the start, for 40 lumber. Within 24 tiles of one, grief, mourning and sickness weigh 60% as much, and 35% while the chaplain is free to serve it, which he is when he has no other work. So taking him off to labor costs something. The first hundred bring one chaplain: at Jamestown, Robert Hunt, by name, as history has it. Once a chapel stands, the desk can **keep the Sabbath**: on Sundays nobody works but the cooks, and the fishers and hunters, who are out at their posts living off what they catch. Whoever else is at work puts it down, unless they have something in their hands to take where it is going, and everyone gathers at the chapel. Morale comes back faster that day, and in the week after everyone works faster: half as fast again on the Monday, less by 8 points a day, to a tenth on the Saturday. Only the work itself goes faster, not the walking to it. Working through it, with a chapel standing, is a small grumble on Sundays. The game begins on Friday 1 May 1607, by the Julian calendar England kept. *As measured* on Jamestown, twelve games each, before good spirits and London's order: no chapel 73 alive; a chapel worked through 80; the Sabbath kept, 51 before the boost and 76 with it; kept, with the boost and fishing going on through Sundays, 86. A day without fishing is hard to win back: the stages hold only so much, and the catch has to be carried in. With them: no chapel 66, worked through 65, kept 67, with a quarter fewer dead of sickness and more of hunger. Discipline, when it comes, should tip it further. Once fishers and hunters lived off their catch and kept at it through Sundays: a chapel worked through 56, the Sabbath kept 62 (and no chapel, in another run, 67).
- **Gentlemen (after bunkhouses).** About a third of the first 100. Poor at hard labor, which lowers their morale, but good at leading: a party with one does better at the native town. They have friends in England, so how they are treated reaches the investors.
- **Fishing (built).** Up to four spots within reach of the landing place and four more further along the shore, shown by ripples, and a stage has to stand beside one. Fish breed fastest when a spot is half full, about 2 barrels a week, and hardly at all once it is nearly empty. Two people can fish a spot for ever; six fish it out in about three months. The spots within reach give about half of the 15 barrels a week the colony eats, so fish buys time and can't be the answer. The catch goes to the closest storehouse with room, or else to the landing place. In winter the fish should leave.
- **Firewood (built).** A cook fire burns a load of timber for every 14 meals, so eating depends on axes, woodcutters and a forest that keeps moving further away. Cooks fetch it from whatever lumber isn't set aside for building, so spending it all can leave the kitchens cold. In winter, people should need fires for warmth too.
- **The landing place** is where provisions are kept until they are moved, and fish too when no storehouse has room. Cooks fetch food from there or from a storehouse, nowhere else.
- **Corn fields (built).** A field is a kind of building: 4×4 tiles of open ground, 2–5 people and 1 barrel of seed corn, so that any seed at all is enough to start. The ground is dug into small hills, as the Powhatan taught the English to do, and planted between 1 April and 30 June. It is hoed all summer, ripe after 100 days, and has to be picked before the frost on 1 November kills what is left. The same people do all of it, and are free again once the harvest is in. Marsh right beside a field costs up to 40% of its harvest, and its outline turns yellow there. About 100 barrels is a good harvest; a dry summer gives as little as 40% of that and a wet one 120%. Four people keep the weeds down, and an unhoed field still gives a quarter. The window says what a field is likely to come to with the people there now. **Seed corn is not food:** cooks never touch it and it doesn't spoil. Every harvest leaves next year's seed in the ground. Only when there is nothing else at all can the player have it cooked. Planted too late, it isn't lost: it waits in the ground until spring, and the outline of such a field is yellow. English grain, which failed at Jamestown, is left out: a crop made to fail is no fun.
- **What corn is for.** In scripted games on four maps, colonies without fields had lost between 5 and 83 people by New Year, and more than 60 on three of the maps. With three fields planted the first spring, none had lost more than 16. But the corn runs out in spring, well before a second harvest: a gap for the ship to fill.
- **Feeding itself.** A colony should be able to live without the ships in the end, and a player who knows how real ones managed it should do better. A hundred people eat about 900 to 1,000 barrels a year. Six fields on dark earth give about 780, and careful fishing the rest. The first relief ship is what gets them through the first spring; later ones matter for axes, copper, orders and new people.
  - **Saving seed (built).** In scripted games on six maps, keeping double brought in 413 barrels on average in the second year, against 195. When a field's harvest is in, an icon hangs over it until the player opens its window and chooses: replant it, or replant it and keep a barrel of seed to start another. The corn is carried in meanwhile. Until spring it can be left undecided, but the corn may be eaten by then. Only corn the colony grew can be saved, so that cheap food corn can't be bought and planted. What is bought in the first year still matters: 1 barrel makes 1 field, then 2, then 4; 3 barrels make 3, then 6, which is about enough.
  - **Oysters (later).** In hungry months, send people along the shore to live on oysters. They feed themselves and do nothing else. Jamestown did this. It gives idle people a use.
  - **Lessons from the neighbors (later).** Friendly neighbors teach planting beans and squash among the corn, for better harvests: a lasting reward for friendship.
  - **Private plots (later).** A rule for the desk: people who farm for themselves work harder, but less reaches the common store. Both Virginia and Plymouth grew more once they did it.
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
  - When it arrives, the orders on the desk are checked, each either done or not. The next ship brings from 150 barrels and 5 settlers, for none of them, to 450 barrels and 20 settlers for all four. It also brings a new list: first a storehouse, finding the neighbors, fishing and homes; then homes, a well, four fields and friendship; after that homes, 200 barrels of corn, 100 barrels in store and friendship, every time.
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
  - **Sickness (built).** Bad water adds up with each meal and wears off slowly, so people complain of the taste from about 10 June and fall sick from about the middle of July. The sick do no work for 10 to 20 days, and some die. Hunger and having no home make both likelier. Those who get better go back to their place if it is still open.
  - *As measured*, in scripted games on three maps to 1 October: without a well 11 to 23 died of sickness; with an ordinary well 0 to 4; with one in a hollow 0 or 1. A hollow's well far from the kitchen means more cold meals, and on a map short of food that can starve people.
  - Left out on purpose: a thirst meter, doctors and medicine, and a limit on how many a well serves.
  - **A marshy shore (built).** A thin beach, then a band of marsh 3 to 6 tiles deep with dry ways through it, then firm ground. One dry way is always close to the landing place. Anything but a well can be built on marsh, with a yellow outline where it matters: homes there make people sick more often, food in a storehouse spoils faster, and corn does badly. People move off it by themselves when there is a bed on firm ground.
    - *As measured* to New Year, ten maps: homes in the marsh meant 45 fell sick and 7 died of it, against 22 and 5 with homes on firm ground.
    - *What it doesn't do:* pull the whole town inland. Moving kitchens and stores well inland in the first year halved the fish brought in, since every meal and load meant a long walk, and colonies that did it often starved. All the food comes from the shore until there is corn. So work belongs by the sea and homes behind it, until something inland feeds people.
  - **A log road over the marsh (later):** a big job for idle people, with an obvious reward.
  - **Dark earth (the pull, built).** About four patches on each map, under big oaks that grow nowhere else, the first 10 to 20 tiles from the landing place and near a green hollow, so that every map has a good place for a town. A field gives about 130 barrels on dark earth (green outline), 70 on ordinary ground and 40 on marsh (both yellow), and something between where it is mixed. Each patch has one open clearing, someone's old cornfield, big enough for a field in the first year. The rest has to be cleared by a lumber camp first.
    - *As measured:* about even with ordinary ground in the first year. With more seed and land cleared by the second spring, the two scripted games that used it properly brought in 574 and 631 barrels, against 448 and 403.
    - Seed is the limit in the second year: there is copper for only three or four barrels until a ship brings more.
    - *For the ship:* the colonies in these games needed about 700 barrels brought in between New Year and the second harvest.
  - *Later:* soil that wears out after a few harvests, and neighbors who object to being crowded.
  - **Exposure (later):** bunkhouses by the sea get the winter wind ("I hate this wind"), and later Spanish ships.
  - **A river (much later)** would be the most authentic, with deep water at the door far from the sea, but means reworking the map.

### 4. Laws and Policies (toggles with costs)
Only rations are built. The design's "Rules from the Desk" replaces this list.
- **Rations:** full, short or starvation — food vs. morale and hunger.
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
- **Quests (built).** The Explore window lists what can be seen from the landing place, as the governor sees it: "A column of smoke", "Along the coast". Each shows only the days and food it takes. Advice is there for those who ask: Captain Hale, an old soldier, and Ned Pascoe, a ship's master (both made up), hint at what a quest wants without ever giving a number. They have a word to say about the report too. The player selects a party for any of them, and Embark sends them all together. There is no calling them back.
- **Advice for everything (built, and will grow).** A page of the governor's desk for general advice and tips, from the same two men, at most three things at once and the worst first: Captain Hale on people, danger and neighbors, and Ned Pascoe on ships, fish and weather. Others could join them, such as someone who knows farming, or cooking: the first thing for a cook to say is that people are eating cold food, and that a cook fire, more cooks or more firewood would make it go further.
- **What happened comes out in the report:** what was found, who was lost, and how the number sent mattered.
- **The shore, north and south (5 days each).** Finds fishing spots on that side.
- **Inland, toward the smoke (8 days).** Finds the neighbors' town. The smoke is always in sight, so luck can't cost the player the corn season.
- **How many to send (built; to become a choice of three parties).** Each quest wants something different. The coast wants numbers: about one fishing spot for every 6 people, the nearest first, so 10 find one or two and 30 find them all; a party can go back for the rest. The town wants judgment: 16 to 25 are respected, fewer aren't taken seriously and may be attacked, and more look like an attack. A party in trouble can lose a third of its people. Going to neighbors who hate the colony is dangerous however many go.
- **Later:** the hills, for ore and sassafras, once there are investors to please; a wreck to salvage; a passage to the Pacific; a boat landing for longer trips. Event cards: great finds, disasters, or nobody comes back.

### 9. Weather
- **Rain (done).** It rains about one day in six, for one to three days, after a day's warning. Players never need to react: builders wait at their sites and start again by themselves.
- **Bad weather halts all building projects.** While it rains, or later while there is snow or a storm, no work is done on any site until it passes. Felling and carrying go on, so it is a chance to stock up. (Rain and frost cost Plymouth's builders many working days in the winter of 1620–21.)
- **Rain should cut both ways (with food and sickness).** It spoils food left on the beach faster and makes people without homes ill, but crops need it, so a dry spell is a worry too.
- **Later:** snow, storms, and more rain in some seasons than others.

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
- UI styled like period documents: parchment, wood, iron, serif lettering. What London writes looks like a letter.
- All art original; the style is the inspiration, not the assets.
- Likely pipeline: Blender models brought in as glTF, with one skeleton and one set of animations shared by everyone. Clothes and tools are swapped on it. Placeholder shapes until then.
- **The ground changes with the seasons (later, with the real artwork),** so that the time of year is plain without reading the date, and winter can be seen coming:
  - *Spring:* fresh green, with blossom and bare earth where fields are dug.
  - *Summer:* deep green, going dry and yellow in a drought. The shallows look murkier as the water gets worse.
  - *Autumn:* the broadleaf trees and oaks turn and drop their leaves, the pines stay green, and corn stands gold.
  - *Winter:* dull brown grass, bare branches, frost, and snow on the ground and roofs at times.
  - Green hollows, dark earth and marsh must still be easy to tell apart in every season.
