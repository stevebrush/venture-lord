# Venture Lord — Game Plan

> Working title. Other candidates: *A True Relation*, *The Next Supply*, *The Starving Time*.

## Concept

A colony survival sim set in early English North America (1580s–1620s). You are the leader of a new colony: 100 colonists, a store of supplies, a plot of land, and orders from investors back in England. Your job is to keep the colony alive until the next supply ship arrives.

**The pitch:** relive the real colonies, and see if you can do better than they did: succeed where, in history, they failed. A player who knows what really happened has an edge, and one who doesn't learns it the hard way.

When the ship arrives, you write a report to England. That report decides what comes on the next ship: more colonists, supplies, investment, or a replacement for you.

**Pillars**
- **Uncertainty:** you never know exactly when the ship will come.
- **Hard trade-offs:** every choice costs something (food vs. morale, safety vs. profit, honesty vs. support).
- **Delayed consequences:** what you report and how you treat your neighbors comes back months later.

**Fun comes first.** The game models how a colony of the period worked, but it isn't about any one real colony. The town and its leader can be invented. Anything accurate but tedious gets cut.

## The Early Game: Show the Problem, Then the Fix
Nothing is offered before the player has felt the need for it, the way RollerCoaster Tycoon brings in new rides. So a player who knows the history acts early, and one who doesn't learns why. Every problem has to show itself before it kills anyone: complaints, advice or a letter come first, with time to act, as the water already does (complaints a month before the first sickness).

| What the player sees | What appears |
|---|---|
| The start | A storehouse and a lumber camp, nothing else |
| People eating ship's biscuit cold | The cook fire, within a few days |
| The stores under a roof | Cottages, and a church |
| Food running low | Exploring along the coast, then fishing and oysters |
| Smoke inland | Contact with the neighbors, then trading trips to their town |
| The water tasting foul, or a letter warning of it | Wells, and searching inland for a spring |
| An attack, or a warning from friendly neighbors | A palisade (Jamestown was attacked thirteen days after landing, before its fort was built) |

**Built in four steps:**
1. **A bare start (built).** In scripted games on eight maps the cook fire appeared on 5 or 6 May and wells on 2 to 5 June. Two maps met the first ship with fewer people than before: their food ran out in December and the ship came late in January, so the cold food of the first days counts. Only the storehouse and lumber camp at first. Everything else is hidden, not shown locked, and appears with its problem, with a word from the advisers. A church after the storehouse: it lifts morale, and helps people over grief and deaths.
2. **Gifts that come back.** A gift to the neighbors brings one in return on their next visit, such as corn or venison, and the trader's portrait shows how they feel.
3. **No trading post.** After first contact the neighbors come to the colony itself. Trading trips go to their town, like an expedition, when they don't come. What they teach comes from friendship, not for copper: fishing weirs, girdling trees, beans and squash among the corn.
4. **Fog of war.** Only the land around the landing place is known. Land near where people live and work clears by itself, and the rest needs parties sent to places (along the coast either way, inland toward the smoke, upriver). What they find depends on the map: fish, oysters, the town, dark earth or a green hollow. A ship's letter can open a new direction, such as searching inland for a spring once London hears of brackish water elsewhere. Wells can still be dug anywhere; exploring finds the good ones.

## Core Loop

1. **Arrive.** The land is wild. You have people, stores on the beach and nothing built. You decide what gets done first, what to build and where.
2. **Survive the cycle.** Assign labor, set policies, manage food, handle events, deal with neighbors and threats.
3. **Ship arrives.** Write the report to England (what to emphasize, what to hide, what to request).
4. **England responds.** The next ship's cargo, colonists, orders and your title change based on the report and your backers' satisfaction.
5. Repeat. Each supply cycle is a chapter.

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
- **Buildings are paid for up front (built, an experiment).** Each kind has one price in lumber, the same for the first as for any other: cook fire 10, fishing stage 15, cottage 20, trading post 20, storehouse 40. Lumber camps and wells take none, only people (and axes, for a camp), so there is always a way to get more lumber and the game never has to warn anyone to keep some back. The colony must have all of it before starting, and it is then set aside, so a site never runs out and cooks can't burn it. The ship leaves 45: enough for the storehouse the investors want, but 5 short of a cook fire as well. So the first choice is on the first day: a cook fire first puts the storehouse off by a week or two, and a storehouse first means eating cold food for a while.
- **What can be built grows with what the colony does (built).** Camps, cook fires and the storehouse from the start; exploring the shore opens up fishing stages; finding the neighbors' town opens up the trading post; the first corn bought opens up fields. Branches, not a line: the player picks which to follow first. Later, fishing could lead to drying racks, and the storehouse to cottages once housing matters. What is locked stays in sight, saying what it waits for.
- **Set crews (built).** Every building takes a set number of people as well as its lumber: 40 for a storehouse, 8 for a cottage, 6 for a fishing stage, 5 for a lumber camp or a field, 4 for a cook fire or a trading post. The best idle people are picked, and the player can swap them but not send more or fewer. All must be idle for it to start. If it loses some later, the rest carry on more slowly, and it asks for others when there are idle people to send. Only exploring parties, and people moving barrels, vary in number. The choice is which buildings to run, not how many to put in each.
  - *As measured:* 11 to 30 people are idle on the fifth day, but 35 to 75 by June, since lumber runs short long before people do. Worth fixing with something that wants many hands and little lumber.
