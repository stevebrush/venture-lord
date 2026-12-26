extends PanelContainer
## What can be done with one part of a palisade that is being planned: a corner, a gate or a
## stretch of wall. It opens beside the part that was clicked.

signal chosen(what: What)

const B := preload("res://scripts/sim/balance.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WallTool := preload("res://scripts/view/wall_tool.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

enum What { MOVE, BULWARK, GATE, ADD_CORNER, REMOVE_CORNER }

const BESIDE := Vector2(26, -20)
const WIDTH := 190.0

var buttons: Dictionary[What, Button] = {}
var spot := {}  ## What it is about. See WallTool.spot_at().

var _title: Label
var _about: Label


func _init() -> void:
	visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_title = Widgets.title()
	column.add_child(_title)
	_about = Widgets.paragraph(WIDTH)
	Widgets.tint(_about, Widgets.INK_FADED)
	column.add_child(_about)
	for what: What in What.values():
		buttons[what] = Widgets.button("")
		buttons[what].pressed.connect(func() -> void: chosen.emit(what))
		column.add_child(buttons[what])


func open(tool: WallTool, about: Dictionary) -> void:
	spot = about
	var is_corner: bool = spot["kind"] == WallTool.Spot.CORNER
	var is_gate: bool = spot["kind"] == WallTool.Spot.GATE
	var has_bulwark := tool.bulwarks.has(spot["cell"])
	_title.text = "Gate" if is_gate else "Wall" if not is_corner else "Bulwark" if has_bulwark else "Corner"
	_about.text = "%d men with matchlocks here would keep anyone from climbing %s of wall, each way." % [W.MEN_TO_COVER, Widgets.feet(W.BULWARK_REACH)]
	_about.visible = is_corner
	for what: What in What.values():
		buttons[what].visible = what in ([What.MOVE, What.BULWARK, What.REMOVE_CORNER] if is_corner else [What.GATE] if is_gate else [What.GATE, What.ADD_CORNER])
	buttons[What.MOVE].text = "Move"
	buttons[What.BULWARK].text = "Take out the bulwark" if has_bulwark else "Add a bulwark"
	buttons[What.GATE].text = "Take out the gate" if is_gate else "Add a gate"
	buttons[What.ADD_CORNER].text = "Add a corner"
	buttons[What.REMOVE_CORNER].text = "Remove"
	reset_size()
	show()


## Keeps it beside the place it is about, which is `at` on the screen,
## and clear of the window for the whole wall, which is `window`.
func follow(at: Vector2, window: Rect2) -> void:
	var screen := get_viewport_rect().size
	position = (at + BESIDE).clamp(Vector2(12, 62), screen - size - Vector2(12, 52))
	if window.intersects(Rect2(position, size)):
		position.x = minf(at.x - BESIDE.x, window.position.x - 8.0) - size.x
