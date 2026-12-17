extends "res://scripts/view/float_window.gd"
## Everyone in the colony: what they are doing, how hungry they are and how they
## are faring. Click someone to find them on the map.

signal person_chosen(id: int)
## The player wants someone to stop what they are doing and be idle.
signal person_freed(id: int)

enum Filter { EVERYONE, IDLE, WORKING, HUNGRY, WEAK, DEAD }
enum Order { NAME, TRADE, DOING, FOOD, HEALTH }

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const FILTERS := {
	Filter.EVERYONE: "Everyone", Filter.IDLE: "Idle", Filter.WORKING: "Working",
	Filter.HUNGRY: "Hungry", Filter.WEAK: "Weak", Filter.DEAD: "Died",
}
const COLUMNS := {
	Order.NAME: ["Name", 168.0], Order.TRADE: ["Trade", 84.0], Order.DOING: ["Doing", 218.0],
	Order.FOOD: ["Food", 84.0], Order.HEALTH: ["Health", 84.0],
}
const LIST_HEIGHT := 330.0
const ROW_HEIGHT := 26.0
const GAP := 10
const SCROLL_ROOM := 20.0
const PLACE := Vector2(SIDE, TOP)
const REFRESH_SECONDS := 0.25

var chosen := -1  ## The id of whoever is pointed out on the map, or -1.

var _sim: Colony
var _filter := Filter.EVERYONE
var _order := Order.NAME
var _summary: Label
var _filter_buttons: Dictionary[int, Button] = {}
var _order_buttons: Dictionary[int, Button] = {}
var _list: VBoxContainer
var _nobody: Label
var _chosen_line: Label
var _free: Button
var _rows: Dictionary[int, Dictionary] = {}  ## Settler id to their row.
var _listed := ""  ## What the rows were last made for.
var _wait := 0.0


func _init() -> void:
	super(false, PLACE)
	_title.text = "People"
	_summary = Widgets.label()
	body.add_child(_summary)
	var tabs := HBoxContainer.new()
	body.add_child(tabs)
	for filter: int in FILTERS:
		var button := Widgets.button(FILTERS[filter], true)
		button.pressed.connect(func() -> void:
			_filter = filter as Filter
			_make_rows()
		)
		tabs.add_child(button)
		_filter_buttons[filter] = button

	var headings := HBoxContainer.new()
	headings.add_theme_constant_override("separation", GAP)
	body.add_child(headings)
	var width := 0.0
	for column: int in COLUMNS:
		width += COLUMNS[column][1] + GAP
		var button := Widgets.button(COLUMNS[column][0], true)
		button.theme_type_variation = "RowButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = "Sort by this"
		button.custom_minimum_size.x = COLUMNS[column][1]
		button.pressed.connect(func() -> void:
			_order = column as Order
			_make_rows()
		)
		headings.add_child(button)
		_order_buttons[column] = button

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width + SCROLL_ROOM, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_list)
	_nobody = Widgets.label("Nobody.")
	Widgets.tint(_nobody, Widgets.INK_FADED)
	body.add_child(_nobody)
	var bottom := HBoxContainer.new()
	body.add_child(bottom)
	_chosen_line = Widgets.label()
	_chosen_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_chosen_line)
	_free = Widgets.button("Make idle")
	_free.tooltip_text = "Takes them off their job, so they can be given another"
	_free.pressed.connect(func() -> void:
		person_freed.emit(chosen)
		_wait = 0.0
	)
	bottom.add_child(_free)


func open(sim: Colony) -> void:
	_sim = sim
	visible = true
	_make_rows()


func refresh(delta: float) -> void:
	if not visible:
		return
	stay_on_screen()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH_SECONDS
	# People move in and out of a list as they change, but don't shuffle about.
	if _who() != _listed:
		_make_rows()
	else:
		_fill_rows()


## Says who should be in the list, whatever order they are in.
func _who() -> String:
	var ids := []
	for settler in _sim.settlers:
		if _passes(settler):
			ids.append(settler.id)
	return "%d %d %s" % [_filter, _sim.dead.size() if _filter == Filter.DEAD else 0, ids]