- **Dismantling (built).** Any finished building but the landing place can be taken down from its window, at once, after a question that says what it gives and costs. It gives back half the lumber, left in a pile where it stood; a field gives back its seed unless corn is growing. Abandoning an unfinished site still gives back everything. This is how a colony moves inland: the first cottages and fields can be given up for better ones.
  - A storehouse has to be emptied first. "Move everything out" sends up to ten people to carry it all to the closest storehouse with room, or else to the landing place, and nothing new is put in meanwhile.
- **Build order, as measured.** In scripted games on three maps, opening with a storehouse, a second camp, fishing or a trading post all held up, and which did best varied (0 to 21 dead by New Year). A storehouse first saves about 10 barrels from spoiling. It only works because the ship leaves enough lumber for it and it takes a big crew; with 30 lumber and 15 people it was the worst opening every time.
- **Building is a commitment.** A storehouse takes about 250 person-days and a cottage about 80, so every building means something else isn't getting done. The cost in people and days is shown before you place it. A half-built storehouse protects nothing.
- **How many people:** each kind of building takes a set range (30–40 for a storehouse, 3–8 for a cottage). More finish sooner. With fewer than the fewest, building stops until there are enough again.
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
- **Rations (built):** full, short or starvation, for everyone. Full lets people catch up after going hungry. Short saves a fifth of the food, and can be lived with for about two months. Starvation saves half, and people start to die after about six weeks. The toolbar says how many days the meals that are ready will last, in red when it is fewer than two.
- **A kitchen close to the work** saves long walks, and one kitchen can't hold meals for everyone (120), so a colony of 100 wants two. The first is only a cook fire. A proper cookhouse may come later.
- **Hard work takes food (built).** Building, felling and carrying use twice what resting does, and the building window says what a job will cost. At rest, 100 people get through about 2 barrels a day.
- **Hunger (built).** Two weeks without food (one if working hard) makes someone hungry, and twice that starving. The starving work at half speed, and after about 40 days without food people die, by name.
- **Morale (built).** It takes the place of health, and works like the guests' thoughts in RollerCoaster Tycoon. It is full unless someone has something to complain about, and **everything anyone complains about can be put right**: hunger and rations, cold food (a cook fire), sleeping outside and in the rain (a cottage), a job they hate (another job), a friend who died (hot meals and time), and many dying at once.
  - **Everyone puts a complaint the same way,** so that seeing "I don't like cold biscuits" again and again tells the player what to do. The people window lists them with how many say each, whatever costs the most morale first. Clicking one shows who.
  - **They only speak up when it matters.** A small complaint counts, but isn't said, so a new one on the list means something. **Good thoughts** are listed after the complaints: a good hot meal, a roof overhead, work they were made for, the harvest, explorers home safe. They are worth nothing in themselves, but show that a fix has worked.
  - **Demeanor** decides how hard each one hits: steady, moody (takes deaths hard), jolly, hardy (doesn't mind the weather), fussy (can't stand cold food) or proud (hates hard labor). About one in five can't stand one kind of work. The worker list says so, and never suggests them for it.
  - **Friends:** everyone has two or three. A death hits them hard, and everyone else only if there are several.
  - **What it does:** sets how fast people work, from 100% down to 60%, but not how fast they walk, which would count twice. Low spirits make exploring more dangerous and find less. Good news, a harvest or explorers safely back, only cheers people up faster. Below 10 they refuse to work until it is back to 20.
  - Left out on purpose: being worn out by hard work, since it would mean moving crews about by hand.
