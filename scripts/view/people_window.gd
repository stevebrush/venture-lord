extends "res://scripts/view/float_window.gd"
## Everyone in the colony: what they are doing, how hungry they are and how they
## are faring. Click someone to find them on the map.

signal person_chosen(id: int)
## The player wants to see a place where people work.
signal building_chosen(id: int)

enum Filter { EVERYONE, IDLE, WORKING, HUNGRY, SICK, THOUGHTS, JOBS, DEAD, DOING }
enum Order { NAME, TRADE, DOING, FOOD, MORALE }

const Shifts := preload("res://scripts/sim/shifts.gd")
const Building := preload("res://scripts/sim/building.gd")
const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const CrowdList := preload("res://scripts/view/crowd_list.gd")
const Faces := preload("res://scripts/view/faces.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Housing := preload("res://scripts/sim/housing.gd")

const FILTERS := {
	Filter.EVERYONE: "Everyone", Filter.DOING: "Actions", Filter.IDLE: "Idle", Filter.WORKING: "Working",
	Filter.HUNGRY: "Hungry", Filter.SICK: "Sick", Filter.THOUGHTS: "Thoughts", Filter.JOBS: "Jobs", Filter.DEAD: "Died",
}
const COLUMNS := {
	Order.NAME: ["Name", 168.0], Order.TRADE: ["Trade", 84.0], Order.DOING: ["Doing", 218.0],
	Order.FOOD: ["Food", 84.0], Order.MORALE: ["Morale", 84.0],
}
## Which of them there are where people choose their own work. The groups under "Actions" and "Thoughts" say the rest.
const SIMPLE: Array[Filter] = [Filter.EVERYONE, Filter.DOING, Filter.THOUGHTS, Filter.JOBS, Filter.DEAD]
const SIMPLE_WIDTH := 460.0
const LONGEST := 372.0  ## How tall the list is before it scrolls.
const ROW_HEIGHT := 26.0
const GAP := 10
const SCROLL_ROOM := 20.0
const UNHAPPY_AT := 55
const PLACE := Vector2(SIDE, TOP)
const REFRESH_SECONDS := 0.25

var chosen := -1  ## The id of whoever is pointed out on the map, or -1.

var _sim: Colony
var _filter := Filter.EVERYONE
var _jobs: Dictionary[int, Dictionary] = {}  ## Building id to its row.
var _thought := ""  ## Only those who think this, or do it, or "" for a list of them all.
var _crowds: CrowdList  ## That list, where people choose their own work.
var _order := Order.NAME
var _summary: Label
var _headings: HBoxContainer
var _filter_buttons: Dictionary[int, Button] = {}
var _order_buttons: Dictionary[int, Button] = {}
var _list: VBoxContainer
var _scroll: ScrollContainer
var _width := 0.0  ## Of all the columns.
var _nobody: Label
var _chosen_line: Label
var _mood: Label  ## How whoever is chosen feels, and why.
var _rows: Dictionary[int, Dictionary] = {}  ## Settler id to their row.
var _listed := ""  ## What the rows were last made for.
var _wait := 0.0


func _init() -> void:
	super(false, PLACE)
	_title.text = "People"
	_summary = Widgets.label()
	var tabs := Widgets.tab_line()
	body.add_child(tabs)
	body.add_child(_summary)
	for filter: int in FILTERS:
		var button := Widgets.button(FILTERS[filter], true)
		button.pressed.connect(func() -> void:
			_filter = filter as Filter
			_thought = ""
			_make_rows()
		)
		button.theme_type_variation = "TabButton"
		button.size_flags_vertical = Control.SIZE_SHRINK_END
		tabs.add_child(button)
		_filter_buttons[filter] = button

	var headings := HBoxContainer.new()
	_headings = headings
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
	_scroll = scroll
	_width = width
	scroll.custom_minimum_size.x = width + SCROLL_ROOM
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_list)
	fit(scroll, _list, LONGEST)
	_nobody = Widgets.label("Nobody.")
	Widgets.tint(_nobody, Widgets.INK_FADED)
	body.add_child(_nobody)
	_chosen_line = Widgets.label()
	_chosen_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_chosen_line)
	_mood = Widgets.label()
	_mood.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mood.custom_minimum_size.x = width
	Widgets.tint(_mood, Widgets.INK_FADED)
	body.add_child(_mood)


func _turn_to_first_tab() -> void:
	_filter = Filter.values()[0]
	_thought = ""


