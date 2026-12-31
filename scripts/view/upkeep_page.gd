extends VBoxContainer
## The page of a building's window that says how reliable it is, where buildings break down, like the one for a ride in
## RollerCoaster Tycoon: its reliability, its down-time, its inspections and what fixing it has cost. See repairs.gd.

signal ordered(command: Dictionary)

const Calendar := preload("res://scripts/sim/calendar.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const IntervalRow := preload("res://scripts/view/interval_row.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const POOR := 75  ## Percent of reliability, below which it shows yellow,
const BAD := 50  ## and red.
const NUMBER_WIDTH := 44.0

var _meters: GridContainer
var _reliable: ProgressBar
var _reliable_text: Label
var _down: ProgressBar
var _down_text: Label
var _rows: RowGrid
var _often: IntervalRow
var _id := 0


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_meters = GridContainer.new()
	_meters.columns = 3
	_meters.add_theme_constant_override("h_separation", 10)
	_meters.add_theme_constant_override("v_separation", 6)
	add_child(_meters)
	_reliable = _add_meter("Reliability")
	_reliable_text = _meters.get_child(-1)
	_down = _add_meter("Down-time")
	_down_text = _meters.get_child(-1)
	_down.tooltip_text = "How much of the last %d days it stood broken" % Repairs.LATELY
	_rows = RowGrid.new()
	_rows.wraps = true
	add_child(_rows)
	_often = IntervalRow.new()
	_often.chosen.connect(func(days: int) -> void: ordered.emit({"type": "inspect_every", "id": _id, "days": days}))
	add_child(_often)


func _add_meter(heading: String) -> ProgressBar:
	var said := Widgets.label()
	said.text = heading
	Widgets.tint(said, Widgets.INK_FADED)
	_meters.add_child(said)
	var bar := Widgets.bar()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meters.add_child(bar)
	var number := Widgets.label()
	number.custom_minimum_size.x = NUMBER_WIDTH
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_meters.add_child(number)
	return bar


func show_state(sim: Colony, building: Building, rows: Array[Dictionary]) -> void:
	_id = building.id
	var state := Repairs.reliability(building)
	Widgets.fill_bar(_reliable, state / 100.0, 2 if state < BAD else 1 if state < POOR else 0)
	_reliable_text.text = "%d%%" % state
	var down := Repairs.down_time(sim, building)
	Widgets.fill_bar(_down, down / 100.0, 2 if down >= Repairs.MUCH_DOWN else 1)
	_down_text.text = "%d%%" % down
	Widgets.tint(_down_text, Widgets.WAX if down >= Repairs.MUCH_DOWN else Widgets.INK)
	_rows.show_rows(rows)
	_often.visible = has_inspections(building)
	_often.show_choice(building.inspect_every)


## A bulwark only closes if raiders burn it, so nobody looks one over.
static func has_inspections(building: Building) -> bool:
	return int(Repairs.WEARS.get(building.kind, 0)) > 0


## Whether there is something here that the player should see to, for a dot on its tab.
static func is_wanting(sim: Colony, building: Building) -> bool:
	return not building.renewing and (building.broken and not Repairs.is_seen_to(sim) or Repairs.down_time(sim, building) >= Repairs.MUCH_DOWN)


## What it says, with the "button" that each may have, which goes in the bar at the top of the window.
static func rows_for(sim: Colony, building: Building, order: Callable) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var id := building.id
	var is_reached := Repairs.is_seen_to(sim)
	rows.append({
		"heading": "Now", "tint": Widgets.WAX if building.broken and not building.renewing else Widgets.INK,
		"text": "Being rebuilt, %d%% done" % (building.renewed * 100 / Repairs.FULL) if building.renewing else "Broken. It takes %d lumber to fix" % Repairs.lumber_to_mend(building) if building.broken else "Working",
	})
	rows.append({"heading": "Carpenters", "text": "Hired" if is_reached else "None hired", "tint": Widgets.INK if is_reached else Widgets.WAX})
	if has_inspections(building):
		var ago := Repairs.since_inspected(sim, building)
		var row := {"heading": "Inspected", "text": "Not yet" if building.inspected_on <= building.built_on else "Today" if ago == 0 else "%s ago" % Widgets.days(ago)}
		if Repairs.overdue(sim, building) >= Repairs.LATE:
			row["tint"] = Widgets.WAX
		if is_reached and not building.renewing:
			var on := not building.mend_first
			row["button"] = "Send a carpenter" if on else "Don't send one"
			row["action"] = func() -> void: order.call({"type": "mend_first", "id": id, "on": on})
		rows.append(row)
	rows.append({"heading": "Broken down", "text": "Never" if building.breakdowns == 0 else "Once" if building.breakdowns == 1 else "%d times" % building.breakdowns})
	rows.append({"heading": "Repairs", "text": "%d lumber" % Repairs.lumber_used(building)})
	if has_inspections(building):
		var age := {"heading": "Built", "text": "%s, %s ago" % [Calendar.text(building.built_on), _age_text(Repairs.age(sim, building))]}
		if Repairs.age(sim, building) == 0:
			age["text"] = "Today"
		if Repairs.may_renew(sim, building):
			var on := not building.renewing
			age["button"] = "Rebuild it (%d lumber)" % Repairs.lumber_to_renew(building) if on else "Stop rebuilding"
			age["dot"] = on and Repairs.down_time(sim, building) >= Repairs.MUCH_DOWN
			age["action"] = func() -> void: order.call({"type": "renew", "id": id, "on": on})
		rows.append(age)
	return rows


static func _age_text(days: int) -> String:
	if days < 60:
		return Widgets.days(days)
	var months := roundi(days / 30.4)
	return "%d months" % months if months < 24 else "%d years" % (months / 12)