func _passes(settler: Settler) -> bool:
	match _filter:
		Filter.IDLE:
			return settler.site == 0
		Filter.WORKING:
			return settler.site != 0
		Filter.HUNGRY:
			return settler.hunger_state() != Settler.Hunger.FED
		Filter.WEAK:
			return settler.is_weak()
		Filter.DEAD:
			return false
	return true


func _make_rows() -> void:
	_listed = _who()
	for filter in _filter_buttons:
		_filter_buttons[filter].set_pressed_no_signal(filter == _filter)
	for column in _order_buttons:
		_order_buttons[column].set_pressed_no_signal(column == _order)
	Widgets.clear(_list)
	_rows.clear()
	if _filter == Filter.DEAD:
		for who in _sim.dead:
			_list.add_child(Widgets.label("%s died on %s" % [who["name"], Calendar.text(who["day"])]))
	else:
		var order := []
		for settler in _sim.settlers:
			if _passes(settler):
				order.append([_rank(settler), settler.name, settler.id])
		order.sort()
		for entry: Array in order:
			_rows[entry[2]] = _add_row(entry[2])
	_nobody.visible = _list.get_child_count() == 0
	_fill_rows()


func _rank(settler: Settler) -> Variant:
	match _order:
		Order.TRADE:
			return -settler.skill
		Order.DOING:
			return settler.site
		Order.FOOD:
			return -settler.hunger
		Order.HEALTH:
			return settler.health
	return 0


func _add_row(id: int) -> Dictionary:
	var button := Widgets.button("", true)
	button.theme_type_variation = "RowButton"
	button.custom_minimum_size.y = ROW_HEIGHT
	button.pressed.connect(func() -> void:
		chosen = id
		_fill_rows()
		person_chosen.emit(id)
	)
	_list.add_child(button)
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 8
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", GAP)
	button.add_child(line)
	var parts := {"button": button}
	for column: int in COLUMNS:
		var part: Control
		if column == Order.FOOD or column == Order.HEALTH:
			part = Widgets.bar()
		else:
			part = Widgets.label()
			part.clip_text = true
		part.custom_minimum_size.x = COLUMNS[column][1]
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(part)
		parts[column] = part
	return parts


func _fill_rows() -> void:
	var weak := 0
	for settler in _sim.settlers:
		weak += int(settler.is_weak())
	var away := _sim.away_count()
	_summary.text = "%s: %d idle, %d at work. %d hungry, %d weak, %d housed. %d died." % [
		Widgets.people(_sim.settlers.size()), _sim.idle_count(),
		_sim.settlers.size() - _sim.idle_count(), _sim.count_hungry(), weak,
		mini(_sim.homes(), _sim.settlers.size()), _sim.dead.size(),
	]
	if away > 0:
		_summary.text += " %d more away exploring." % away
	var who := _sim.settler_by_id(chosen)
	_free.disabled = who == null or who.site <= 0
	_chosen_line.text = "Click someone to find them on the map."
	if who != null:
		_chosen_line.text = "%s: %s" % [who.name, Widgets.person_doing(_sim, who)]
	for id in _rows:
		var settler := _sim.settler_by_id(id)
		var parts := _rows[id]
		parts["button"].set_pressed_no_signal(id == chosen)
		parts[Order.NAME].text = settler.name
		parts[Order.TRADE].text = Widgets.SKILLS[settler.skill].capitalize()
		parts[Order.DOING].text = Widgets.sentence(Widgets.person_doing(_sim, settler))
		var full := 1.0 - settler.hunger / float(B.STARVING_AT)
		Widgets.fill_bar(parts[Order.FOOD], full, settler.hunger_state())
		var health := settler.health_percent()
		Widgets.fill_bar(
			parts[Order.HEALTH], health / 100.0, 2 if health < 50 else (1 if health < 80 else 0)
		)
