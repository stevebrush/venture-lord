extends CanvasLayer
## The panels around the map. Shows the colony's state and passes on what the
## player asks for. Never changes the sim itself.

signal speed_chosen(speed: int)
signal zoomed(by: int)  ## 1 is closer.
signal news_followed(entry: Dictionary)  ## The player wants to see what some news is about.
signal raid_shown  ## The player wants to see where the raiders are.
signal build_toggled
signal rank_asked  ## The player wants to know what the next rank takes.
signal roads_toggled
signal building_chosen(kind: String)
signal building_turned
## The engineer is to work out how to build this.
signal study_chosen(kind: String)
## The player wants to see a building that is already in the colony.
signal building_opened(id: int)
signal rations_cut(on: bool)
signal sabbath_ruled(keep: bool)
signal idle_ruled(on: bool)
signal drill_ruled(on: bool)
signal lumber_loaded(count: int)
signal boards_loaded(count: int)
signal desk_toggled
signal menu_opened
signal people_toggled
signal explore_toggled
signal stores_toggled

enum Tool { LOOK, BUILD, WALL, HOGS, ROAD }

const Roads := preload("res://scripts/sim/roads.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildWindow := preload("res://scripts/view/build_window.gd")
const BuildingWindow := preload("res://scripts/view/building_window.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const MessageBar := preload("res://scripts/view/message_bar.gd")
const NewsWords := preload("res://scripts/view/news_words.gd")
const FloatWindow := preload("res://scripts/view/float_window.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const OverviewMap := preload("res://scripts/view/overview_map.gd")
const JournalWindow := preload("res://scripts/view/journal_window.gd")
const Story := preload("res://scripts/sim/story.gd")
const RankWindow := preload("res://scripts/view/rank_window.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const ChapterWindow := preload("res://scripts/view/chapter_window.gd")
const EndingWindow := preload("res://scripts/view/ending_window.gd")
const EvaluationWindow := preload("res://scripts/view/evaluation_window.gd")
const ExploreWindow := preload("res://scripts/view/explore_window.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const FireWindow := preload("res://scripts/view/fire_window.gd")
const Research := preload("res://scripts/sim/research.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const ShipWindow := preload("res://scripts/view/ship_window.gd")
const SeedWindow := preload("res://scripts/view/seed_window.gd")
const DismantleWindow := preload("res://scripts/view/dismantle_window.gd")
const SpoilageWindow := preload("res://scripts/view/spoilage_window.gd")
const StoresWindow := preload("res://scripts/view/stores_window.gd")
const RoadWindow := preload("res://scripts/view/road_window.gd")
const PalisadeWindow := preload("res://scripts/view/palisade_window.gd")
const WallMenu := preload("res://scripts/view/wall_menu.gd")
const TradeWindow := preload("res://scripts/view/trade_window.gd")
const WarningWindow := preload("res://scripts/view/warning_window.gd")
const War := preload("res://scripts/sim/war.gd")
const WarWindow := preload("res://scripts/view/war_window.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const WelcomeWindow := preload("res://scripts/view/welcome_window.gd")
const PersonWindow := preload("res://scripts/view/person_window.gd")
const ObjectivesView := preload("res://scripts/view/objectives_view.gd")
const RankBanner := preload("res://scripts/view/rank_banner.gd")
const NeedToggles := preload("res://scripts/view/need_toggles.gd")
const PlaceWindow := preload("res://scripts/view/place_window.gd")
const PeopleWindow := preload("res://scripts/view/people_window.gd")
const DeskWindow := preload("res://scripts/view/desk_window.gd")
const MenuWindow := preload("res://scripts/view/menu_window.gd")
const DevPanel := preload("res://scripts/view/dev_panel.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Ticker := preload("res://scripts/view/ticker.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Food := preload("res://scripts/sim/food.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Health := preload("res://scripts/sim/health.gd")
const Morale := preload("res://scripts/sim/morale.gd")

const SPEEDS := {0: "Pause", 1: "1×", 5: "5×", 10: "10×"}
const SPEED_SIZE := Vector2(40, 24)
const SPEED_KEYS := {0: "Stop the clock, or start it again (~ or Space)", 1: "Normal speed (1)", 5: "Faster (2)", 10: "Fastest (3)"}
const TOOL_HINTS := {
	Tool.LOOK: "Click a building or jobsite for details.",
	Tool.BUILD: "Click where it should go. Hold Shift to place more. Right-click to stop.",
	Tool.WALL: "",
	Tool.HOGS: "Click the ground they should clear. Right-click to stop.",
	Tool.ROAD: "",
}
const MESSAGE_SECONDS := 4.0
const NEWS_BOTTOM := -44.0  ## Just above the bar, clear of the windows' titles.
const COUNT_PICTURE := 26.0
const FIGHT_TOP := 62.0
const SIDE_WIDTH := 230.0  ## Of each end of the bottom bar.
const DEV_POSITION := Vector2(12, 52)

var window: BuildingWindow
var build: BuildWindow
var palisade: PalisadeWindow
var road := RoadWindow.new()
var wall_menu: WallMenu
var stores: StoresWindow
var desk: DeskWindow
var menu: MenuWindow
var people: PeopleWindow
var person: PersonWindow  ## Whoever was clicked on the map.
var overview: OverviewMap
var needs: NeedToggles  ## Round the small map.
var placing := PlaceWindow.new()
var trade: TradeWindow
var welcome: WelcomeWindow
var warning: WarningWindow
var fire: FireWindow
var war: WarWindow
var _fight: PanelContainer  ## How a fight is going, while there is one.
var _fight_line: Label
var evaluation: EvaluationWindow
var ending: EndingWindow
var chapter: ChapterWindow
var rank: RankWindow
var journal: JournalWindow
const COUNTS_EVERY := 200  ## Milliseconds.
const RANK_LOOKS := 4  ## Times a day, as it takes a while to work out what a wall protects.
var _counted := -Vector2i.ONE
var _counted_at := -COUNTS_EVERY
var objectives := ObjectivesView.new()
var banner := RankBanner.new()
var _opened_seen := -1  ## How many kinds of building there were when the player last looked at them.
var veil := ColorRect.new()  ## Black over everything but the windows that stop the game.
var is_farewell := false  ## Newport is sailing off, and nothing is to draw the eye from it.
var _rank_seen := -Vector3i.ONE
var _rank := Widgets.label()  ## What the colony is, where it can become more.
var _rank_plate := PanelContainer.new()
var explore: ExploreWindow
var report: ReportWindow
var seeds: SeedWindow
var spoilage: SpoilageWindow
var dismantling := DismantleWindow.new()
var ship: ShipWindow
var dev: DevPanel  ## Null in builds for players.

var _date: Label
var _stores: HBoxContainer
var _counts: Dictionary[String, Label] = {}  ## For each thing counted in the top bar.
var _speed_buttons: Dictionary[int, Button] = {}
var _speeds := HBoxContainer.new()
var _speed := 0
var _is_planning := false
var _build_button: Button
var _roads_button: Button  ## Only where people choose their own work.
var _mood: Label
var _mood_bar: ProgressBar
var _hint: Ticker
var _turn_button: Button
var _raid_button: Button  ## Says that people are being attacked, while everything goes on.
var _under_mouse: Ticker
var _tools: HBoxContainer
var _dev_button: Button

var _stores_button: Button
var _desk_button: Button
var _build_dot: Control  ## Shown while the engineer waits to be asked for something.
var _desk_dot: Control  ## Shown while the advisers have something new to say.
var _people_button: Button
var _wanting := 0  ## Places that need something from the player.
var _explore_button: Button
var _said_on: Dictionary[String, int] = {}  ## The day that the foot of the screen last said each kind of thing.
var messages := MessageBar.new()
var told: Array[Dictionary] = []  ## All the news of late, as news_words.gd gives it.
var _news_seen := 0
var _sim: Colony

var _tool := Tool.LOOK
var _message_left := 0.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Widgets.make_theme()
	add_child(root)
	_make_top_bar(root)
	_make_bottom_bar(root)
	root.add_child(placing)
	veil.color = Color(0, 0, 0, 0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.visible = false
	root.add_child(veil)
	root.add_child(objectives)
	root.move_child(objectives, 0)
	root.add_child(banner)
	overview = OverviewMap.new()
	overview.zoomed.connect(func(by: int) -> void: zoomed.emit(by))
	needs = overview.needs
	root.add_child(overview)
	root.move_child(overview, 0)  # Under every window.
	_make_speeds(root)
	people = PeopleWindow.new()
	people.building_chosen.connect(func(id: int) -> void: building_opened.emit(id))
	root.add_child(people)
	person = PersonWindow.new()
	root.add_child(person)
	stores = StoresWindow.new()
	stores.building_chosen.connect(func(id: int) -> void: building_opened.emit(id))
	root.add_child(stores)
	desk = DeskWindow.new()
	desk.rations_cut.connect(func(on: bool) -> void: rations_cut.emit(on))
	desk.sabbath_ruled.connect(func(keep: bool) -> void: sabbath_ruled.emit(keep))
	desk.idle_ruled.connect(func(on: bool) -> void: idle_ruled.emit(on))
	desk.drill_ruled.connect(func(on: bool) -> void: drill_ruled.emit(on))
	desk.lumber_loaded.connect(func(count: int) -> void: lumber_loaded.emit(count))
	desk.boards_loaded.connect(func(count: int) -> void: boards_loaded.emit(count))
	desk.news_followed.connect(func(entry: Dictionary) -> void: news_followed.emit(entry))
	root.add_child(desk)
	window = BuildingWindow.new()
	root.add_child(window)
	palisade = PalisadeWindow.new()
	root.add_child(palisade)
	root.add_child(road)
	wall_menu = WallMenu.new()
	root.add_child(wall_menu)
	build = BuildWindow.new()
	build.building_chosen.connect(func(kind: String) -> void: building_chosen.emit(kind))
	build.study_chosen.connect(func(kind: String) -> void: study_chosen.emit(kind))
	root.add_child(build)
	explore = ExploreWindow.new()
	root.add_child(explore)
	if OS.is_debug_build():
		dev = DevPanel.new()
		dev.position = DEV_POSITION
		root.add_child(dev)
		_dev_button = Widgets.button("Dev", true)
		_dev_button.tooltip_text = "Testing controls (\\)"
		_dev_button.pressed.connect(toggle_dev)
		_tools.add_child(_dev_button)
	_make_news(root)
	trade = TradeWindow.new()
	root.add_child(trade)
	welcome = WelcomeWindow.new()
	root.add_child(welcome)
	evaluation = EvaluationWindow.new()
	root.add_child(evaluation)
	ending = EndingWindow.new()
	root.add_child(ending)
	chapter = ChapterWindow.new()
	root.add_child(chapter)
	rank = RankWindow.new()
	root.add_child(rank)
	report = ReportWindow.new()
	root.add_child(report)
	ship = ShipWindow.new()
	root.add_child(ship)
	_fight = PanelContainer.new()
	_fight.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_fight.offset_top = FIGHT_TOP
	_fight.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fight_line = Widgets.label()
	_fight.add_child(_fight_line)
	root.add_child(_fight)
	war = WarWindow.new()
	root.add_child(war)
	fire = FireWindow.new()
	root.add_child(fire)
	journal = JournalWindow.new()
	root.add_child(journal)
	warning = WarningWindow.new()
	root.add_child(warning)
	spoilage = SpoilageWindow.new()
	root.add_child(spoilage)
	root.add_child(dismantling)
	seeds = SeedWindow.new()
	root.add_child(seeds)
	menu = MenuWindow.new()
	root.add_child(menu)
	show_tool(Tool.LOOK)
	show_speed(0)


func _process(delta: float) -> void:
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0 and not _hint.is_read():
			_message_left = 0.01
		if _message_left <= 0.0:
			_show_tool_hint()
	people.refresh(delta)


func show_state(sim: Colony) -> void:
	var now := Calendar.season(sim.day())
	if sim.weather.raining:
		now = "Snowing" if Winter.is_snowing(sim) else "Raining"
	elif Winter.is_frost(sim):
		now = "Hard frost"
	elif sim.weather.rain_coming():
		now = "Snow coming" if Winter.is_season(sim) and Calendar.season(sim.day()) == "Winter" else "Rain coming"
	_date.text = "%s  ·  %s" % [Calendar.text(sim.day()), now]
	var counts := _is_time_to_count(sim)
	if counts:
		sim.at_a_glance(func() -> void: _show_counts(sim))
		objectives.show_state(sim)
	objectives.visible = objectives.visible and not is_farewell and not chapter.visible
	person.refresh(sim)
	build.refresh(sim)
	_build_button.set_pressed_no_signal(build.visible or _tool == Tool.BUILD)
	_roads_button.visible = Roads.are_known(sim)
	_roads_button.set_pressed_no_signal(_tool == Tool.ROAD)
	desk.refresh(sim)
	_desk_button.set_pressed_no_signal(desk.visible)
	_desk_dot.visible = desk.has_new_advice(sim)
	_mark_what_is_new(sim)
	_build_button.tooltip_text = "See what can be built (B)%s" % (("\nThere is something new" if sim.picks_work else "\nThe engineer is waiting to be asked for something") if _build_dot.visible else "")
	_desk_button.tooltip_text = "%s%s" % ["Your town, rules and advice (O)" if not Orders.are_given(sim) else "%s, rules and advice (O)" % ("Objectives" if Story.is_told(sim) else "Orders"), "\nYour advisers have something new to say" if _desk_dot.visible else ""]
	stores.refresh(sim)
	_stores_button.set_pressed_no_signal(stores.visible)
	if counts:
		sim.at_a_glance(func() -> void: _show_people(sim))
	_show_exploring(sim)
	_fight.visible = War.stops_the_clock(sim) and not is_telling()
	if _fight.visible:
		_fight_line.text = WarWords.strip(sim)
		_fight.reset_size()
	_raid_button.visible = sim.war.battle != null and sim.war.battle.goes_on
	if _raid_button.visible:
		_raid_button.text = WarWords.under_attack(sim)
	_show_news(sim)
	window.refresh()


## Lumber, food and idle people, by their pictures.
## Counting everyone and everything takes a while in a big town, so while time passes it is only done a few times a second.
func _is_time_to_count(sim: Colony) -> bool:
	var now := Vector2i(sim.tick_count, sim.revision)
	var is_order := now.x == _counted.x and now.y != _counted.y
	if not is_order and Time.get_ticks_msec() - _counted_at < COUNTS_EVERY:
		return false
	_counted = now
	_counted_at = Time.get_ticks_msec()
	return true


func _show_counts(sim: Colony) -> void:
	var left := int(Food.days_of_food(sim))
	var bad := sim.total_bad()
	_count("lumber", maxi(0, Construction.lumber_to_spare(sim)), "Lumber to spare, in loads", false)
	_count("food", sim.total_food(), "Barrels of food, enough for about %s%s" % [
		Widgets.days(left) + "\n" + Widgets.whereabouts(sim, B.FRESH, sim.total_food()),
		"" if bad == 0 else "\nAnother %s gone bad: %s" % ["1 has" if bad == 1 else "%d have" % bad, Widgets.whereabouts(sim, B.ROTTEN.values(), bad)]
	], left < B.WARN_FOOD)
	var now := Vector3i(sim.tick_count * RANK_LOOKS / B.TICKS_PER_DAY, sim.ranked_on.size(), sim.revision)
	if sim.picks_work and now != _rank_seen:
		_rank_seen = now
		var goals := Ranks.goals(sim)
		_rank.text = Widgets.RANKS[Ranks.rank(sim)]
		_rank_plate.tooltip_text = ""
		if not goals.is_empty():
			_rank_plate.tooltip_text = "%s: %d of %d done" % [Widgets.next_rank(sim), goals.filter(func(goal: Ranks.Goal) -> bool: return Ranks.is_met(sim, goal)).size(), goals.size()]
	_rank_plate.visible = sim.picks_work
	var idle := Shifts.idle_and_off(sim)
	var outside := sim.settlers.size() - Housing.housed(sim)
	_count("beds", sim.settlers.size(), "People, and beds. Everyone has one" if outside == 0 else "People, and beds. %s no bed" % ("1 person has" if outside == 1 else "%d people have" % outside), outside > 0)
	_counts["beds"].text = "%d/%d" % [sim.settlers.size(), Housing.beds(sim)]
	_count("idle", idle.x, "People with no work%s" % ("\nAnother %d are between shifts" % idle.y if idle.y > 0 else ""), false)


func _count(what: String, number: int, meaning: String, is_low: bool) -> void:
	_counts[what].text = str(number)
	_counts[what].get_parent().tooltip_text = meaning
	Widgets.tint(_counts[what], Widgets.WAX if is_low else Widgets.INK)


## How people are, and whether anything needs seeing to.
func _show_people(sim: Colony) -> void:
	# If something needs seeing to it opens on the list of jobs.
	_wanting = sim.buildings.filter(func(each: Building) -> bool: return Widgets.is_wanting(sim, each)).size()
	var morale := Morale.average_morale(sim)
	_mood.text = Widgets.sentence(Widgets.mood(morale, Morale.average_spirits(sim)))
	Widgets.fill_bar(_mood_bar, morale / 100.0, 0 if morale >= 55 else (1 if morale >= 30 else 2))


func _show_exploring(sim: Colony) -> void:
	var note := "send a party"
	if not sim.parties.is_empty():
		note = Widgets.journey(sim, sim.parties[0]) if sim.parties.size() == 1 else "%d parties are out" % sim.parties.size()
	elif sim.picks_work:
		note = "who lives here, and sending people to them"
	elif Expedition.Goal.values().all(func(goal: Expedition.Goal) -> bool: return Exploring.has_explored(sim, goal)):
		note = "all explored"
	elif not sim.reports.is_empty():
		note = "more to find"
	_explore_button.text = "Neighbors" if sim.picks_work else "Explore"
	_explore_button.tooltip_text = "%s (X)" % Widgets.sentence(note).trim_suffix(".")
	_explore_button.set_pressed_no_signal(explore.visible)
	explore.refresh()


## Whether a window is up that the player has to answer before anything else.
func is_telling() -> bool:
	return [trade, welcome, report, evaluation, ending, chapter, rank, journal, ship, warning, fire, war, spoilage, dismantling, seeds].any(func(each: Control) -> bool: return each.visible)


## How dark it is over the map, from 0 to 1.
func set_veil(dark: float) -> void:
	veil.color.a = clampf(dark, 0.0, 1.0)
	veil.visible = dark > 0.0


## Tells the player what has happened since the last time.
func _show_news(sim: Colony) -> void:
	_sim = sim
	var fresh := mini(sim.news_count - _news_seen, sim.news.size())
	_news_seen = sim.news_count
	messages.is_held = is_telling()
	messages.is_hidden = is_farewell or chapter.visible
	banner.is_held = is_telling() or is_farewell
	if fresh <= 0:
		return
	if sim.picks_work:
		_show_banner(sim, sim.news.slice(-fresh))
	for entry in NewsWords.of(sim, sim.news.slice(-fresh)):
		told.append(entry)
		if NewsWords.is_message(sim, entry["item"], _said_on):
			_said_on[entry["item"]["kind"]] = sim.day()
			messages.push(entry)
	if told.size() > Colony.MOST_NEWS:
		told = told.slice(-Colony.MOST_NEWS)
	desk.told = told


## A red dot for what has opened since the player last looked at what can be built.
func _mark_what_is_new(sim: Colony) -> void:
	if not sim.picks_work:
		_build_dot.visible = Research.is_idle(sim)
		return
	if _opened_seen < 0 or _opened_seen > sim.opened.size():
		_opened_seen = sim.opened.size()
	_build_dot.visible = sim.opened.size() > _opened_seen
	if build.visible and _build_dot.visible:  # They keep their dots until it is closed.
		build.fresh.append_array(sim.opened.slice(_opened_seen))
		_opened_seen = sim.opened.size()
		_build_dot.hide()
	elif not build.visible:
		build.fresh.assign(sim.opened.slice(_opened_seen))


## What the colony has become, or only what is new to build.
func _show_banner(sim: Colony, items: Array[Dictionary]) -> void:
	var title := ""
	var kinds := 0
	for item in items:
		if item["kind"] == "ranked" and int(item["rank"]) < Ranks.Rank.CHARTERED:  # That one is an ending.
			title = NewsWords.ranked(item)
		elif item["kind"] == "can_build":
			kinds += item["kinds"].size()
			title = "New to build" if title == "" else title
	if title != "":
		banner.say(title, "" if kinds == 0 else "1 new building" if kinds == 1 else "%d new buildings" % kinds)


## All that the news at the bottom says, or is about to.
func news_text() -> String:
	return messages.text()


## Brings the testing controls up to date, if there are any.
func show_dev(sim: Colony, can_finish: bool) -> void:
	if dev != null:
		dev.refresh(sim, can_finish)
		_dev_button.set_pressed_no_signal(dev.visible)


func toggle_people(sim: Colony) -> void:
	if people.visible:
		people.hide()
	else:
		if _wanting > 0:
			people.show_jobs()
		people.open(sim)
	_people_button.set_pressed_no_signal(people.visible)


func toggle_dev() -> void:
	if dev != null:
		dev.visible = not dev.visible


func show_speed(speed: int) -> void:
	_speed = speed
	for each in _speed_buttons:
		_speed_buttons[each].set_pressed_no_signal(each == (0 if _is_planning else speed))


## The clock waits while the player chooses what to build and where, whatever its speed is set to.
func show_planning(is_planning: bool) -> void:
	if is_planning == _is_planning:
		return
	_is_planning = is_planning
	for each in _speed_buttons:
		_speed_buttons[each].disabled = is_planning
		_speed_buttons[each].tooltip_text = "Everything waits while you build" if is_planning else SPEED_KEYS[each]
	show_speed(_speed)


## `can_turn` is whether what is being placed can be turned round.
func show_tool(tool: Tool, can_turn := false) -> void:
	_tool = tool
	_turn_button.visible = can_turn
	_message_left = 0.0
	_show_tool_hint()


## Shows why something couldn't be done.
func show_problem(text: String) -> void:
	_message_left = MESSAGE_SECONDS
	_show_hint(text, Widgets.WAX)


func show_note(text: String) -> void:
	_message_left = MESSAGE_SECONDS
	_show_hint(text, Widgets.INK)


## For a game that has been loaded: what it has told the player already isn't news.
func skip_news(sim: Colony) -> void:
	_sim = sim
	_news_seen = sim.news_count
	told = NewsWords.of(sim, sim.news)
	desk.told = told
	messages.clear()


## Only while there is nothing more important to say.
func show_under_mouse(text: String) -> void:
	_under_mouse.text = text
	var is_busy := _message_left > 0.0 or _tool != Tool.LOOK
	_hint.visible = is_busy
	_under_mouse.visible = (not is_busy or _tool in [Tool.BUILD, Tool.WALL, Tool.HOGS]) and not placing.visible and not road.visible


func _show_tool_hint() -> void:
	var text: String = TOOL_HINTS[_tool]
	_show_hint(text, Widgets.INK)


func _show_hint(text: String, color: Color) -> void:
	_hint.text = text
	_hint.tint(color)


# --- Making the panels -------------------------------------------------------


func _make_top_bar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	_tools = row
	_build_button = _add_tool("Build", func() -> void: build_toggled.emit())
	_build_dot = Widgets.dot(_build_button)
	_roads_button = _add_tool("Roads", func() -> void: roads_toggled.emit())
	_roads_button.tooltip_text = "Draw roads, or remove them (R)"
	_people_button = _add_tool("People", func() -> void: people_toggled.emit())
	_people_button.tooltip_text = "Everyone, what they think and where they work (P)"
	_stores_button = _add_tool("Stores", func() -> void: stores_toggled.emit())
	_stores_button.tooltip_text = "Goods, and everything that is built (G)"
	_explore_button = _add_tool("Explore", func() -> void: explore_toggled.emit())
	_desk_button = _add_tool("Desk", func() -> void: desk_toggled.emit())
	_desk_dot = Widgets.dot(_desk_button)
	row.add_child(Widgets.gap())
	var wood := StyleBoxFlat.new()
	wood.bg_color = OverviewMap.WOOD
	wood.set_corner_radius_all(3)
	wood.content_margin_left = 16.0
	wood.content_margin_right = 16.0
	_rank_plate.add_theme_stylebox_override("panel", wood)
	_rank_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rank_plate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_rank_plate.mouse_entered.connect(func() -> void: wood.bg_color = OverviewMap.WOOD.lightened(0.12))
	_rank_plate.mouse_exited.connect(func() -> void: wood.bg_color = OverviewMap.WOOD)
	_rank_plate.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			rank_asked.emit()
	)
	_rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Widgets.tint(_rank, Widgets.PARCHMENT)
	_rank_plate.add_child(_rank)
	row.add_child(_rank_plate)
	row.add_child(Widgets.gap())
	_stores = HBoxContainer.new()
	_stores.add_theme_constant_override("separation", 22)
	row.add_child(_stores)
	for what: String in ["lumber", "food", "idle", "beds"]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		_stores.add_child(pair)
		var image := Widgets.picture()
		image.custom_minimum_size = Vector2.ONE * COUNT_PICTURE
		image.texture = InventoryView.picture(B.Good.FOOD) if what == "food" else Widgets.icon(what)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(image)
		_counts[what] = Widgets.label()
		pair.add_child(_counts[what])
	row.add_child(Widgets.gap())
	var menu_button := Widgets.button("Menu")
	menu_button.tooltip_text = "Save, load or leave (Esc)"
	menu_button.pressed.connect(func() -> void: menu_opened.emit())
	row.add_child(menu_button)


## How fast the clock runs, right above the small map.
func _make_speeds(root: Control) -> void:
	_speeds.add_theme_constant_override("separation", 4)
	_speeds.alignment = BoxContainer.ALIGNMENT_END
	_speeds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_speeds)
	root.move_child(_speeds, 0)  # Under every window, as the map is.
	for speed: int in SPEEDS:
		var button := Widgets.button(SPEEDS[speed], true)
		button.add_theme_font_size_override("font_size", 12)
		button.custom_minimum_size = SPEED_SIZE
		button.pressed.connect(func() -> void: speed_chosen.emit(speed))
		button.tooltip_text = SPEED_KEYS[speed]
		_speeds.add_child(button)
		_speed_buttons[speed] = button
	overview.item_rect_changed.connect(_put_speeds)
	_speeds.minimum_size_changed.connect(_put_speeds)


## What the small map and the buttons over it cover.
func corner() -> Rect2:
	return overview.get_global_rect().merge(_speeds.get_global_rect())


func _put_speeds() -> void:
	_speeds.reset_size()
	_speeds.position = Vector2(overview.position.x + overview.size.x - _speeds.size.x, overview.position.y - _speeds.size.y - 4.0)
	FloatWindow.corner = corner()


func _add_tool(text: String, action: Callable) -> Button:
	var button := Widgets.button(text, true)
	button.pressed.connect(action)
	_tools.add_child(button)
	return button


## The colony's mood, what is going on under the mouse, and the date.
func _make_bottom_bar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var left := HBoxContainer.new()
	left.custom_minimum_size.x = SIDE_WIDTH
	row.add_child(left)
	_mood = Widgets.label()
	_mood.custom_minimum_size.x = 88
	left.add_child(_mood)
	_mood_bar = Widgets.bar()
	_mood_bar.custom_minimum_size.x = 110
	_mood_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mood_bar.tooltip_text = "How happy people are, all together. In high spirits, they work up to %d%% faster and fall sick less" % B.SPIRITS_MOST
	left.add_child(_mood_bar)
	_hint = Ticker.new()
	_under_mouse = Ticker.new()
	_under_mouse.tint(Widgets.INK_FADED)
	for line: Ticker in [_hint, _under_mouse]:
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(line)
	_date = Widgets.label()
	_date.custom_minimum_size.x = SIDE_WIDTH
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_date)


func _make_news(root: Control) -> void:
	var low := VBoxContainer.new()  # With the button to turn a building under any news.
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.grow_horizontal = Control.GROW_DIRECTION_BOTH
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	low.offset_top = NEWS_BOTTOM
	low.offset_bottom = NEWS_BOTTOM
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(low)
	messages.can_show = func(entry: Dictionary) -> bool: return NewsWords.can_show(_sim, entry)
	messages.followed.connect(func(entry: Dictionary) -> void: news_followed.emit(entry))
	low.add_child(messages)
	_raid_button = Widgets.button("")
	_raid_button.tooltip_text = "Show me"
	_raid_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Widgets.tint(_raid_button, Widgets.WAX)
	_raid_button.pressed.connect(func() -> void: raid_shown.emit())
	_raid_button.hide()
	low.add_child(_raid_button)
	_turn_button = Widgets.button("Turn it round (R)")
	_turn_button.tooltip_text = "Turn the building a quarter of the way round"
	_turn_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_turn_button.pressed.connect(func() -> void: building_turned.emit())
	_turn_button.hide()
	low.add_child(_turn_button)