- **Cottages (built)** open up once there is a storehouse, since public buildings come before private ones. Each houses ten, and the unhappiest move in first, by themselves. Sleeping outside hardly matters in spring and matters most in midwinter, so autumn is the time to have them done.
- **Gentlemen (after cottages).** About a third of the first 100. Poor at hard labor, which lowers their morale, but good at leading: a party with one does better at the native town. They have friends in England, so how they are treated reaches the investors.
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
- **What the trading post is for, as time goes on.** In the first year it keeps people alive, with seed and food. In the second it is a safety net. After that the trade turns round (with the ship): the neighbors are short of food every spring, and pay for corn with furs and deerskins, which England wants.
- **Later crops:** tobacco, worth a lot to England, which nobody can eat and which wants the same land and hands.
- **Spoilage (built):** food in the open loses about 1% a day, twice that in the rain. A storehouse on dry ground loses a tenth of that, and one beside marsh up to six times as much as on dry ground (its outline turns yellow there). Timber is stacked in the open at the lumber camps; storehouses hold only food. Until there is a harvest to keep, a storehouse saves only about 10 barrels in the first cycle, so it needs another look when balancing.
- **Shelter:** cottages keep people alive. Anyone without a home sleeps rough, so they fall sick more often and recover more slowly. The risk is small in spring and deadly by winter, so cottages are easy to put off and painful to have skipped. Housing everyone takes 10 cottages (800 person-days and 200 loads of timber), more than the colony can spare at first, so the player decides how many to shelter before the cold. A cottage beside marsh is less healthy than one on dry ground. The sick are housed first automatically; the player never assigns beds.
- **Tools:** axes and hoes come only from England, and limit how many people can work at lumber camps or farm. Later, axes can also be traded to the native neighbors (see section 6).
- **Exports:** a saw pit turns timber into boards for the investors. That work feeds nobody, but sending too little gets you fired.
- **Tar (later):** a tar kiln burns pine stumps and waste wood slowly under earth to make tar, which England wants for its ships. It gives the player a reason to go back over cut land, and competes with food for the same workers. Period-correct: Jamestown sent trial samples of pitch and tar home in 1608.
- **First buildings:** lumber camp, cook fire, fishing stage, storehouse, cottage, well, field, saw pit.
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
  - *As measured* on eight maps: a colony that follows its orders meets the first ship with 74 to 100 people on seven of them, and mostly under 12 barrels of food left. One that doesn't build cottages, dig a well or find the neighbors is wiped out or down to ten. The second spring is the hardest time, with more mouths than fields.
- **To add to it later:**
  - *What the player admits:* for each real trouble, such as deaths, hunger or angry neighbors, tell London or play it down. The truth worries them but brings help. Hiding it keeps them happy, until a settler's letter gives the player away.
  - *What the player asks for:* two things out of food, axes, copper, skilled workers or more settlers.
  - *Sending goods home:* lumber first, as the first ship from Jamestown took, carried to the beach before it sails. Then furs, boards and tar.
  - *What London thinks:* pleased, patient, doubtful or angry, and a new governor if they stay angry for two ships running.
  - *Ships that are late,* with signs of it beforehand.

### 2. The Report to England (signature mechanic)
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
  - **Exposure (later):** cottages by the sea get the winter wind ("I hate this wind"), and later Spanish ships.
  - **A river (much later)** would be the most authentic, with deep water at the door far from the sea, but means reworking the map.

