extends CanvasLayer
## The panels around the map. Shows the colony's state and passes on what the
## player asks for. Never changes the sim itself.

signal speed_chosen(speed: int)
signal build_toggled
signal building_chosen(kind: String)
## The player wants to see a building that is already in the colony.
signal building_opened(id: int)
signal rations_set(ration: B.Ration)
signal people_toggled
signal explore_toggled
signal restarted

enum Tool { LOOK, BUILD, MARK }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildWindow := preload("res://scripts/view/build_window.gd")
const BuildingWindow := preload("res://scripts/view/building_window.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const OverviewMap := preload("res://scripts/view/overview_map.gd")
const ExploreWindow := preload("res://scripts/view/explore_window.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const ReportWindow := preload("res://scripts/view/report_window.gd")
const TradeWindow := preload("res://scripts/view/trade_window.gd")
const PeopleWindow := preload("res://scripts/view/people_window.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const DevPanel := preload("res://scripts/view/dev_panel.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const SPEEDS := {0: "Pause", 1: "1×", 3: "3×", 8: "8×"}
const TOOL_HINTS := {
	Tool.LOOK: "Click a building or jobsite for details.",
	Tool.BUILD: "Click where it should go. Right-click to stop.",
	Tool.MARK: "Drag across the trees this camp should cut. Right-click when done.",
}
## News from the fields, and whether it is bad.
const FIELD_NEWS := {
	"plant": false, "plant_soon": true, "plant_late": true, "ripe": false, "harvest": false,
	"frost_soon": true, "frost": true,
}
const MESSAGE_SECONDS := 4.0
const NEWS_SECONDS := 8.0
const NEWS_BOTTOM := -44.0  ## Just above the bar, clear of the windows' titles.
const RATIONS := {
	B.Ration.FULL: ["full", "Everyone eats as much as they need"],
	B.Ration.SHORT: ["short", "Food lasts longer, and people grumble and slowly grow hungry"],
	B.Ration.STARVATION: ["starvation", "Food lasts longest, but people lose heart and will die of it"],
}
const MAX_WORK_HEIGHT := 440.0
const WORK_WIDTH := 236.0
const SIDE_WIDTH := 230.0  ## Of each end of the bottom bar.
const DEV_POSITION := Vector2(282, 62)  ## Beside the list of work.

var window: BuildingWindow
var build: BuildWindow
var people: PeopleWindow
var overview: OverviewMap
var trade: TradeWindow
var explore: ExploreWindow
var report: ReportWindow
var dev: DevPanel  ## Null in builds for players.
## Whether a building is waiting to be built or cancelled.
var planning := false

var _date: Label
var _stores: Label
var _speed_buttons: Dictionary[int, Button] = {}
var _build_button: Button
var _map_button: Button
var _mood: Label
var _mood_bar: ProgressBar
var _hint: Label
var _under_mouse: Label
var _tools: HBoxContainer
var _dev_button: Button

var _work_scroll: ScrollContainer
var _work_list: VBoxContainer
var _work_rows: Dictionary[int, Dictionary] = {}  ## Building id to its controls.
var _idle: Label

var _rations: Button
var _ration := B.Ration.FULL
var _people_button: Button
var _explore_button: Button
var _news: PanelContainer
var _news_text: Label
var _news_left := 0.0
var _news_seen := 0
var _ending: PanelContainer
var _ending_text: Label

var _tool := Tool.LOOK
var _message_left := 0.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Widgets.make_theme()
	add_child(root)
	_make_top_bar(root)
	_make_work_list(root)
	_make_bottom_bar(root)
	overview = OverviewMap.new()
	root.add_child(overview)
	people = PeopleWindow.new()
	root.add_child(people)
	window = BuildingWindow.new()
	root.add_child(window)
	build = BuildWindow.new()
	build.building_chosen.connect(func(kind: String) -> void: building_chosen.emit(kind))
	root.add_child(build)
	explore = ExploreWindow.new()
	root.add_child(explore)
	if OS.is_debug_build():
		dev = DevPanel.new()
		dev.position = DEV_POSITION
		root.add_child(dev)
		_dev_button = Widgets.button("Dev", true)
		_dev_button.tooltip_text = "Testing controls (`)"
		_dev_button.pressed.connect(toggle_dev)
		_tools.add_child(_dev_button)
	_make_news(root)
	trade = TradeWindow.new()
	root.add_child(trade)
	report = ReportWindow.new()
	root.add_child(report)
	_make_ending(root)
	show_tool(Tool.LOOK)
	show_speed(0)


func _process(delta: float) -> void:
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			_show_tool_hint()
	_news_left -= delta
	_news.visible = _news_left > 0.0
	people.refresh(delta)


func show_state(sim: Colony) -> void:
	var now := Calendar.season(sim.day())
	if sim.weather.raining:
		now = "Raining"
	elif sim.weather.rain_coming():
		now = "Rain coming"
	_date.text = "%s  ·  %s" % [Calendar.text(sim.day()), now]
	_stores.text = "Lumber %d     Food for %s     %d idle" % [
		maxi(0, sim.lumber_to_spare()), Widgets.days(int(sim.days_of_food())), sim.idle_count(),
	]
	build.refresh(sim)
	_build_button.set_pressed_no_signal(build.visible or _tool == Tool.BUILD)
	_show_work(sim)
	_show_meals(sim)
	_show_exploring(sim)
	_show_news(sim)
	window.refresh(_tool == Tool.MARK)


## What people are given to eat, and how long the meals that are ready would last.
func _show_meals(sim: Colony) -> void:
	var hungry := sim.count_hungry()
	_people_button.text = "People" if hungry == 0 else "People: %d hungry" % hungry
	var morale := sim.average_morale()
	_mood.text = Widgets.sentence(Widgets.mood(morale))
	Widgets.fill_bar(_mood_bar, morale / 100.0, 0 if morale >= 55 else (1 if morale >= 30 else 2))
	Widgets.tint(_people_button, Widgets.WAX if hungry > 0 else Widgets.INK)
	_ration = sim.ration
	var days := sim.days_of_meals()
	var cooks := sim.buildings.any(func(each: Building) -> bool: return each.job() == Defs.Job.COOK)
	var meals := "meals for %s" % Widgets.days(int(days))
	if not cooks:
		meals = "no cook fire"
	elif days < 1.0:
		meals = "no meals to spare"
	_rations.text = "Rations: %s" % RATIONS[_ration][0]
	_rations.tooltip_text = "%s.\nCooked: %s. Click to change." % [RATIONS[_ration][1], meals]
	_ending.visible = sim.is_lost()
	if _ending.visible and not sim.dead.is_empty():
		_ending_text.text = "The last of them, %s, died on %s." % [
			sim.dead.back()["name"], Calendar.text(sim.dead.back()["day"])
		]


func _show_exploring(sim: Colony) -> void:
	var soonest := -1
	for party in sim.parties:
		if party.is_gone() and (soonest < 0 or party.ticks_left < soonest):
			soonest = party.ticks_left
	var note := "send a party"
	if soonest >= 0:
		note = "back in %s" % Widgets.days(ceili(soonest / float(B.TICKS_PER_DAY)))
	elif not sim.parties.is_empty():
		note = "setting out"
	elif Expedition.Goal.values().all(sim.has_explored):
		note = "all explored"
	elif not sim.reports.is_empty():
		note = "more to find"
	_explore_button.tooltip_text = Widgets.sentence(note)
	_explore_button.set_pressed_no_signal(explore.visible)
	explore.refresh()


## Tells the player what has happened since the last time.
func _show_news(sim: Colony) -> void:
	var fresh := mini(sim.news_count - _news_seen, sim.news.size())
	_news_seen = sim.news_count
	if fresh <= 0:
		return
	var died: Array[String] = []
	var lines: Array[String] = []
	var bad := false
	for item: Dictionary in sim.news.slice(-fresh):
		if item["kind"] == "death":
			died.append(item["name"])
		elif item["kind"] == "traded":
			var bought: Array[String] = []
			if item["seed"] > 0:
				bought.append("%s of seed corn" % Widgets.barrels(item["seed"]))
			if item["food"] > 0:
				bought.append("%s of food" % Widgets.barrels(item["food"]))
			var line := "%s at the trading post." % Widgets.sentence(" and ".join(bought))
			var post := sim.trading_post()
			if post != null and sim.workers_at(post.id).is_empty():
				line += " Send someone there to carry it in."
			lines.append(line)
		elif item["kind"] == "unlocked":
			lines.append("You have seed corn. Now you can dig corn fields and plant it.")
		elif FIELD_NEWS.has(item["kind"]):
			lines.append(_field_news(item))
			bad = bad or FIELD_NEWS[item["kind"]]
		elif item["kind"] == "trader_away":
			lines.append("%s and the others will not be coming for a while." % item["name"])
			bad = true
		elif item["kind"] == "storehouse":
			var line := "The %s is ready." % item["name"].to_lower()
			if item["barrels"] > 0:
				line += " %s still at the landing place. Click there to move them." % (
					Widgets.barrels(item["barrels"]) + (" is" if item["barrels"] == 1 else " are")
				)
			lines.append(line)
	if died.size() == 1:
		lines.append("%s has died of hunger." % died[0])
	elif died.size() > 1:
		lines.append("%s and %d more have died of hunger." % [died[0], died.size() - 1])
	_news_text.text = "\n".join(lines)
	Widgets.tint(_news_text, Widgets.WAX if bad or not died.is_empty() else Widgets.INK)
	_news_left = NEWS_SECONDS


func _field_news(item: Dictionary) -> String:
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
		"frost_soon":
			return "Frost comes on %s. Corn is still standing in %s." % [Calendar.day_text(B.FROST), fields]
		"ripe":
			return "The %s is ripe, with %s to pick." % [field, Widgets.barrels(item["corn"])]
		"harvest":
			return "The harvest is in: %s from the %s. Seed for next year stays in the ground, and its people are free again." % [
				Widgets.barrels(item["corn"]), field
			]
	if item["corn"] == 0:
		return "Frost has killed the corn in the %s before it was ripe." % field
	return "Frost has killed the last of the corn in the %s. %s lost." % [field, Widgets.barrels(item["corn"])]


## Brings the testing controls up to date, if there are any.
func show_dev(sim: Colony, can_finish: bool) -> void:
	if dev != null:
		dev.refresh(sim, can_finish)
		_dev_button.set_pressed_no_signal(dev.visible)


func toggle_people(sim: Colony) -> void:
	if people.visible:
		people.hide()
	else:
		people.open(sim)
	_people_button.set_pressed_no_signal(people.visible)


func toggle_dev() -> void:
	if dev != null:
		dev.visible = not dev.visible


func show_speed(speed: int) -> void:
	for each in _speed_buttons:
		_speed_buttons[each].set_pressed_no_signal(each == speed)


func show_tool(tool: Tool) -> void:
	_tool = tool
	_message_left = 0.0
	_show_tool_hint()


## Shows why something couldn't be done.
func show_problem(text: String) -> void:
	_message_left = MESSAGE_SECONDS
	_show_hint(text, Widgets.WAX)


## Only while there is nothing more important to say.
func show_under_mouse(text: String) -> void:
	_under_mouse.text = text
	var is_busy := _message_left > 0.0 or _tool != Tool.LOOK or planning
	_hint.visible = is_busy
	_under_mouse.visible = not is_busy or _tool == Tool.BUILD


func _show_tool_hint() -> void:
	var text: String = TOOL_HINTS[_tool]
	if _tool == Tool.LOOK and planning:
		text = "Choose what it needs, then start building."
	_show_hint(text, Widgets.INK)


func _show_hint(text: String, color: Color) -> void:
	_hint.text = text
	Widgets.tint(_hint, color)


# --- The list of work --------------------------------------------------------


func _show_work(sim: Colony) -> void:
	var listed: Dictionary[int, bool] = {}
	for building in sim.buildings:
		var people := sim.workers_at(building.id).size()
		if people == 0 and not sim.needs_people(building):
			continue
		listed[building.id] = true
		if not _work_rows.has(building.id):
			_work_rows[building.id] = _add_work_row(building.id)
		var row := _work_rows[building.id]
		row["title"].text = building.title()
		row["people"].text = Widgets.people(people)
		row["note"].text = Widgets.site_line(sim, building).trim_prefix(building.title() + ": ")
		var color := Widgets.WAX if Widgets.is_wanting(sim, building) else Widgets.INK_FADED
		Widgets.tint(row["note"], color)
	for id: int in _work_rows.keys():
		if not listed.has(id):
			_work_rows[id]["row"].queue_free()
			_work_list.remove_child(_work_rows[id]["row"])
			_work_rows.erase(id)
	_work_scroll.visible = not listed.is_empty()
	_work_scroll.custom_minimum_size.y = minf(
		_work_list.get_combined_minimum_size().y, MAX_WORK_HEIGHT
	)
	_idle.text = "%s idle" % Widgets.people(sim.idle_count())


func _add_work_row(id: int) -> Dictionary:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	_work_list.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	var title := Widgets.button("")
	title.custom_minimum_size.x = 136
	title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.pressed.connect(func() -> void: building_opened.emit(id))
	line.add_child(title)
	var people := Widgets.label()
	line.add_child(people)
	var note := Widgets.small()
	column.add_child(note)
	return {"row": column, "title": title, "people": people, "note": note}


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
		_speed_buttons[speed] = button
	row.add_child(VSeparator.new())
	_build_button = _add_tool("Build", func() -> void: build_toggled.emit())
	_build_button.tooltip_text = "See what can be built (B)"
	_people_button = _add_tool("People", func() -> void: people_toggled.emit())
	_explore_button = _add_tool("Explore", func() -> void: explore_toggled.emit())
	_rations = Widgets.button("")
	_rations.pressed.connect(func() -> void:
		rations_set.emit(wrapi(_ration + 1, 0, RATIONS.size()) as B.Ration)
	)
	row.add_child(_rations)
	row.add_child(Widgets.gap())
	_stores = Widgets.label()
	row.add_child(_stores)
	row.add_child(Widgets.gap())
	_map_button = _add_tool("Map", func() -> void: overview.visible = _map_button.button_pressed)
	_map_button.set_pressed_no_signal(true)
	_map_button.tooltip_text = "Show or hide the small map"


func _add_tool(text: String, action: Callable) -> Button:
	var button := Widgets.button(text, true)
	button.pressed.connect(action)
	_tools.add_child(button)
	return button


func _make_work_list(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 62)
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WORK_WIDTH
	panel.add_child(column)
	_idle = Widgets.title()
	column.add_child(_idle)
	_work_scroll = ScrollContainer.new()
	_work_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_work_scroll)
	_work_list = VBoxContainer.new()
	_work_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_work_list.add_theme_constant_override("separation", 8)
	_work_scroll.add_child(_work_list)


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
	_mood_bar.tooltip_text = "How happy people are, all together"
	left.add_child(_mood_bar)
	_hint = Widgets.label()
	_under_mouse = Widgets.label()
	Widgets.tint(_under_mouse, Widgets.INK_FADED)
	for label: Label in [_hint, _under_mouse]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		row.add_child(label)
	_date = Widgets.label()
	_date.custom_minimum_size.x = SIDE_WIDTH
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_date)


func _make_news(root: Control) -> void:
	_news = PanelContainer.new()
	_news.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_news.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_news.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_news.offset_top = NEWS_BOTTOM
	_news.offset_bottom = NEWS_BOTTOM
	_news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.visible = false
	root.add_child(_news)
	_news_text = Widgets.label()
	_news_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_news.add_child(_news_text)


func _make_ending(root: Control) -> void:
	_ending = PanelContainer.new()
	_ending.set_anchors_preset(Control.PRESET_CENTER)
	_ending.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ending.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ending.visible = false
	root.add_child(_ending)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_ending.add_child(column)
	column.add_child(Widgets.title("The colony is lost"))
	_ending_text = Widgets.label()
	column.add_child(_ending_text)
	var again := Widgets.button("Start again")
	again.pressed.connect(func() -> void: restarted.emit())
	column.add_child(again)
