extends CanvasLayer
## The panels around the map. Shows the colony's state and passes on what the
## player asks for. Never changes the sim itself.

signal speed_chosen(speed: int)
signal zoomed(by: int)  ## 1 is closer.
signal raid_shown  ## The player wants to see where the raiders are.
signal build_toggled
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

enum Tool { LOOK, BUILD, WALL, HOGS }

const Shifts := preload("res://scripts/sim/shifts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildWindow := preload("res://scripts/view/build_window.gd")
const BuildingWindow := preload("res://scripts/view/building_window.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const OverviewMap := preload("res://scripts/view/overview_map.gd")
const RankWindow := preload("res://scripts/view/rank_window.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const EndingWindow := preload("res://scripts/view/ending_window.gd")
const EvaluationWindow := preload("res://scripts/view/evaluation_window.gd")
const ExploreWindow := preload("res://scripts/view/explore_window.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const FireWindow := preload("res://scripts/view/fire_window.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Research := preload("res://scripts/sim/research.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const ShipWindow := preload("res://scripts/view/ship_window.gd")
const SeedWindow := preload("res://scripts/view/seed_window.gd")
const SpoilageWindow := preload("res://scripts/view/spoilage_window.gd")
const StoresWindow := preload("res://scripts/view/stores_window.gd")
const PalisadeWindow := preload("res://scripts/view/palisade_window.gd")
const WallMenu := preload("res://scripts/view/wall_menu.gd")
const TradeWindow := preload("res://scripts/view/trade_window.gd")
const WarningWindow := preload("res://scripts/view/warning_window.gd")
const War := preload("res://scripts/sim/war.gd")
const WarWindow := preload("res://scripts/view/war_window.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const WelcomeWindow := preload("res://scripts/view/welcome_window.gd")
const PersonWindow := preload("res://scripts/view/person_window.gd")
const NeedToggles := preload("res://scripts/view/need_toggles.gd")
const PlaceWindow := preload("res://scripts/view/place_window.gd")
const PeopleWindow := preload("res://scripts/view/people_window.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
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
const SPEED_KEYS := {0: "Stop the clock, or start it again (~ or Space)", 1: "Normal speed (1)", 5: "Faster (2)", 10: "Fastest (3)"}
const TOOL_HINTS := {
	Tool.LOOK: "Click a building or jobsite for details.",
	Tool.BUILD: "Click where it should go. Right-click to stop.",
	Tool.WALL: "",
	Tool.HOGS: "Click the ground they should clear. Right-click to stop.",
}
## News from the fields, and whether it is bad.
const FIELD_NEWS := {
	"plant": false, "plant_soon": true, "plant_late": true, "ripe": false, "harvest": false,
	"sow": false, "sow_missed": true, "frost_soon": true, "frost": true,
}
const MESSAGE_SECONDS := 4.0
const NEWS_SECONDS := 8.0  ## Real ones, however fast the game goes.
const NEWS_MOST := 5  ## Things told at once.
const ZOOM_AT := Vector2(12.0, -50.0)  ## From the bottom left corner of the screen.
const ZOOM_BUTTON := 34.0
const NEWS_BOTTOM := -44.0  ## Just above the bar, clear of the windows' titles.
const COUNT_PICTURE := 26.0
const FIGHT_TOP := 62.0
const SIDE_WIDTH := 230.0  ## Of each end of the bottom bar.
const DEV_POSITION := Vector2(12, 52)

var window: BuildingWindow
var build: BuildWindow
var palisade: PalisadeWindow
var wall_menu: WallMenu
var stores: StoresWindow
var desk: DeskWindow
var menu: MenuWindow
var people: PeopleWindow
var person: PersonWindow  ## Whoever was clicked on the map.
var overview: OverviewMap
var needs := NeedToggles.new()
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
var rank: RankWindow
const RANK_LOOKS := 4  ## Times a day, as it takes a while to work out what a wall protects.
var _rank_seen := -Vector3i.ONE
var _rank: Button  ## What the colony is, where it can become more.
var explore: ExploreWindow
var report: ReportWindow
var seeds: SeedWindow
var spoilage: SpoilageWindow
var ship: ShipWindow
var dev: DevPanel  ## Null in builds for players.

var _date: Label
var _stores: HBoxContainer
var _counts: Dictionary[String, Label] = {}  ## For each thing counted in the top bar.
var _speed_buttons: Dictionary[int, Button] = {}
var _speed := 0
var _is_planning := false
var _build_button: Button
var _map_button: Button
var _mood: Label
var _mood_bar: ProgressBar
var _hint: Ticker
var _turn_button: Button
var _raid_button: Button  ## Says that people are being attacked, while everything goes on.
var _zoom_buttons: Dictionary[int, Button] = {}  ## By which way each goes.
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
var _news: PanelContainer
var _news_lines: VBoxContainer  ## A label for each thing told, with the oldest at the top.
var _news_left: Array[float] = []  ## How long each of them stays.
var _news_seen := 0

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
	overview = OverviewMap.new()
	overview.hide()
	root.add_child(overview)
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
	root.add_child(desk)
	window = BuildingWindow.new()
	root.add_child(window)
	palisade = PalisadeWindow.new()
	root.add_child(palisade)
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
	_make_zoom(root)
	trade = TradeWindow.new()
	root.add_child(trade)
	welcome = WelcomeWindow.new()
	root.add_child(welcome)
	evaluation = EvaluationWindow.new()
	root.add_child(evaluation)
	ending = EndingWindow.new()
	root.add_child(ending)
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
	warning = WarningWindow.new()
	root.add_child(warning)
	spoilage = SpoilageWindow.new()
	root.add_child(spoilage)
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
	for i in range(_news_left.size() - 1, -1, -1):
		_news_left[i] -= delta
		if _news_left[i] <= 0.0:
			_drop_news(i)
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
	_show_counts(sim)
	person.refresh(sim)
	build.refresh(sim)
	_build_button.set_pressed_no_signal(build.visible or _tool == Tool.BUILD)
	desk.refresh(sim)
	_desk_button.set_pressed_no_signal(desk.visible)
	_desk_dot.visible = desk.has_new_advice(sim)
	_build_dot.visible = Research.is_idle(sim)
	_build_button.tooltip_text = "See what can be built (B)%s" % ("\nThe engineer is waiting to be asked for something" if _build_dot.visible else "")
	_desk_button.tooltip_text = "Orders, rules and advice (O)%s" % ("\nYour advisers have something new to say" if _desk_dot.visible else "")
	stores.refresh(sim)
	_stores_button.set_pressed_no_signal(stores.visible)
	_show_people(sim)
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
func _show_counts(sim: Colony) -> void:
	var left := int(Food.days_of_food(sim))
	var bad := sim.total_bad()
	_count("lumber", maxi(0, Construction.lumber_to_spare(sim)), "Lumber to spare, in loads", false)
	_count("food", sim.total_food(), "Barrels of food, enough for about %s%s" % [
		Widgets.days(left) + "\n" + Widgets.whereabouts(sim, B.FRESH, sim.total_food()),
		"" if bad == 0 else "\nAnother %s gone bad: %s" % ["1 has" if bad == 1 else "%d have" % bad, Widgets.whereabouts(sim, B.ROTTEN.values(), bad)]
	], left < B.WARN_FOOD)
	_rank.visible = sim.picks_work
	var now := Vector3i(sim.tick_count * RANK_LOOKS / B.TICKS_PER_DAY, sim.ranked_on.size(), sim.revision)
	if sim.picks_work and now != _rank_seen:
		_rank_seen = now
		var goals := Ranks.goals(sim)
		_rank.text = Widgets.RANKS[Ranks.rank(sim)]
		_rank.tooltip_text = "You have your charter" if goals.is_empty() else "%s: %d of %d done" % [Widgets.next_rank(sim), goals.filter(func(goal: Ranks.Goal) -> bool: return Ranks.is_met(sim, goal)).size(), goals.size()]
	var idle := Shifts.idle_and_off(sim)
	_count("idle", idle.x, "People with no work%s" % ("\nAnother %d are between shifts" % idle.y if idle.y > 0 else ""), false)


func _count(what: String, number: int, meaning: String, is_low: bool) -> void:
	_counts[what].text = str(number)
	_counts[what].get_parent().tooltip_text = meaning
	Widgets.tint(_counts[what], Widgets.WAX if is_low else Widgets.INK)


## How people are, and whether anything needs seeing to.
func _show_people(sim: Colony) -> void:
	var hungry := Food.count_hungry(sim)
	# Red when something needs seeing to, and then it opens on the list of jobs.
	_wanting = sim.buildings.filter(func(each: Building) -> bool: return Widgets.is_wanting(sim, each)).size()
	_people_button.text = "People" if _wanting == 0 else "People (%d)" % _wanting
	_people_button.tooltip_text = "Everyone, what they think and where they work (P)"
	if _wanting > 0:
		_people_button.tooltip_text += "\n%s" % ("1 place needs something" if _wanting == 1 else "%d places need something" % _wanting)
	var sick := Health.count_sick(sim)
	if hungry > 0:
		_people_button.text = "People: %d hungry" % hungry
	elif sick > 0:
		_people_button.text = "People: %d sick" % sick
	var morale := Morale.average_morale(sim)
	_mood.text = Widgets.sentence(Widgets.mood(morale, Morale.average_spirits(sim)))
	Widgets.fill_bar(_mood_bar, morale / 100.0, 0 if morale >= 55 else (1 if morale >= 30 else 2))
	Widgets.tint(_people_button, Widgets.WAX if hungry + sick + _wanting > 0 else Widgets.INK)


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
	return [trade, welcome, report, evaluation, ending, rank, ship, warning, fire, war, spoilage, seeds].any(func(each: Control) -> bool: return each.visible)


## Tells the player what has happened since the last time.
func _show_news(sim: Colony) -> void:
	var fresh := mini(sim.news_count - _news_seen, sim.news.size())
	_news_seen = sim.news_count
	if fresh <= 0:
		return
	var died: Dictionary[String, Array] = {}  ## What of, to who.
	var lines: Array[String] = []
	var bad := false
	for item: Dictionary in sim.news.slice(-fresh):
		if item["kind"] == "death":
			died.get_or_add(item["of"], []).append(item["name"])
		elif item["kind"] == "sick":
			lines.append("%s has fallen sick from %s. The sick get little done." % [item["name"], Widgets.CAUSES[item["of"]]])
			bad = true
		elif item["kind"] == "sniped":
			lines.append(WarWords.sniped(item))
			bad = true
		elif item["kind"] == "raid":
			lines.append(WarWords.raid(sim))
			bad = true
		elif item["kind"] == "raided":
			lines.append(WarWords.raided(sim, item["result"]))
			bad = true
		elif item["kind"] == "peace":
			lines.append("There is peace again with the %s." % item["name"])
		elif item["kind"] == "word_kept":
			lines.append(WarWords.word_kept(item))
		elif item["kind"] == "town_rebuilt":
			lines.append("There is smoke again where the town of the %s was. They have built it up." % item["name"])
		elif item["kind"] == "boat":
			lines.append("The shallop is put together, and lies by the landing place. It can go along the shore, or up a river.")
		elif item["kind"] == "theft":
			lines.append("A barrel of food has gone from the %s. Nobody saw who took it." % item["store"].to_lower())
			bad = true
		elif item["kind"] == "caught":
			lines.append("The watch caught %s stealing from the %s, and had the thief whipped." % [item["name"], item["store"].to_lower()])
		elif item["kind"] == "deserted":
			var took: String = {B.Good.AXE: ", taking an axe", B.Good.MUSKET: ", taking a fowling piece", B.Good.HOOKS: ", taking fish hooks"}.get(item["took"], "")
			lines.append("%s has run off to the %s%s. They will hear how things are with us." % [item["name"], item["to"], took])
			bad = true
		elif item["kind"] == "fished_out":
			lines.append("The fish at the %s are gone, and its people are idle. They will come back in time." % item["name"].to_lower())
			bad = true
		elif item["kind"] == "hard_frost":
			lines.append("A hard frost has set in, with snow.")
			if item["exposed"] > 0:
				lines[-1] += " %s with no roof or no fire tonight." % ("One person is" if item["exposed"] == 1 else "%d people are" % item["exposed"])
				bad = true
		elif item["kind"] == "fish_found":
			lines.append("There are fish in the water out there. A new fishing spot is on the map." if item["count"] == 1 else "There are fish in the water out there. %d new fishing spots are on the map." % item["count"])
		elif item["kind"] == "run_begins":
			lines.append([
				"A few sturgeon have come in this year, not many.", "The river is full of sturgeon." if not sim.picks_work else "The sturgeon are running.",
				"The water is alive with sturgeon, more than anyone has ever seen.",
			][item["size"]])
		elif item["kind"] == "run_ends":
			lines.append("The sturgeon have gone. Your fishers are back to their usual catch.")
		elif item["kind"] == "fish_leave":
			lines.append("The fish have gone, and your fishers are idle.")
			bad = true
		elif item["kind"] == "fish_return":
			lines.append("The fish are back. Your fishing stages can be worked again.")
		elif item["kind"] == "fowl_come":
			lines.append([
				"A few geese and ducks have come down on the marshes and creeks. There are not many this year.",
				"Geese and ducks have come down on the marshes and creeks, thousands of them.",
				"Geese and ducks darken the sky, and cover every marsh and creek. Nobody has seen so many.",
			][item["size"]])
		elif item["kind"] == "short_handed":
			lines.append("The %s has %s, and nobody idle will take the places of the dead." % [String(item["name"]).to_lower(), "nobody left" if item["left"] == 0 else "only %d of its %d people left" % [item["left"], item["of"]]])
			bad = true
		elif item["kind"] == "graves_full":
			lines.append("The graveyard is full. Its crew are idle.")
		elif item["kind"] == "fowl_leave":
			lines.append("The geese are flying north, and the marshes are quiet.")
		elif item["kind"] == "catch_bad":
			lines.append("More fish and venison is coming in than your cooks can use, and it is going bad. %s" % ("The smokehouse can't keep up." if item["has_smokehouse"] else ("A smokehouse would keep it." if Research.is_known(sim, Defs.SMOKEHOUSE) else "")))
			bad = true
		elif item["kind"] == "rats":
			lines.append("The %s is infested with rats. They eat %s.%s" % [item["name"].to_lower(), Widgets.weekly(item["weekly"]), " Only another storehouse, to share the food with, will thin them out." if sim.picks_work else ""])
			bad = true
		elif item["kind"] == "hunted_out":
			lines.append("There are no deer left near the %s, and its hunters are idle." % item["name"].to_lower())
			bad = true
		elif item["kind"] == "saw_dead":
			lines.append("The %s saw your dead lying unburied, and think you the weaker for it." % item["name"])
			bad = true
		elif item["kind"] == "going_round":
			var where := "camped by the %s" if item["is_out"] else "in the %s"
			lines.append("%s has caught it from the sick %s. It is going round." % [item["name"], where % item["home"].to_lower()])
			bad = true
		elif item["kind"] == "set_upon":
			lines.append("The party on its way to explore was set upon, and %s died." % ("someone" if item["lost"] == 1 else "%d people" % item["lost"]))
			bad = true
		elif item["kind"] == "told":
			var places: Array[String] = []
			if item["fields"] > 0:
				places.append("black earth for corn in %s" % ("1 place" if item["fields"] == 1 else "%d places" % item["fields"]))
			if item["greens"] > 0:
				places.append("a green hollow, where a well is always sweet" if item["greens"] == 1 else "%d green hollows, where a well is always sweet" % item["greens"])
			lines.append("The %s have told you of %s. Look for the signs on the map." % [sim.neighbors.people()["name"], " and ".join(places)])
		elif item["kind"] == "food_bad":
			lines.append("Food has begun to go bad at the %s. People throw out what they find." % String(item["at"]).to_lower())
			bad = true
		elif item["kind"] == "well":
			lines.append("The well is dug. %s" % ("The water is cold and clear." if item["sweet"] or sim.picks_work else "The water is good enough."))
			if item["is_first"] and sim.picks_work and Cards.has(sim, Cards.Card.BAKER):
				lines.append("A cook fire within %d feet of a well can be made into a kitchen." % (B.WELL_SERVES * B.FEET))
			elif item["is_first"] and not sim.picks_work and Research.is_known(sim, Defs.KITCHEN):
				lines.append("You can build a kitchen near it now.")
		elif item["kind"] == "traded":
			var bought: Array[String] = []
			if item["seed"] > 0:
				bought.append(("seed for %d fields of corn, and %d of beans and squash" % [item["seed"], item["seed"]]) if sim.picks_work else "%s of seed corn" % Widgets.barrels(item["seed"]))
			if item["food"] > 0:
				bought.append("%s of corn" % Widgets.barrels(item["food"]))
			lines.append("%s from the %s." % [Widgets.sentence(" and ".join(bought)), sim.neighbors.people()["name"]])
		elif item["kind"] == "armed_men":
			lines.append("Men are coming out of the woods, a hundred of them, and every one has a bow.")
			bad = true
		elif item["kind"] == "far_smoke":
			lines.append("There is smoke far up the %s. A party could go to see whose it is." % (sim.map.river_name if Exploring.knows_river(sim) else "smaller river"))
		elif item["kind"] == "copper_falls":
			lines.append("The sailors are trading copper with the %s as they please. Yours will buy less." % sim.neighbors.people()["name"])
			bad = true
		elif item["kind"] == "hog_gone":
			lines.append("%s %s" % ["Somebody has killed a hog in the night, and eaten it." if item["why"] == "stolen" else "A hog has wandered off into the woods, as there is no pen.", "That was the last." if item["left"] == 0 else "%d left." % item["left"]])
			bad = true
		elif item["kind"] == "hogs_done":
			lines.append("The hogs have come home. %s as good as dark earth now." % ("The field they were in is" if item["is_field"] else "The ground they were on is"))
		elif item["kind"] == "wedding":
			lines.append("%s and %s were married in the chapel this morning." % [item["wife"], item["husband"]])
		elif item["kind"] == "birth":
			lines.append("A %s is born! %s and his wife have named %s %s." % ["girl" if item["is_girl"] else "boy", item["father"], "her" if item["is_girl"] else "him", String(item["name"]).get_slice(" ", 0)])
		elif item["kind"] == "grown":
			lines.append("%s has grown up on a homestead, and comes to work in the town." % item["name"])
		elif item["kind"] == "homestead_sends":
			lines.append("Your homesteads have sent in %s of corn that they had left over." % Widgets.barrels(item["count"]))
		elif item["kind"] == "homestead_burned":
			lines.append("The %s has burned to the ground. Its couple will build it again." % item["name"].to_lower())
			bad = true
		elif item["kind"] == "homestead_left":
			lines.append("%s is alone now, and has left the %s for the town." % [item["name"], item["place"].to_lower()])
			bad = true
		elif item["kind"] == "sailors_had":
			lines.append("The sailors have had %s more from your people, for %s of food." % ["a tool" if item["tools"] == 1 else "%d tools" % item["tools"], Widgets.barrels(item["food"])])
			bad = true
		elif item["kind"] == "river_fresh":
			lines.append("The river tastes sweet again.")
		elif item["kind"] == "river_salt":
			lines.append("The river is starting to taste of salt.")
			bad = true
		elif item["kind"] == "unlocked":
			lines.append("You have seed corn. Now you can dig corn fields and plant it.")
		elif item["kind"] == "families":
			lines.append("The first families are here. A woman with no other work keeps the house she lives in, and those in it are the healthier for it.")
		elif FIELD_NEWS.has(item["kind"]):
			lines.append(_field_news(item, sim.picks_work))
			bad = bad or FIELD_NEWS[item["kind"]]
		elif item["kind"] == "ship_due":
			lines.append("There is talk of a ship. It might come %s." % Widgets.between(item["from"], item["to"]))
		elif item["kind"] == "sail":
			lines.append("A sail! A ship from England is coming in.")
		elif item["kind"] == "ship_full":
			lines.append("The ship's hold is full, and she will sail for home.")
		elif item["kind"] == "burned":
			var gone := ("The fire is out. Carpenters will have to fix %s" if item["can_be_fixed"] else "The fire has burned itself out. It took %s") % ("1 building" if item["lost"] == 1 else "%d buildings" % item["lost"])
			if item["food"] > 0:
				gone += ", with %s of food" % Widgets.barrels(item["food"])
			if item["tools"] > 0:
				gone += " and %s" % ("a tool" if item["tools"] == 1 else "%d tools" % item["tools"])
			lines.append(gone + ".")
			if item["pulled"] > 0:
				lines[-1] += " %s pulled down in its way." % ("1 was" if item["pulled"] == 1 else "%d were" % item["pulled"])
			if item["homeless"] > 0:
				lines[-1] += " %s lost the roof over them." % Widgets.sentence(Widgets.people(item["homeless"])).trim_suffix(".")
			bad = true
		elif item["kind"] == "sailors_built":
			lines.append("Newport's sailors have finished the %s." % String(Defs.DEFS[item["building"]]["name"]).to_lower())
		elif item["kind"] == "well_bad":
			lines.append(("The %s has gone bad for good. Dig another." if item["is_bad"] else "The water in the %s has begun to taste. It will be foul for good in a month.") % item["name"].to_lower())
			bad = true
		elif item["kind"] == "stayed":
			lines.append("%s has gone to live with the neighbors, and will speak for you there." % item["name"] if int(item["card"]) == Cards.Card.INTERPRETER else ("%s, a %s, has come to stay with his wife." if int(item["card"]) == Cards.Card.PLANTERS else "%s, a %s, has come to stay.") % [item["name"], Cards.CARDS[int(item["card"])]["trade"]])
		elif item["kind"] == "broke":
			var after := "has broken down, and leaks" if item["is_home"] else "has broken down, and is easy to climb" if item["is_wall"] else "has broken down, and has closed"
			lines.append("The %s %s.%s" % [item["name"].to_lower(), after, "" if item["seen_to"] else " No carpenters reach it."])
			bad = true
		elif item["kind"] == "opened":
			lines.append(("The %s is fixed, and open again." if item["was_shut"] else "The %s is fixed.") % item["name"].to_lower())
		elif item["kind"] == "kitchen":
			lines.append("The kitchen is ready, and the ovens are lit.")
		elif item["kind"] == "ruin":
			lines.append("The %s has fallen to ruin. It has to be rebuilt." % item["name"].to_lower())
			bad = true
		elif item["kind"] == "ship_left":
			lines.append("The ship has sailed for England.")
		elif item["kind"] == "trader_away":
			lines.append("%s and the others will not be coming for a while." % item["name"])
			bad = true
		elif item["kind"] == "outpost":
			var line := "The %s is up, and the country round it is known." % item["name"].to_lower()
			if item["fish"] > 0:
				line += " There is %s." % ("a fishing spot" if item["fish"] == 1 else "good fishing at %d spots" % item["fish"])
			lines.append(line)
		elif item["kind"] == "storehouse":
			var line := "The %s is ready." % item["name"].to_lower()
			if item["barrels"] > 0:
				line += " %s still at the landing place. Click there to move them." % (
					Widgets.barrels(item["barrels"]) + (" is" if item["barrels"] == 1 else " are")
				)
			lines.append(line)
	for cause in died:
		if died[cause].size() == 1:
			lines.append("%s has died of %s." % [died[cause][0], cause])
		else:
			lines.append("%s and %d more have died of %s." % [died[cause][0], died[cause].size() - 1, cause])
	if lines.is_empty():
		return
	var said := Widgets.label("\n".join(lines))
	said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Widgets.tint(said, Widgets.WAX if bad or not died.is_empty() else Widgets.INK)
	_news_lines.add_child(said)
	_news_left.append(NEWS_SECONDS)
	if _news_left.size() > NEWS_MOST:
		_drop_news(0)
	_news.visible = true


func _drop_news(at: int) -> void:
	var gone := _news_lines.get_child(at)
	_news_lines.remove_child(gone)
	gone.queue_free()
	_news_left.remove_at(at)
	_news.visible = not _news_left.is_empty()
	_news.reset_size()


## All that the news at the bottom says now.
func news_text() -> String:
	return "\n".join(_news_lines.get_children().map(func(each: Label) -> String: return each.text))


func _field_news(item: Dictionary, is_chosen: bool) -> String:
	var field := String(item.get("name", "")).to_lower()
	var count: int = item.get("fields", 0)
	var fields := "1 field" if count == 1 else "%d fields" % count
	match item["kind"]:
		"plant":
			return "It's time to plant corn. %s can be planted." % fields
		"plant_soon":
			return "Corn has to be planted by %s. %s still to do." % [Calendar.day_text(B.PLANT_BY), fields]
		"plant_late":
			return "It's too late to plant corn this year. %s will have to wait for spring." % fields
		"sow":
			return "It's time to sow %s. %s nothing in %s." % [Widgets.CROPS[item["crop"]].to_lower(), "1 field has" if count == 1 else fields + " have", "it" if count == 1 else "them"]
		"sow_missed":
			return "It is too late now to sow %s. Choose something else for the field." % Widgets.CROPS[item["crop"]].to_lower()
		"frost_soon":
			return "Frost comes on %s. %s still standing in %s." % [Calendar.day_text(B.FROST), "Crops are" if is_chosen else "Corn is", fields] if is_chosen else "Frost comes on %s. Corn is still standing in %s." % [Calendar.day_text(B.FROST), fields]
		"ripe":
			return "The %s is ripe, with %s to pick." % [field, Widgets.barrels(item["corn"])]
		"harvest":
			if is_chosen:
				return "The harvest is in: %s from the %s, and seed for 2 more fields. Choose what it has next." % [Widgets.barrels(item["corn"]), field]
			return "The harvest is in: %s from the %s, with seed kept to plant it again, and another field." % [
				Widgets.barrels(item["corn"]), field
			]
	if item["corn"] == 0:
		return "Frost has killed %s in the %s before it was ripe." % ["everything" if is_chosen else "the corn", field]
	return "Frost has killed the last of %s in the %s. %s lost." % ["what stood" if is_chosen else "the corn", field, Widgets.barrels(item["corn"])]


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
	_news_seen = sim.news_count


## Only while there is nothing more important to say.
func show_under_mouse(text: String) -> void:
	_under_mouse.text = text
	var is_busy := _message_left > 0.0 or _tool != Tool.LOOK
	_hint.visible = is_busy
	_under_mouse.visible = (not is_busy or _tool in [Tool.BUILD, Tool.WALL, Tool.HOGS]) and not placing.visible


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
	for speed: int in SPEEDS:
		var button := Widgets.button(SPEEDS[speed], true)
		button.pressed.connect(func() -> void: speed_chosen.emit(speed))
		row.add_child(button)
		button.tooltip_text = SPEED_KEYS[speed]
		_speed_buttons[speed] = button
	row.add_child(VSeparator.new())
	_build_button = _add_tool("Build", func() -> void: build_toggled.emit())
	_build_dot = Widgets.dot(_build_button)
	_people_button = _add_tool("People", func() -> void: people_toggled.emit())
	_stores_button = _add_tool("Stores", func() -> void: stores_toggled.emit())
	_stores_button.tooltip_text = "Goods, and everything that is built (G)"
	_explore_button = _add_tool("Explore", func() -> void: explore_toggled.emit())
	_desk_button = _add_tool("Desk", func() -> void: desk_toggled.emit())
	_desk_dot = Widgets.dot(_desk_button)
	row.add_child(Widgets.gap())
	_stores = HBoxContainer.new()
	_stores.add_theme_constant_override("separation", 22)
	row.add_child(_stores)
	_rank = Widgets.button("")
	_rank.pressed.connect(func() -> void: desk_toggled.emit())
	_stores.add_child(_rank)
	for what: String in ["lumber", "food", "idle"]:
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
	_map_button = _add_tool("Map", func() -> void: overview.visible = _map_button.button_pressed)
	_map_button.tooltip_text = "Show or hide the small map"
	var menu_button := Widgets.button("Menu")
	menu_button.tooltip_text = "Save, load or leave (Esc)"
	menu_button.pressed.connect(func() -> void: menu_opened.emit())
	row.add_child(menu_button)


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


## In the corner of the map, for those with no wheel on their mouse.
func _make_zoom(root: Control) -> void:
	var pair := VBoxContainer.new()
	pair.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pair.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pair.offset_left = ZOOM_AT.x
	pair.offset_top = ZOOM_AT.y
	pair.offset_bottom = ZOOM_AT.y
	pair.add_theme_constant_override("separation", 4)
	root.add_child(pair)
	pair.add_child(needs)
	for by: int in [1, -1]:
		var button := Widgets.button("+" if by > 0 else "−")
		button.custom_minimum_size = Vector2.ONE * ZOOM_BUTTON
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.tooltip_text = "Closer" if by > 0 else "Farther off"
		button.pressed.connect(func() -> void: zoomed.emit(by))
		pair.add_child(button)
		_zoom_buttons[by] = button


func show_zoom(can_go_in: bool, can_go_out: bool) -> void:
	_zoom_buttons[1].disabled = not can_go_in
	_zoom_buttons[-1].disabled = not can_go_out


func _make_news(root: Control) -> void:
	var low := VBoxContainer.new()  # With the button to turn a building under any news.
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.grow_horizontal = Control.GROW_DIRECTION_BOTH
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	low.offset_top = NEWS_BOTTOM
	low.offset_bottom = NEWS_BOTTOM
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(low)
	_news = PanelContainer.new()
	_news.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.visible = false
	low.add_child(_news)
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
	_news_lines = VBoxContainer.new()
	_news_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.add_child(_news_lines)
