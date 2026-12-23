# Venture Lord (working title) Game Mechanics & Overview

- Other potential names: _God, Gold, and Glory_

## Game Design Document

**Pitch**
Can you succeed in building a thriving colony where history failed?
A historically grounded simulator of early English colony building on the North American east coast (primarily the Jamestown era, 1607–1610+), with two modes:

- **Historical Scenarios**: Specific, documented colonies and events (Jamestown focus, with room for Roanoke-inspired or other early attempts).
- **Playground Mode**: Randomly generated colonists, landscape, native disposition, and starting conditions.

The player acts as governor. Success is measured not only by survival but by the judgment of the Virginia Company investors and the Crown.

---

## Core Fantasy & Tone
Players experience the precarious, high-stakes reality of early 17th-century colonization: disease, starvation, tense Native relations, limited tools, and constant pressure from distant investors. The game rewards careful management, adaptation of Native techniques, and balancing short-term survival against long-term reputation.

---

## Game Loop

**Overall Goal**
Survive and thrive for three years while maintaining sufficient reputation with the Company and Crown.

**Supply Ships**
Each arriving supply ship brings:
- New colonists (sometimes specialists, later women/families)
- Limited copper
- Tools, seed, and other goods
- New objectives / company directives
- A formal **Governor’s Evaluation**

**Loose objective progression** (adjustable after playtesting):

| Timing                        | Focus                                      |
|-------------------------------|--------------------------------------------|
| Before first supply           | Trading, exploring, storehouse, basic survival |
| First supply                  | Church, well, kitchens, corn               |
| Second supply                 | Family housing, watch/jail, blacksmith     |
| Third supply                  | Guardhouse, powder magazine, palisade      |

**Reputation & Evaluation System**
After each supply ship (and at key milestones), the player receives a written evaluation from the Virginia Company / Crown.
Reputation is influenced by:
- Population survival and growth
- Completion of company objectives
- Order and discipline (theft, desertion, Sabbath observance)
- Productivity (lumber, food stores, tools)
- Native relations (stable trade is good; open war or total collapse is bad)
- Reports of “idleness” or mismanagement

If reputation falls too low, the player is **recalled/fired** (game over or demotion to a harder scenario). High reputation unlocks better supplies, more autonomy, and prestige endings.

**Desertion**
Poorly managed colonists (low morale, hunger, disease, harsh rules without justification, high death rate among friends) may desert. Desertion reduces population, damages reputation, and can trigger negative events.

---

## When the Game Starts
- Desk window opens with initial objectives and a short briefing.
- After closing, the supply ship departs for the edge of the map.
- Starting colonists have high hopes and morale; they are well-fed.
- Default game speed is 1×.
- Player begins with a modest stock of copper, tools, and food at the Landing Place.

---

## Environment
- East coast of North America (Virginia Tidewater focus for historical scenarios).
- Beach, rivers, swamps, dense forests.
- Mixed elevation (plains, hills, low mountains) visualized with clear height steps similar to *RollerCoaster Tycoon*.
- Seasonal weather that affects disease, crop growth, travel speed, and food spoilage.

---

## User Interface
Strongly inspired by the original *RollerCoaster Tycoon*.

### Top Bar
Buttons: **Build**, **Colonists**, **Explore**, **Desk**, **Time Controls**, **Menu** (settings, save/load), **Map**, **Dev**
Always-visible resource counts: Lumber, Copper, Colonists (and later Food barrels summary).

### Bottom Bar
Goals / current objectives, status messages, Date / Weather / Season.

Windows open for detailed data (Colonist list, individual colonist panels, inventory, advice, evaluations, etc.).

### Signs on the Map
A sign hangs over something only when the player needs to do something about it, such as send people, choose trees, or build a storehouse. What will put itself right, such as fish or deer coming back, gets no sign. When what a sign hangs over is out of sight, the sign stays at the edge of the screen and points the way.

---

## Resources

**Core Resources**
- **Lumber** – harvested by colonists with axes.
- **Copper** – *limited*. Only arrives with supply ships (and starting amount). Primary trade good with Natives. Cannot be mined or produced early.
- **Food** – barrels in three states: Fine, Contaminated, Spoiled.
- **Tools** – Axes, matchlock rifles/muskets, etc. Stored in the Storehouse. Required for certain jobs and buildings.
- **Seed Corn** – obtained primarily through Native trade.
- **Firewood** – consumed by cook fires and kitchens.
- **Water** – from wells or (risky) natural sources.

