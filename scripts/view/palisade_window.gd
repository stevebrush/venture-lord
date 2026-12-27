extends "res://scripts/view/float_window.gd"
## Up while a palisade is planned, or a change to one: what it would cost and what it would protect,
## going by what is drawn so far. The map does the rest. See wall_tool.gd.

signal agreed
signal drawing_turned  ## Go on drawing, or stop.
signal begun_again

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const WallTool := preload("res://scripts/view/wall_tool.gd")
const WarWords := preload("res://scripts/view/war_words.gd")

const WIDTH := 400.0

var build: Button
var draw_on: Button
var again: Button
var problem: Label

var _hint: Label
var _rows: RowGrid


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	body.custom_minimum_size.x = WIDTH
	_hint = Widgets.paragraph(WIDTH)
	Widgets.tint(_hint, Widgets.INK_FADED)
	body.add_child(_hint)
	_rows = RowGrid.new()
	body.add_child(_rows)
	problem = Widgets.paragraph(WIDTH)
	Widgets.tint(problem, Widgets.WAX)
	body.add_child(problem)
	var buttons := HBoxContainer.new()
	body.add_child(buttons)
	draw_on = Widgets.button("")
	draw_on.pressed.connect(func() -> void: drawing_turned.emit())
	buttons.add_child(draw_on)
	again = Widgets.button("Start again")
	again.pressed.connect(func() -> void: begun_again.emit())
	buttons.add_child(again)
	buttons.add_child(Widgets.gap())
	build = Widgets.button("")
	build.theme_type_variation = "GoButton"
	build.pressed.connect(func() -> void: agreed.emit())
	buttons.add_child(build)


## `crew` is how many would begin on it.
func refresh(sim: Colony, tool: WallTool, crew: int) -> void:
	if not visible:
		return
	var is_change := tool.edits != 0
	_title.text = "Change the palisade" if is_change else "Palisade"
	match tool.doing:
		WallTool.Doing.DRAWING:
			_hint.text = "Click on the ground where the wall should start." if tool.corners.is_empty() else "Click for each corner. The first one again takes it right round. Right-click takes back the last, and Escape ends it."
		WallTool.Doing.MOVING:
			_hint.text = "Click where this corner should go."
		_:
			_hint.text = "There is a bulwark at every corner. Drag one to move it. Click the wall to add a gate or another corner."
	_rows.visible = tool.made != null
	if _rows.visible:
		_rows.show_rows(WarWords.plan_rows(sim, tool, crew))
	problem.text = tool.problem
	problem.visible = tool.made != null and tool.problem != "" and tool.doing == WallTool.Doing.LOOKING
	draw_on.text = "Stop drawing" if tool.doing == WallTool.Doing.DRAWING else "Go on drawing"
	draw_on.visible = not tool.corners.is_empty() and not tool.is_round()
	again.text = "As it was" if is_change else "Start again"
	again.visible = not tool.corners.is_empty()
	build.text = "Make the changes" if is_change else "Build it"
	build.disabled = tool.made == null or tool.problem != "" or crew == 0 or tool.doing != WallTool.Doing.LOOKING or not tool.has_changes(sim)
	stay_on_screen()
