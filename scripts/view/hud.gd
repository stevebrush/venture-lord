extends CanvasLayer
## The panels around the map. Shows the colony's state and passes on what the
## player asks for. Never changes the sim itself.

signal speed_chosen(speed: int)
signal look_chosen
signal building_chosen(kind: String)
## The player wants to see a building that is already in the colony.
signal building_opened(id: int)

enum Tool { LOOK, BUILD, MARK }

const B := preload("res://scripts/sim/balance.gd")
const BuildingWindow := preload("res://scripts/view/building_window.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const DevPanel := preload("res://scripts/view/dev_panel.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const SPEEDS := {0: "Pause", 1: "1×", 3: "3×", 8: "8×"}
const TOOL_HINTS := {
	Tool.LOOK: "Click a building or jobsite for details.",
	Tool.BUILD: "Click where it should go. Right-click to stop.",
	Tool.MARK: "Drag across the trees this camp should cut. Right-click when done.",
}
const MESSAGE_SECONDS := 4.0
const MAX_WORK_HEIGHT := 440.0
const WORK_WIDTH := 236.0
const DEV_POSITION := Vector2(282, 62)  ## Beside the list of work.

var window: BuildingWindow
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
	if OS.is_debug_build():
		dev = DevPanel.new()
		dev.position = DEV_POSITION
		root.add_child(dev)
		_dev_button = Widgets.button("Dev", true)
		_dev_button.tooltip_text = "Testing controls (`)"
		_dev_button.pressed.connect(toggle_dev)
		_tools.add_child(_dev_button)
	window = BuildingWindow.new()
	root.add_child(window)
	show_tool(Tool.LOOK)
	show_speed(0)


func _process(delta: float) -> void:
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			_show_tool_hint()


func show_state(sim: Colony) -> void:
	var now := Calendar.season(sim.day())
	if sim.weather.raining:
		now = "Raining"
	elif sim.weather.rain_coming():
		now = "Rain coming"
	_date.text = "%s  ·  %s" % [Calendar.text(sim.day()), now]
	var lying := sim.total_on_ground(B.Good.TIMBER) + sim.total_carried(B.Good.TIMBER)
	var beach := sim.buildings[0].amount(B.Good.FOOD)
	_stores.text = "Lumber %d%s    Provisions %d%s    Axes %d of %d free    Settlers %d (%d housed)" % [
		sim.total_stored(B.Good.TIMBER),
		" (+%d to fetch)" % lying if lying > 0 else "",
		sim.total_stored(B.Good.FOOD) + sim.total_carried(B.Good.FOOD),
		" (%d on the beach)" % beach if beach > 0 else "",
		sim.axes_free(),
		sim.axes,
		sim.settlers.size(),
		mini(sim.homes(), sim.settlers.size()),
	]
	_show_work(sim)
	window.refresh(_tool == Tool.MARK)


## Brings the testing controls up to date, if there are any.
func show_dev(sim: Colony, can_finish: bool) -> void:
	if dev != null:
		dev.refresh(sim, can_finish)
		_dev_button.set_pressed_no_signal(dev.visible)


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
		text = "Choose what it needs, then press Build."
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
		var wanting := sim.needs_people(building) or sim.needs_trees(building)
		Widgets.tint(row["note"], Widgets.WAX if wanting else Widgets.INK_FADED)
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	_tools = row
	_look = Widgets.button("Look", true)
	_look.pressed.connect(func() -> void: look_chosen.emit())
	row.add_child(_look)
	row.add_child(VSeparator.new())
	for kind in Defs.CAN_BUILD:
		var def: Dictionary = Defs.DEFS[kind]
		var timber := "%d lumber" % def["timber"] if int(def["timber"]) > 0 else "no lumber"
		var people := Widgets.people_range(def["workers_min"], def["workers_max"])
		if kind == Defs.LUMBER_CAMP:
			people += " with axes"
		var button := Widgets.button("%s\n%s, %s" % [def["name"], timber, people], true)
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(func() -> void: building_chosen.emit(kind))
		row.add_child(button)
		_build_buttons[kind] = button
	_hint = Widgets.label()
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.clip_text = true
	row.add_child(_hint)
	_under_mouse = Widgets.label()
	Widgets.tint(_under_mouse, Widgets.INK_FADED)
	row.add_child(_under_mouse)