Food stored in the open or near swamps has higher contamination/spoilage rates. Spoiled food is removed. Contaminated food causes sickness.

**Theft**
Individual colonists may steal food under stress. When they do, they are briefly dressed as classic bandits (black mask, striped clothing) as a gameplay easter egg. Until a Watch/Jail and patrol are established, thieves usually go unpunished.

---

## Trading & Native Relations

No dedicated Trading Post building in the early game.

- Trading unlocks after the **“Column of Smoke”** expedition.
- Friendly Natives occasionally visit and offer a choice of three gifts (player picks one). Gifts unlock techniques, grant resources, or provide passive buffs. Examples:
  - Tree girdling (clear land for corn fields without felling every trunk)
  - Fishing weirs (major fishing improvement)
  - Improved hunting techniques
  - Better corn yields and weed control
  - Small food gifts
- A new expedition type becomes available: “Trade with the Natives” (costs food and time; useful for emergencies or repairing relations by giving *them* a gift).
- Trade window shows the trader’s name and portrait. Player can exchange copper, axes, or rifles for seed corn or food. Checkbox option: “Give copper as a gift to improve relations.”

Relationship score affects visit frequency, gift quality, raid risk, and expedition safety. Relations can sour quickly after 1609-style pressures.

---

## Fog of War
- Opaque fog: unexplored.
- Transparent fog: previously explored but currently unoccupied (StarCraft-style).
- Colonists reveal the map as they move.
- Expeditions are the primary way to push the fog back deliberately.

---

## Colonists
Each colonist has:
- Name, demeanor/profession
- Hunger, morale, health
- Current activity
- Friends (death of friends hurts morale)
- Thoughts (multiple simultaneous)

**Colonists window** shows a list view of these attributes.
Clicking a colonist in the world opens a detailed individual panel.

Disease prevalence varies by month and scenario.
Colonists can get sick and die. Dead bodies left in place spread disease and grief until buried.

**Professions / Roles** (expandable):
Laborer, Hunter, Fisher, Carpenter, Soldier/Patrol, Chaplain, Baker, etc.
Assignment system allows the player to prioritize work.

---

## Advice System
Named advisors with professions deliver advice.
New advice appears as a toast with the advisor’s thumbnail. Clicking opens a modal with the full advice and an “OK” button.

Advice also appears on the Desk.

---

## Rules from the Desk (Regulations)

| Rule                              | Unlock Condition          | Effect |
|-----------------------------------|---------------------------|--------|
| Keep the Sabbath                  | Chapel built              | Morale and discipline boost if observed; penalties if ignored |
| Rationing                         | Storehouse built          | Toggle. Food satisfaction capped; less food distributed |
| He Who Does Not Work, Shall Not Eat | Watch/Jail built       | Idle colonists receive reduced or no rations (historical Smith rule) |

---

## Expeditions
Expeditions reveal fog, unlock mechanics, and carry risk.

- Movement uses real colonist speeds. Forest travel is slow; waterline/coastal travel is faster (historical preference for boats).
- Parties pause to eat when hungry (campfire animation).
- Player must provision the party; Advice button gives an estimate.
- Instead of free party size, player chooses from three prepared options with different risk/reward profiles.
- Once half provisions are used or the objective is reached, the party returns along the same path.

**Core Expedition Types**
- **Search along the waterline** → Reveals fishing holes.
- **Column of Smoke** → Unlocks trading and Native visits.
- **Overlanding** → Reveals inland fog of war (higher risk, slower).

Additional trade and diplomatic expeditions become available later.

---

## Buildings

Build window is RCT-style: category tabs, thumbnails, description + cost, “Build” button (greyed out if requirements unmet). Selecting a building and confirming closes the window and shows a placement grid.

**Dismantling**
Takes time. Recovered materials (percentage of original cost) are carried by colonists to the nearest Storehouse or Landing Place. Some structures (Landing Place, Graveyard) cannot be dismantled.

### Starting / Early Buildings

**Landing Place**
- Exists at game start. Cannot be built or removed.
- Ships deposit goods here.
- High spoilage and theft risk.

**Storehouse**
- Unlocked from start.
- Visual barrel stacks outside indicate fill level (1/3, 2/3, full).
- Better preservation and lower theft than Landing Place.
- Inventory grid view (Resident Evil 4 style).
- Tools must be stored here; workers collect axes/rifles before relevant jobs.
*Historical note*: Posthole evidence of a substantial early storehouse near the center of James Fort (~40 × 16 ft).