### 4. Laws and Policies (toggles with costs)
- **Rations:** full, short or starvation — food vs. morale and hunger.
- **Common store vs. private plots:** productivity vs. equal feeding and cohesion.
- **Discipline:** lenient vs. martial law (modeled on Jamestown's 1610 code) — order and output vs. resentment and desertion.
- **"He that will not work shall not eat":** forces gentlemen to labor; costs their support.

### 5. Leader Authority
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
- **The trading post (built).** The neighbors send a party every couple of weeks with seed corn and food to trade for copper and axes. The seed says when to plant it. It is dear in planting season and cheap for the rest of the year, for anyone who can wait. When they arrive the game stops and a trade window covers everything, so a visit can't be missed: it shows who has come, what they have brought and what they want, and the player strikes one bargain or sends them home. Either way they then leave. People who work at the post carry the corn in. Copper is finite until a ship brings more, and every axe traded is one less person who can work at a lumber camp.
- **They are people, not a shop (built).** One named person leads the traders and comes back each time. They want copper more on some visits and axes on others; the more they have had of either lately, the less it buys. Corn is dear in spring and cheap after their harvest, which depends on the summer's rain. They remember being traded with, given gifts or turned away, and it changes what they bring, what they ask, and whether they come at all.
- **The trader's name** is a placeholder (`TRADER` in `balance.gd`): Namontack was a real envoy between the Powhatan and the English. Decide whether to keep a real name, and who these people are, before going further.
- **Interpreters as key characters.** Figures like Manteo, or exchanged boys at Jamestown, unlock diplomacy; losing one shuts it down.
- **Long memory.** Coercion works short term and poisons relations for years. A choice like Lane's preemptive attack on Wingina should echo for the rest of the game.
- **Diplomatic actions:** gifts, envoys, exchanging people to learn languages, alliances against a rival people.

### 7. The Spanish Threat
- **Spanish Attention meter.** Rises with privateering, visible coastal forts, and boastful reports. High attention brings a ship looking for you.
- **Fight or hide.** Lookouts at the inlet, fortifications, relocating inland, dousing fires and going quiet.
- **Privateering** as high risk / high reward. A captured prize thrills investors and draws Spain.

### 8. Exploration
- **Exploring parties (built).** Nothing is known at first but the landing place. The player picks a direction and 10 to 40 people, who pack food, walk out of sight and are gone for days. It needs no lumber or axes, so it is work for idle people from the first day, as the orders of 1606 had it. The game stops for their report when they are back.
- **Quests (built).** The Explore window lists what can be seen from the landing place, as the governor sees it: "A column of smoke", "Along the coast". Each shows only the days and food it takes. Advice is there for those who ask: Captain Hale, an old soldier, and Ned Pascoe, a ship's master (both made up), hint at what a quest wants without ever giving a number. They have a word to say about the report too. The player selects a party for any of them, and Embark sends them all together. There is no calling them back.
- **Advice for everything (built, and will grow).** A page of the governor's desk for general advice and tips, from the same two men, at most three things at once and the worst first: Captain Hale on people, danger and neighbors, and Ned Pascoe on ships, fish and weather. Others could join them, such as someone who knows farming, or cooking: the first thing for a cook to say is that people are eating cold food, and that a cook fire, more cooks or more firewood would make it go further.
- **What happened comes out in the report:** what was found, who was lost, and how the number sent mattered.
- **The shore, north and south (5 days each).** Finds fishing spots on that side.
- **Inland, toward the smoke (8 days).** Finds the neighbors' town. The smoke is always in sight, so luck can't cost the player the corn season.
- **How many to send (built).** Each quest wants something different. The coast wants numbers: about one fishing spot for every 6 people, the nearest first, so 10 find one or two and 30 find them all; a party can go back for the rest. The town wants judgment: 16 to 25 are respected, fewer aren't taken seriously and may be attacked, and more look like an attack. A party in trouble can lose a third of its people. Going to neighbors who hate the colony is dangerous however many go.
- **Later:** the hills, for ore and sassafras, once there are investors to please; a wreck to salvage; a passage to the Pacific; a boat landing for longer trips. Event cards: great finds, disasters, or nobody comes back.

### 9. Weather
- **Rain (done).** It rains about one day in six, for one to three days, after a day's warning. Players never need to react: builders wait at their sites and start again by themselves.
- **Bad weather halts all building projects.** While it rains, or later while there is snow or a storm, no work is done on any site until it passes. Felling and carrying go on, so it is a chance to stock up. (Rain and frost cost Plymouth's builders many working days in the winter of 1620–21.)
- **Rain should cut both ways (with food and sickness).** It spoils food left on the beach faster and makes people without homes ill, but crops need it, so a dry spell is a worry too.
- **Later:** snow, storms, and more rain in some seasons than others.

## Win / Lose States
**The game ends when:**
- Everyone is dead or gone.
- England or the investors dismiss you.
- The player quits.

Mutiny, desertion and a passing fleet offering a ride home cost you people; they don't end the game by themselves. If everyone leaves, the colony has vanished: the arriving ship finds only what they carved on a post.

**Wins:**
- Self-sufficiency — no longer dependent on supply ships.
- A profitable commodity (e.g. tobacco).

## Structure and Replayability
- **Starting conditions as difficulty presets,** each loosely based on a real colony:
  - *Roanoke 1585* — soldiers only, military colony.
  - *Roanoke 1587* — families, dropped at the wrong site.
  - *Jamestown 1607* — too many gentlemen, swampy ground.
  - *Plymouth 1620* — arriving in winter.
- **Each supply cycle is a chapter**; the report is the pivot between chapters.

## Prototype Plan
1. Food, rations and the ship arrival window. Is waiting for the ship tense on its own?
2. The report and England's response (cargo, colonists, title).
3. Colonist classes and labor assignment.
4. Policies and legitimacy.
5. Native neighbors and trade.
6. Spanish threat and exploration events.

## Milestone 1: First Playable Slice
**Goal:** one full supply cycle where what you build, where you build it and who does what decide how it turns out. Is it fun, and is waiting for the ship tense?

**Step 1: land and timber (done).** A wild 96×96 map with a coast, forest, open glades and marsh, and an overview of it in the corner that jumps to wherever it is clicked. The calendar, with pause and speeds. Laying out a lumber camp, marking trees for it, and placing a storehouse that gets supplied and built. Axes limit the camps.

**Step 2: food and shelter.**
- *People and sites (done).* A named roster with two skills, people sent to sites and lumber camps, and cottages that house ten people each.
- *Rain (done).* It stops building and nothing else so far.
- *Food, part 1 (done).* Hunger and death, cook fires and rations, hard work costing food, fishing, spoilage, and the people window.
- *Food, part 2 (done).* Fishing spots that can be fished out, and firewood.
- *Trade (done).* A trading post, copper, and corn.
- *Corn fields (done).* Dug, planted, hoed and picked, with seed kept back.
- The interface (built; see Interface).
- Wells, water for the cook fires, and sickness (built).
- A marshy shore, and dark earth for corn (built).
- Supply ships, with orders as a checklist (built, the simple version).
- *Next:* to be decided. See "To add to it later" under the supply ship.
- *To balance later:* the neighbors come too often.

**Step 3: the ship.** An arrival window that narrows as time passes and can slip. Boards for export. The investors' verdict when it lands, standing in for the report. Then balancing, with a runner in `tools/` that plays many seeds headless.

**Difficulty target:** a passive strategy brings the colony to the ship about 60% of the time and good play about 90%. Even good runs usually lose 10–30 people.

**Left for later:** a wall (nobody would build one until there is something to fear), events, snow and storms, social classes, policies beyond rations, diplomacy and the Spanish.

**Done when:** a supply cycle plays end to end in about 12–19 minutes at normal speed, and the balance runner meets the difficulty target.

## Interface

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
- **Engine:** Godot 4.8, GDScript, GL Compatibility renderer. Chosen for agent-friendliness: text scene files, headless CLI for tests, and shared conventions with other Godot projects.
- **View:** 2D isometric (2:1 tiles), y-sorted, `Camera2D` with pan and stepped zoom.
- **Simulation separate from presentation:** the colony sim is plain, deterministic, seeded data advanced by fixed ticks and changed only by player commands. Scenes only read it and draw it. This allows headless tests, automated balance runs across many seeds, and simple save/load.
- **Square logical grid** in the sim; isometric projection only in the view (`TileMapLayer.map_to_local()`). Pathfinding with `AStarGrid2D`.
- See **CLAUDE.md** for coding rules and project layout.

## Art Direction
- **Inspired by Age of Empires II:** a detailed, pre-rendered isometric look rather than pixel art.
- Rich, naturalistic terrain (grass, forest, shoreline, marsh); small units with readable silhouettes and class visible at a glance; buildings that grow in detail as the colony develops.
- UI styled like period documents: parchment, wood, iron, serif lettering. The report to England looks like a letter.
- All art original; the style is the inspiration, not the assets.
- Likely pipeline: Blender models rendered to 8-direction sprite sheets by script. Placeholder shapes until then.
- **The ground changes with the seasons (later, with the real artwork),** so that the time of year is plain without reading the date, and winter can be seen coming:
  - *Spring:* fresh green, with blossom and bare earth where fields are dug.
  - *Summer:* deep green, going dry and yellow in a drought. The shallows look murkier as the water gets worse.
  - *Autumn:* the broadleaf trees and oaks turn and drop their leaves, the pines stay green, and corn stands gold.
  - *Winter:* dull brown grass, bare branches, frost, and snow on the ground and roofs at times.
  - Green hollows, dark earth and marsh must still be easy to tell apart in every season.

## Open Questions
- The council can depose you for low legitimacy (section 5), but that isn't one of the three endings. What happens instead?
- Which Native peoples and leaders to portray, and how. To settle before building diplomacy.
- Final title.