func open(sim: Colony) -> void:
	_sim = sim
	visible = true
	for filter in _filter_buttons:
		_filter_buttons[filter].visible = SIMPLE.has(filter) if sim.picks_work else filter != Filter.DOING
	_scroll.custom_minimum_size.x = SIMPLE_WIDTH if sim.picks_work else _width + SCROLL_ROOM
	_mood.custom_minimum_size.x = SIMPLE_WIDTH if sim.picks_work else _width
	for column: int in COLUMNS:
		_lay_out(_order_buttons[column], column)
	_order_buttons[Order.MORALE].text = "" if sim.picks_work else COLUMNS[Order.MORALE][0]
	if sim.picks_work and _order == Order.TRADE or _order == Order.FOOD:
		_order = Order.NAME
	_make_rows()


## Where people choose their own work there is only a name, a face and what they are doing.
func _lay_out(part: Control, column: Order) -> void:
	if not _sim.picks_work:
		return
	part.visible = column in [Order.NAME, Order.DOING, Order.MORALE]
	if column == Order.MORALE:
		part.custom_minimum_size.x = Faces.SIZE
		part.get_parent().move_child(part, 1)
	elif column == Order.DOING:
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL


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
	var groups: Array = []
	if _filter == Filter.JOBS:
		groups = places_with_work(_sim).map(func(each: Building) -> int: return each.id)
	elif _is_grouped() and _sim.picks_work:
		return str(_filter)  # Its rows see to themselves.
	elif _is_grouped():
		groups = [Widgets.all_complaints(_sim), Widgets.all_pleasures(_sim)]
	return "%s %d %d %s" % [groups, _filter, _sim.dead.size() if _filter == Filter.DEAD else 0, ids]


func show_jobs() -> void:
	_filter = Filter.JOBS


## Everywhere that has people or wants some, those with something wrong first.
static func places_with_work(sim: Colony) -> Array[Building]:
	var found := sim.buildings.filter(func(each: Building) -> bool:
		return Crews.needs_people(sim, each) or not sim.workers_at(each.id).is_empty()
	)
	var wanting := found.filter(func(each: Building) -> bool: return Widgets.is_wanting(sim, each))
	for place: Building in found:
		if not wanting.has(place):
			wanting.append(place)
	return wanting


## Whether the list is of thoughts and not of people.
func _is_grouped() -> bool:
	return _filter in [Filter.THOUGHTS, Filter.DOING] and _thought == ""


func _passes(settler: Settler) -> bool:
	match _filter:
		Filter.IDLE:
			return settler.is_idle() and not Crews.has_own_work(_sim, settler)
		Filter.WORKING:
			return settler.site != 0 or Crews.has_own_work(_sim, settler)
		Filter.HUNGRY:
			return settler.hunger_state() != Settler.Hunger.FED
		Filter.SICK:
			return settler.sick > 0
		Filter.THOUGHTS:
			return _thought != "" and Widgets.thoughts(_sim, settler).has(_thought)
		Filter.DOING:
			return _thought != "" and Widgets.sentence(Widgets.activity(_sim, settler)) == _thought
		Filter.JOBS, Filter.DEAD:
			return false
	return true


func _make_rows() -> void:
	_listed = _who()
	for filter in _filter_buttons:
		_filter_buttons[filter].set_pressed_no_signal(filter == _filter)
	for column in _order_buttons:
		_order_buttons[column].set_pressed_no_signal(column == _order)
	Widgets.clear(_list)
	_crowds = null
	_rows.clear()
	_jobs.clear()
	if _filter == Filter.JOBS:
		for place in places_with_work(_sim):
			_jobs[place.id] = Widgets.place_row(_list, func() -> void: building_chosen.emit(place.id))
	elif _filter == Filter.DEAD:
		for line in _died_of():
			var row := Widgets.label(line)
			_list.add_child(row)
		if not _sim.dead.is_empty():
			_list.add_child(HSeparator.new())
		for who in _sim.dead:
			_list.add_child(Widgets.label("%s died %s on %s" % [
				who["name"], who["of"] if who["of"] in ["exploring", "fighting"] else "of %s" % who["of"], Calendar.text(who["day"])
			]))
	elif _is_grouped() and _sim.picks_work:
		_crowds = CrowdList.new()
		_crowds.chosen.connect(func(what: String) -> void:
			_thought = what
			_make_rows()
		)
		_list.add_child(_crowds)
	elif _is_grouped():
		for group in Widgets.all_complaints(_sim):
			_list.add_child(_thought_row(group[0], group[1], Widgets.WAX))
		for group in Widgets.all_pleasures(_sim):
			_list.add_child(_thought_row(group[0], group[1], Widgets.LEAF))
	else:
		if _thought != "":
			var back := Widgets.button("‹ %s" % _thought if _sim.picks_work else "‹ All thoughts")
			back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			back.pressed.connect(func() -> void:
				_thought = ""
				_make_rows()
			)
			_list.add_child(back)
		var order := []
		for settler in _sim.settlers:
			if _passes(settler):
				order.append([_rank(settler), settler.name, settler.id])
		order.sort()
		for entry: Array in order:
			_rows[entry[2]] = _add_row(entry[2])
	_nobody.visible = _list.get_child_count() == 0
	_nobody.text = "Nobody has much to say." if _is_grouped() else "Nobody."
	if _filter == Filter.JOBS:
		_nobody.text = "Nobody has a job yet."
	_fill_rows()