**Mud-and-Stud Barracks (Bunkhouse)**
- Unlocked from start.
- Houses many men with minimal comfort.
- High disease spread risk.
*Historical note*: Large (~18 × 54 ft) mud-and-stud structure, possibly two stories, housing 20–40 men, abandoned ~1610.

**Cook Fire**
- Unlocked from start.
- Slightly better food quality than raw stores.
- Requires firewood + water. Limited throughput.

**Well**
- Unlocked from start.
- Provides clean water; quality depends on placement. Can silt or become contaminated over time.
*Historical note*: Early square oak-plank wells, some later used as refuse pits.

**Chapel**
- Unlocked from start.
- Radius of effect: improves morale, softens death/disease impact.
- Unlocks “Keep the Sabbath.”
- Assigning a trained Chaplain boosts effects.
*Historical note*: Early crude church (“like a barne”), replaced by a more substantial 60 × 24 ft chapel in 1608; site of Pocahontas–Rolfe marriage in 1614.

**Fishing Stage**
- Unlocked from start.
- Simple wooden platform structure placed along the water near fishing holes
- Output is fresh fish that spoils relatively quickly unless smoked or cooked promptly
- Fish population diminishes if fished too aggressivly and recover seasonally
- Requires fish hooks

**Hunter’s Camp**
- Unlocked from start.
- Rough lean-to with fire pit and drying racks.
- Hunters work a radius; prey populations diminish and recover seasonally. Requires rifles.

**Smokehouse**
- Requires Hunter’s Camp.
- Produces smoked food that resists spoilage and contamination longer.

**Corn Field**
- Unlocked by obtaining Seed Corn via trade.
- Benefits strongly from Native techniques (girdling, improved cultivation).

**Kitchen**
- Unlocked after first Well.
- Higher quality and efficiency than Cook Fires.
- Must be placed within range of a Well.
- Baker profession improves output.
*Historical note*: L-shaped cellar with bread ovens near the first well, likely the “stove” referenced in 1608 accounts.

**Graveyard**
- Unlocks after first death.
- Bodies left in place spread disease and grief and can contaminate nearby food production.
- Assign workers to collect and bury the dead.
*Historical note*: Early burials inside the fort to conceal the death toll from Natives, per Virginia Company instructions.

**Watch House / Jail**
- Helps suppress theft.
- Requires rifles.
- Assigned patrolmen circle storehouses and key areas.
- Unlocks the “He Who Does Not Work…” rule.
(Early version is more “watch post” than full jail; later upgrades possible.)

### Future / Later Buildings
- **Guardhouse** – soldiers and defense.
- **Palisade & Powder Magazine**
- **Blacksmith** – tool repair and production.
- **Bakery**
- **Timber Houses** – for families (after women arrive).
- **Statehouse**
- Improved churches and more substantial dwellings.

---

## Governor Evaluation & Endings
At each supply ship and at the three-year mark the player receives a formal written assessment.
Possible outcomes:
- Continued trust / increased autonomy
- Warnings and reduced support
- Recall / firing (game over)
- Prestigious success (stable colony, high reputation, Company praise)

Desertion, mass death, total breakdown of order, or catastrophic Native war all damage reputation heavily.

---

## Additional Systems (Recommended)
- **Seasonal calendar** with explicit effects on disease, crops, travel, and Native activity.
- **Fire risk** and the historical January 1608 fire as a possible event in the Jamestown scenario.
- **Tool durability** and blacksmith dependency.
- **Individual colonist thoughts and social graph** (friends, grievances).
- **Tutorial / advice pacing** that teaches systems through the Desk and toasts rather than long walls of text.
- **Difficulty options** and accessibility settings (UI scale, color-blind support, etc.).

---

## Historical Grounding Notes
Many building descriptions and dimensions draw directly from Jamestown Rediscovery archaeology and contemporary accounts (Smith, Strachey, etc.). The design intentionally abstracts and dramatizes for gameplay while remaining recognizable to players familiar with the period. Native techniques (girdling, weirs, corn cultivation) are presented as valuable knowledge the English needed to learn.

---

*Document status: Consolidated final draft incorporating original design, historical review, and systems expansions (copper scarcity, governor reputation/evaluation, desertion).*
*Ready for implementation prioritization and playtesting.*
