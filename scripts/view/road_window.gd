extends "res://scripts/view/float_window.gd"
## While roads are drawn: what the stretch under the mouse would take, or else all that is drawn and not cleared yet. "Done" goes
## back to the game, which waits meanwhile. See roads.gd.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Roads := preload("res://scripts/sim/roads.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")

const WIDE := 300.0

var removes: CheckButton  ## Whether dragging takes roads up.
var done: Button

var _hint: Label
var _rows := RowGrid.new()


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_title.text = "Roads"
	_hint = Widgets.paragraph(WIDE)
	body.add_child(_hint)
	body.add_child(_rows)
	removes = Widgets.switch("Remove roads", "Drag over a road to take it up. Or hold Shift")
	body.add_child(removes)
	done = Widgets.button("Done")
	done.theme_type_variation = "GoButton"
	done.custom_minimum_size.y = 40.0
	done.pressed.connect(func() -> void: closed.emit())
	body.add_child(done)
	visibility_changed.connect(func() -> void: removes.button_pressed = false)


## `stretch` is what is being drawn, without whatever is in its way, and `problem` why there can't be any of it.
func refresh(sim: Colony, stretch: Array[Vector2i], is_drawing: bool, is_removing: bool, problem: String) -> void:
	var cells := stretch
	if not is_drawing:
		cells = []
		cells.assign(sim.map.road_plan.keys())
	_rows.visible = not is_removing and not cells.is_empty()
	if is_removing:
		_hint.text = "Drag over a road to take it up."
	elif is_drawing:
		_hint.text = problem if cells.is_empty() else "Let go to add this stretch."
	else:
		_hint.text = "Drag on the ground to draw a road. Buildings beside it serve others along it from up to twice as far." if cells.is_empty() else "People start when you're done."
	Widgets.tint(_hint, Widgets.WAX if is_drawing and not is_removing and cells.is_empty() else Widgets.INK)
	if _rows.visible:
		var trees := cells.filter(func(cell: Vector2i) -> bool: return sim.map.trees.has(cell)).size()
		var idle := sim.idle_count()
		var rows: Array[Dictionary] = [
			{"heading": "Length", "text": Widgets.feet(cells.size())},
			{"heading": "Time", "text": "about %s" % Widgets.days(Roads.days_for(sim, cells))},
			{"heading": "Trees", "text": "%d to clear" % trees if trees > 0 else "None in the way"},
		]
		var lumber := Roads.lumber_for(sim, cells)
		var spare := maxi(0, Construction.lumber_to_spare(sim))
		rows.append({
			"heading": "Lumber", "text": "None" if lumber == 0 else "%d for the marsh, as it is laid" % lumber if lumber <= spare else "%d for the marsh. The rest waits, with %d to spare" % [lumber, spare],
			"tint": Widgets.INK if lumber <= spare else Widgets.AMBER,
		})
		rows.append({
			"heading": "Workers", "text": "%d of up to %d" % [mini(idle, Roads.CREW), Roads.CREW] if idle > 0 else "Nobody is idle to clear it",
			"tint": Widgets.INK if idle > 0 else Widgets.WAX,
		})
		_rows.show_rows(rows)
	reset_size()
	stay_on_screen()