## How many died, and of what, the commonest first.
func _died_of() -> Array[String]:
	var lines: Array[String] = []
	if not _sim.dead.is_empty():
		lines.append("%d dead" % _sim.dead.size())
	for each in Chapter.died_of(_sim):
		lines.append("%d: %s" % [each[1], Widgets.died_of(each[0])])
	return lines


## What people are doing, those that most are at first, or what they think, complaints first.
func _groups() -> Array[Dictionary]:
	var looks: Dictionary[String, Array] = {}
	for settler in _sim.settlers:
		var all: Array[String] = []
		if _filter == Filter.THOUGHTS:
			all = Widgets.thoughts(_sim, settler)
		else:
			all.append(Widgets.sentence(Widgets.activity(_sim, settler)))
		for what in all:
			if not looks.has(what):
				looks[what] = [] as Array[Faces.Look]
			looks[what].append(Faces.look(settler))
	var made: Array[Dictionary] = []
	if _filter == Filter.THOUGHTS:
		for group in Widgets.all_complaints(_sim):
			made.append({"what": group[1], "looks": looks[group[1]], "tint": Widgets.WAX})
		for group in Widgets.all_pleasures(_sim):
			made.append({"what": group[1], "looks": looks[group[1]], "tint": Widgets.LEAF})
		return made
	for what in looks:
		made.append({"what": what, "looks": looks[what]})
	made.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["looks"].size() > b["looks"].size() if a["looks"].size() != b["looks"].size() else a["what"] < b["what"]
	)
	return made


func _rank(settler: Settler) -> Variant:
	match _order:
		Order.TRADE:
			return "%d %s" % [9 - settler.skill, Widgets.trade(settler) if Widgets.trade(settler) != "" else "~"]  # The unskilled last.
		Order.DOING:
			return settler.site
		Order.FOOD:
			return -settler.hunger
		Order.MORALE:
			return settler.morale
	return 0


## Click one to see who they are.
func _thought_row(count: int, what: String, color: Color) -> Button:
	var button := Widgets.button("%s:  “%s”" % [Widgets.people(count), what])
	button.theme_type_variation = "RowButton"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = ROW_HEIGHT
	Widgets.tint(button, color)
	button.pressed.connect(func() -> void:
		_thought = what
		_make_rows()
	)
	return button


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
		if column == Order.MORALE and _sim.picks_work:
			part = Widgets.picture()
		elif column == Order.FOOD or column == Order.MORALE:
			part = Widgets.bar()
		else:
			part = Widgets.label()
			part.clip_text = true
		part.custom_minimum_size.x = COLUMNS[column][1]
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(part)
		parts[column] = part
		_lay_out(part, column)
	return parts


func _fill_rows() -> void:
	_sim.at_a_glance(_say_all)


