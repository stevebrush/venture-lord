extends CanvasLayer
## The panels around the map. Shows the colony's state and passes on what the
## player asks for. Never changes the sim itself.

signal speed_chosen(speed: int)
signal look_chosen
signal building_chosen(kind: String)
## The player wants to see a building that is already in the colony.
signal building_opened(id: int)
signal bell_rung
## How many days the bell should wait before ringing by itself, or 0.
signal bell_set(every: int)
signal people_toggled
signal explore_toggled
signal restarted

enum Tool { LOOK, BUILD, MARK }

const B := preload("res://scripts/sim/balance.gd")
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
const NEWS_BOTTOM := -82.0  ## Just above the toolbar, clear of the windows' titles.
const BELL_DAYS: Array[int] = [0, 5, 7, 10, 14]  ## Choices for ringing by itself.
const MAX_WORK_HEIGHT := 440.0
const WORK_WIDTH := 236.0
const DEV_POSITION := Vector2(282, 62)  ## Beside the list of work.

var window: BuildingWindow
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
var _look: Button
var _build_buttons: Dictionary[String, Button] = {}
var _hint: Label
var _under_mouse: Label
var _tools: HBoxContainer
var _dev_button: Button

var _work_scroll: ScrollContainer
var _work_list: VBoxContainer
var _work_rows: Dictionary[int, Dictionary] = {}  ## Building id to its controls.
var _idle: Label

var _bell: Button
var _bell_timer: Button
var _bell_every := 0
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
	_make_tools(root)
	overview = OverviewMap.new()
	root.add_child(overview)
	people = PeopleWindow.new()
	root.add_child(people)
	window = BuildingWindow.new()
	root.add_child(window)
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
	var beach := sim.buildings[0].food()
	_stores.text = "Lumber %d    Provisions %d, %s%s    Axes %d free    Settlers %d%s" % [
		maxi(0, sim.lumber_to_spare()),
		sim.total_food(),
		Widgets.days(int(sim.days_of_food())),
		" (%d on the beach)" % beach if beach > 0 else "",
		sim.axes_free(),
		sim.settlers.size(),
		" (%d away)" % sim.away_count() if sim.away_count() > 0 else "",
	]
	_show_prices(sim)
	_show_work(sim)
	_show_bell(sim)
	_show_exploring(sim)
	_show_news(sim)
	window.refresh(_tool == Tool.MARK)


## Shows what can be built. What can't yet says why, and what costs more than the
## colony has is faded, though the player can still look at what it takes.
func _show_prices(sim: Colony) -> void:
	for kind: String in _build_buttons:
		var def: Dictionary = Defs.DEFS[kind]
		var button := _build_buttons[kind]
		var unlock := sim.waits_for(kind)
		var waits := Widgets.waits_for(unlock)
		var cost := "%d lumber" % def["timber"]
		if kind == Defs.FIELD:
			cost = "%d seed corn" % B.SEED_PER_FIELD
		# Fields stay a surprise until there is something to plant in them.
		button.visible = unlock != Defs.Unlock.LATER and unlock != Defs.Unlock.SEED
		button.disabled = waits[0] != ""
		button.text = "%s\n%s" % [def["name"], waits[0] if button.disabled else cost]
		button.tooltip_text = waits[1] if button.disabled else "Takes %s" % (
			Widgets.people_range(def["workers_min"], def["workers_max"])
		)
		Widgets.tint(button, Widgets.INK if sim.lumber_problem(kind) == "" else Widgets.INK_FADED)


