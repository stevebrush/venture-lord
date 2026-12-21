extends VBoxContainer
## The list of everyone in the colony, for choosing who works on a building. A
## page of the building window.

## The player is done. `chosen` is false if they backed out.
signal finished(workers: Array[int], chosen: bool)

enum Filter { EVERYONE, IDLE, CARPENTERS, WOODSMEN }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const FILTERS := {
	Filter.EVERYONE: "Everyone",
	Filter.IDLE: "Idle",
	Filter.CARPENTERS: "Carpenters",
	Filter.WOODSMEN: "Woodsmen",
}
const LIST_SIZE := Vector2(520, 330)
const ROW_HEIGHT := 28.0
const BIG_CREW := 20  ## From here on, people can be added a handful at a time.
const HANDFUL := 5

var _sim: Colony
var _building: Building
var _picked: Array[int] = []
var _taken: Array[int] = []  ## People who are going somewhere else already.
var _began_with := 0
var _filter := Filter.EVERYONE

var _needs: Label
var _summary: Label
var _list: VBoxContainer
var _scroll: ScrollContainer
var _rows: Dictionary[int, Dictionary] = {}  ## Settler id to their row.
var _filter_buttons: Dictionary[int, Button] = {}
var _use: Button
var _handfuls: Array[Button] = []


func _init() -> void:
	visible = false
	add_theme_constant_override("separation", 8)
	_needs = Widgets.label()
	add_child(_needs)

	var top := HBoxContainer.new()
	add_child(top)
	for filter: int in FILTERS:
		var button := Widgets.button(FILTERS[filter], true)
		button.pressed.connect(_show_only.bind(filter))
		top.add_child(button)
		_filter_buttons[filter] = button
	top.add_child(Widgets.gap())
	for step: int in [-HANDFUL, HANDFUL]:
		var button := Widgets.button(("+%d" if step > 0 else "−%d") % absi(step))
		button.pressed.connect(_change_by.bind(step))
		top.add_child(button)
		_handfuls.append(button)
	var clear := Widgets.button("Untick all")
	clear.pressed.connect(func() -> void:
		_picked.clear()
		_refresh()
	)
	top.add_child(clear)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = LIST_SIZE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	_scroll.add_child(_list)

	var bottom := HBoxContainer.new()
	add_child(bottom)
	_summary = Widgets.label()
	bottom.add_child(_summary)
	bottom.add_child(Widgets.gap())
	var back := Widgets.button("Back")
	back.pressed.connect(close)
	bottom.add_child(back)
	_use = Widgets.button("")
	_use.pressed.connect(func() -> void:
		visible = false
		finished.emit(_picked, true)
	)
	bottom.add_child(_use)


## Opens with these people ticked. Anyone in `taken` can't be chosen.
func open(sim: Colony, building: Building, workers: Array[int], taken: Array[int] = []) -> void:
	_sim = sim
	_building = building
	_taken = taken
	_began_with = workers.size()
	_picked = workers.duplicate()
	_make_rows()
	_show_only(Filter.EVERYONE)
	_scroll.scroll_vertical = 0
	visible = true


## Goes back without changing anything.
func close() -> void:
	visible = false
	finished.emit(_picked, false)


func _show_only(filter: Filter) -> void:
	_filter = filter
	_refresh()


## One row each: those already ticked, then those best suited to the work.
func _make_rows() -> void:
	Widgets.clear(_list)
	_rows.clear()
	var order := Crews.candidates(_sim, _building)
	for first: bool in [true, false]:
		for id in order:
			if _picked.has(id) == first:
				_add_row(_sim.settler_by_id(id))