func _say_all() -> void:
	var unhappy := 0
	for settler in _sim.settlers:
		unhappy += int(settler.morale < UNHAPPY_AT)
	var away := _sim.away_count()
	var idle := Shifts.idle_and_off(_sim)
	var off := idle.y
	_summary.text = "%s: %d idle, %d at work, %d sick. %d hungry, %d unhappy, %d housed. %d died." % [
		Widgets.people(_sim.settlers.size()), idle.x,
		_sim.settlers.size() - _sim.idle_count() - Health.count_sick(_sim), Health.count_sick(_sim),
		Food.count_hungry(_sim), unhappy,
		Housing.housed(_sim), _sim.dead.size(),
	]
	if off > 0 and not _sim.picks_work:
		_summary.text += " %d are between shifts." % off
	if _sim.picks_work:
		_summary.text = "%s: %d idle, %d sick, %d with no bed" % [Widgets.people(_sim.settlers.size()), idle.x, Health.count_sick(_sim), _sim.settlers.size() - Housing.housed(_sim)]
		if not _sim.children.is_empty():
			_summary.text += ". %s" % ("1 child" if _sim.children.size() == 1 else "%d children" % _sim.children.size())
	elif away > 0:
		_summary.text += " %d of them are out exploring." % away
	if _sim.day() < _sim.root_until:
		_summary.text += "\nThe neighbors' root saves half of the sick who would die, for %s more." % Widgets.days(_sim.root_until - _sim.day())
	_summary.visible = _filter == Filter.EVERYONE or not _sim.picks_work
	var is_people := not _is_grouped() and _filter not in [Filter.JOBS, Filter.DEAD]
	var who := _sim.settler_by_id(chosen) if is_people else null
	_headings.modulate.a = 1.0 if is_people else 0.0  # Keeps its room,
	_headings.visible = is_people or not _sim.picks_work  # but not where the lists are of faces.
	_chosen_line.text = "Click someone to find them on the map."
	if _crowds != null:
		_crowds.show_groups(_groups())
	for id in _jobs:
		var place := _sim.building_by_id(id)
		if place != null:
			Widgets.fill_place_row(_jobs[id], _sim, place, Widgets.site_line(_sim, place).trim_prefix(place.title() + ": "))
	if _filter == Filter.JOBS:
		_chosen_line.text = "Whatever needs something comes first. Click one to go there."
	elif _is_grouped():
		_chosen_line.text = "Complaints come first, the worst for morale at the top. Click one to see who says it."
	elif _filter == Filter.SICK and Health.count_sick(_sim) > 0:
		_chosen_line.text = Widgets.sentence(Widgets.sick_counts(_sim)) + "."
	if _sim.picks_work and who == null:
		_chosen_line.text = ""
	_mood.text = ""
	if who != null:
		_chosen_line.text = "%s: %s" % [who.name, Widgets.person_doing(_sim, who)]
		if _sim.picks_work and who.site > 0:
			_chosen_line.text += ". “%s”" % Widgets.WORK_WHY.get(Choosing.why(_sim, who), "")
		if who.sick > 0 and who.site != 0:
			_chosen_line.text += ", and %s" % Widgets.sick_from(who)
		var says: Array[String] = []
		for line in Widgets.thoughts(_sim, who):
			if line == Widgets.COMPLAINTS[B.Complaint.GRIEF]:
				line = "I miss %s" % who.mourns
			says.append("“%s.”" % line)
		var site := _sim.building_by_id(who.site)
		if not _sim.picks_work and who.prefers() != Defs.Work.NONE and (site == null or site.work_kind() != who.prefers()):
			says.append("Would sooner be %s." % Widgets.WORKS[who.prefers()])
		var spouse := _sim.settler_by_id(who.spouse)
		_mood.text = "%s%s%s%s by nature, and %s. %s" % [
			Widgets.trade_note(who), "Never had a summer here, and sickens easily. " if Health.is_first_summer(_sim, who) else "",
			"Married to %s. " % spouse.name if spouse != null else "", Widgets.sentence(Widgets.DEMEANORS[who.demeanor]), Widgets.mood(who.morale, who.spirits), " ".join(says)
		]
	for line: Label in [_chosen_line, _mood]:
		line.visible = line.text != "" and (is_people or not _sim.picks_work)
	for id in _rows:
		var settler := _sim.settler_by_id(id)
		var parts := _rows[id]
		parts["button"].set_pressed_no_signal(id == chosen)
		parts[Order.NAME].text = settler.name
		parts[Order.TRADE].text = Widgets.trade(settler).capitalize()
		parts[Order.DOING].text = Widgets.sentence(Widgets.sick_from(settler) if _filter == Filter.SICK else Widgets.person_doing(_sim, settler))
		var full := 1.0 - settler.hunger / float(B.DEAD_AT)
		Widgets.fill_bar(parts[Order.FOOD], full, settler.hunger_state())
		if _sim.picks_work:
			parts[Order.MORALE].texture = Faces.picture(Faces.look(settler))
			continue
		Widgets.fill_bar(parts[Order.MORALE], settler.morale / 100.0, (
			2 if settler.morale < B.WORKS_AGAIN_AT else (1 if settler.morale < UNHAPPY_AT else 0)
		))
