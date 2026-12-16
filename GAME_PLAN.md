# Venture Lord — Game Plan

> Working title. Other candidates: *A True Relation*, *The Next Supply*, *The Starving Time*.

## Concept

A colony survival sim set in early English North America (1580s–1620s). You are the leader of a new colony: 100 colonists, a store of supplies, a plot of land, and orders from investors back in England. Your job is to keep the colony alive until the next supply ship arrives.

When the ship arrives, you write a report to England. That report decides what comes on the next ship: more colonists, supplies, investment, or a replacement for you.

**Pillars**
- **Uncertainty:** you never know exactly when the ship will come.
- **Hard trade-offs:** every choice costs something (food vs. morale, safety vs. profit, honesty vs. support).
- **Delayed consequences:** what you report and how you treat your neighbors comes back months later.

## Core Loop

1. **Arrive.** Choose a site, unload colonists and stores.
2. **Survive the cycle.** Assign labor, set policies, manage food, handle events, deal with neighbors and threats.
3. **Ship arrives.** Write the report to England (what to emphasize, what to hide, what to request).
4. **England responds.** The next ship's cargo, colonists, orders and your title change based on the report and your backers' satisfaction.
5. Repeat. Each supply cycle is a chapter.

## Systems

### 1. The Supply Ship Deadline
- **Arrival window, not a date.** e.g. "expected between days 90 and 140." Narrows as news comes in (fishing boat sightings, rumors).
- **Delays with warning signs.** Storms, war with Spain (the 1588 Armada stranded Roanoke), a backer losing interest. Telegraph them ("Letters speak of Spanish fleets massing") so the player can react.
- **Spoilage and pests.** Stores decay; rats can destroy grain (Jamestown, 1609). Storage buildings and guards matter.

### 2. The Report to England (signature mechanic)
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
- **Site-based sickness.** Brackish water and swampy ground cause steady deaths (Jamestown). Site choice matters on day one.

### 4. Laws and Policies (toggles with costs)
- **Rations:** full / reduced / starvation — food vs. morale and health.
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
- **Interpreters as key characters.** Figures like Manteo, or exchanged boys at Jamestown, unlock diplomacy; losing one shuts it down.
- **Long memory.** Coercion works short term and poisons relations for years. A choice like Lane's preemptive attack on Wingina should echo for the rest of the game.
- **Diplomatic actions:** gifts, envoys, exchanging people to learn languages, alliances against a rival people.

### 7. The Spanish Threat
- **Spanish Attention meter.** Rises with privateering, visible coastal forts, and boastful reports. High attention brings a ship looking for you.
- **Fight or hide.** Lookouts at the inlet, fortifications, relocating inland, dousing fires and going quiet.
- **Privateering** as high risk / high reward. A captured prize thrills investors and draws Spain.

### 8. Exploration
Send parties inland for ore, a passage to the Pacific, a better site or new contacts. They're gone for weeks, leave the colony short-handed, and return with event cards — great finds, disasters, or nobody comes back.

## Win / Lose States
**Losses (each a distinct ending):**
- Starvation or disease wipes out the colony.
- **Abandonment:** a passing fleet offers a ride home and the colonists vote to take it (Lane's men with Drake, 1586).
- Mutiny, or recall to England in disgrace.
- **Vanished colony:** the ship is late and the colonists move inland on their own; the arriving ship finds only what they carved on a post.

**Wins:**
- Self-sufficiency — no longer dependent on supply ships.
- A profitable commodity (e.g. tobacco).

## Structure and Replayability
- **Historical scenarios as difficulty presets:**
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
**Goal:** answer the first prototype question: is waiting for the ship tense on its own?

- **Project setup:** create the Godot 4.8 project (GL Compatibility) and update CLAUDE.md's Commands and Layout sections to match.
- **Placeholder isometric map:** a `TileMapLayer` with 2:1 tiles and a small coastal plot (about 40×40) of grass, forest, water and marsh, drawn as generated placeholder diamonds. `Camera2D` with pan and stepped zoom.
- **Simulation slice** (`scripts/sim/`):
  - 100 colonists as data (name, class, health).
  - Food store with daily consumption by ration level, plus spoilage.
  - Labor split between farming, fishing and foraging, with simple daily yields that vary by season.
  - Ship arrival window that narrows as time passes and can slip.
  - Sickness and death from hunger.
- **Player commands:** set ration level, set labor split, pause and change speed.
- **View:** colonists as placeholder sprites moving between work sites; HUD showing the day, days of food left, the ship window and deaths.
- **End states:** the ship arrives (a plain summary screen stands in for the report) or the colony starves.
- **Tests:** same seed gives the same result; ration math; ship window narrowing and slipping; starvation.
- **Balance runner** (`tools/`): runs many seeds headless with a fixed strategy and prints survival rate and average deaths.

**Done when:** one full supply cycle plays end to end in 10–15 minutes, and the balance runner shows the default strategy sometimes fails.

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

## Open Questions
- Real-time with pause, or turn-based days/weeks? (The fixed-tick sim supports either.)
- How fictional vs. historical: real names and places, or inspired-by?
- Final title.