func _add_row(settler: Settler) -> void:
	var button := Widgets.button("", true)
	button.theme_type_variation = "RowButton"
	button.custom_minimum_size.y = ROW_HEIGHT
	button.pressed.connect(_toggle.bind(settler.id))
	_list.add_child(button)
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 8
	line.offset_right = -8
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	if not Crews.is_free_for(settler, _building):
		button.tooltip_text = "They have a job already. Take them off it first, where they work."
	var box := Widgets.picture()
	line.add_child(box)
	var name_label := Widgets.label(settler.name)
	name_label.custom_minimum_size.x = 180
	var skill := Widgets.label(Widgets.SKILLS[settler.skill].capitalize())
	skill.custom_minimum_size.x = 90
	var site := _sim.building_by_id(settler.site)
	var where := "Idle" if site == null else site.title()
	if settler.site < 0 or _taken.has(settler.id):
		where = "Exploring"
	var state := Widgets.person_state(settler)
	if state == "" and settler.dislikes(_building.work_kind()):
		state = "would hate it"
	var doing := Widgets.label(where if state == "" else "%s, %s" % [where, state])
	for part: Label in [name_label, skill, doing]:
		line.add_child(part)
	for part: Control in [line, box, name_label, skill, doing]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows[settler.id] = {"button": button, "box": box, "labels": [name_label, skill, doing]}


func _toggle(id: int) -> void:
	if _picked.has(id):
		_picked.erase(id)
	elif _can_add(id):
		_picked.append(id)
	_refresh()


## Ticks the next few best people, or unticks the last few.
func _change_by(step: int) -> void:
	for i in absi(step):
		if step < 0:
			_picked.pop_back()
			continue
		for id in Crews.candidates(_sim, _building):
			if not _picked.has(id) and _can_add(id):
				_picked.append(id)
				break
	_refresh()


func _can_add(id: int) -> bool:
	if _taken.has(id):
		return false
	var settler := _sim.settler_by_id(id)
	return Crews.is_free_for(settler, _building) and _picked.size() < Crews.workers_max(_sim, _building)


func _refresh() -> void:
	for filter in _filter_buttons:
		_filter_buttons[filter].set_pressed_no_signal(filter == _filter)
	for id in _rows:
		var settler := _sim.settler_by_id(id)
		var picked := _picked.has(id)
		var can_pick := picked or _can_add(id)
		var button: Button = _rows[id]["button"]
		button.visible = _passes(settler)
		button.disabled = not can_pick
		button.set_pressed_no_signal(picked)
		_rows[id]["box"].texture = Widgets.icon("box_ticked" if picked else "box")
		_rows[id]["box"].modulate.a = 1.0 if can_pick else 0.4
		for part: Label in _rows[id]["labels"]:
			Widgets.tint(part, Widgets.INK if can_pick else Color(Widgets.INK_FADED, 0.75))

	var count := _picked.size()
	var most := _building.workers_full()
	var varies := _building.crew_varies()
	var fewest := _building.workers_fewest() if varies else maxi(1, Crews.crew_to_choose(_sim, _building))
	if not varies:
		_needs.text = "Takes %s." % Widgets.people(most)
	elif fewest > 1:
		_needs.text = "Takes %d–%d people." % [fewest, most]
	else:
		_needs.text = "Takes up to %d people." % most
	if count >= most:
		_needs.text += " Untick someone to choose another."
	elif count >= Crews.workers_max(_sim, _building):
		_needs.text += " There are no %s left for more." % Crews.TOOL_NAMES.get(Tools.needed_at(_building), "tools")
	elif not _rows.keys().any(func(id: int) -> bool: return not _picked.has(id) and _can_add(id)):
		_needs.text += " Nobody else is idle."

	_summary.text = "%d chosen" % count
	var days := Construction.days_to_build(_sim, _building, _picked)
	if count > 0 and count < fewest:
		_summary.text += ", %d more needed" % (fewest - count)
	elif days > 0 and not _building.done:
		_summary.text += ", %s of building" % Widgets.about(days)
	Widgets.tint(_summary, Widgets.WAX if count < fewest else Widgets.INK)

	var emptying := count == 0 and not _sim.workers_at(_building.id).is_empty()
	_use.text = "Send everyone home" if emptying else "Use %s" % Widgets.people(count)
	if count == 0 and _building.kind == Defs.PARTY and _began_with > 0:
		emptying = true
		_use.text = "Send nobody"
	for button in _handfuls:
		button.visible = varies and most >= BIG_CREW
	_use.disabled = not emptying and (count < fewest or Crews.workers_problem(_sim, _building, _picked) != "")


func _passes(settler: Settler) -> bool:
	match _filter:
		Filter.IDLE:
			return settler.is_idle()
		Filter.CARPENTERS:
			return settler.skill == B.Skill.CARPENTER
		Filter.WOODSMEN:
			return settler.skill == B.Skill.WOODSMAN
	return true