## Tells the player whether ringing now would feed everyone.
func _show_bell(sim: Colony) -> void:
	var hungry := sim.count_hungry()
	_people_button.text = "People\n%s" % ("%d hungry" % hungry if hungry > 0 else "all fed")
	Widgets.tint(_people_button, Widgets.WAX if hungry > 0 else Widgets.INK)
	_bell_every = sim.bell_every
	_bell_timer.text = "Rings itself\nnever"
	if _bell_every > 0:
		var next := _bell_every - (sim.tick_count - sim.last_bell) / B.TICKS_PER_DAY
		var when := "next in %s" % Widgets.days(next)
		if next <= 0:
			when = "waiting for meals" if sim.diners_left() == 0 else "ringing"
		_bell_timer.text = "Rings every %d days\n%s" % [_bell_every, when]
	var eating := sim.diners_left()
	if eating > 0:
		_bell.text = "Dinner bell\n%d still to eat" % eating
	else:
		_bell.text = "Dinner bell\n%d meals, %d wanted" % [sim.meals_ready(), sim.meals_wanted()]
	_bell.disabled = sim.bell_problem() != ""
	_bell.tooltip_text = sim.bell_problem()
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
	_explore_button.text = "Explore\n%s" % note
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
	var dinner := ""  # Only the last one matters, if there were several.
	var bad := false
	for item: Dictionary in sim.news.slice(-fresh):
		if item["kind"] == "death":
			died.append(item["name"])
		elif item["kind"] == "dinner":
			var line := "Dinner is over. %s ate" % Widgets.people(item["fed"])
			line += " and %d went without." % item["missed"] if item["missed"] > 0 else "."
			dinner = line
			bad = bad or item["missed"] > 0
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
	if dinner != "":
		lines.append(dinner)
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


## `kind` is what to build, for the build tool.
func show_tool(tool: Tool, kind := "") -> void:
	_tool = tool
	_look.set_pressed_no_signal(tool == Tool.LOOK)
	for each in _build_buttons:
		_build_buttons[each].set_pressed_no_signal(each == kind)
	_message_left = 0.0
	_show_tool_hint()


## Shows why something couldn't be done.
func show_problem(text: String) -> void:
	_message_left = MESSAGE_SECONDS
	_show_hint(text, Widgets.WAX)


func show_under_mouse(text: String) -> void:
	_under_mouse.text = text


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
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	_date = Widgets.title()
	_date.custom_minimum_size.x = 270
	row.add_child(_date)
	for speed: int in SPEEDS:
		var button := Widgets.button(SPEEDS[speed], true)
		button.pressed.connect(func() -> void: speed_chosen.emit(speed))
		row.add_child(button)
		_speed_buttons[speed] = button
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	_stores = Widgets.label()
	row.add_child(_stores)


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


func _make_tools(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	_hint = Widgets.label()
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.clip_text = true
	line.add_child(_hint)
	_under_mouse = Widgets.label()
	Widgets.tint(_under_mouse, Widgets.INK_FADED)
	line.add_child(_under_mouse)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	_tools = row
	_look = Widgets.button("Look", true)
	_look.pressed.connect(func() -> void: look_chosen.emit())
	row.add_child(_look)
	row.add_child(VSeparator.new())
	for kind in Defs.CAN_BUILD:
		var button := Widgets.button("", true)  # See _show_prices().
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(func() -> void: building_chosen.emit(kind))
		row.add_child(button)
		_build_buttons[kind] = button
	row.add_child(Widgets.gap())
	_bell = Widgets.button("")
	_bell.pressed.connect(func() -> void: bell_rung.emit())
	_bell_timer = Widgets.button("")
	_bell_timer.tooltip_text = "Click to change how often the bell rings without you"
	_bell_timer.pressed.connect(func() -> void:
		bell_set.emit(BELL_DAYS[(BELL_DAYS.find(_bell_every) + 1) % BELL_DAYS.size()])
	)
	_people_button = Widgets.button("", true)
	_people_button.pressed.connect(func() -> void: people_toggled.emit())
	_explore_button = Widgets.button("", true)
	_explore_button.pressed.connect(func() -> void: explore_toggled.emit())
	for button: Button in [_explore_button, _bell, _bell_timer, _people_button]:
		button.add_theme_font_size_override("font_size", 13)
		row.add_child(button)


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
