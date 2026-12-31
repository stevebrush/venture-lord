extends VBoxContainer
## The part of a window that shows what has just become possible: a kind of building, or an expedition, with
## its picture and what it is for.

const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const PICTURE := Vector2(125, 90)

static var building_picture: Callable  ## Takes a kind of building, and gives its picture.
static var trip_picture: Callable  ## The same for an Expedition.Goal.
static var road_picture: Callable  ## That of a road, which takes nothing.

var _heading: Label
var _picture: TextureRect
var _purpose: Label


func _init(width: float) -> void:
	add_theme_constant_override("separation", 8)
	add_child(HSeparator.new())
	_heading = Widgets.label("")
	add_child(_heading)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 16)
	add_child(across)
	_picture = Widgets.scene_picture(PICTURE)
	across.add_child(_picture)
	_purpose = Widgets.paragraph(width - PICTURE.x - 16.0)
	_purpose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	across.add_child(_purpose)
	hide()


## Shows it if it can be built now, and nothing for "" or what still has to wait.
func show_building(sim: Colony, kind: String) -> void:
	visible = kind != "" and Construction.waits_for(sim, kind) == Defs.Unlock.NONE
	if visible:
		_show("New building unlocked", building_picture, kind, "%s. %s" % [Defs.DEFS[kind]["name"], Widgets.purpose(kind, sim.picks_work)])


## What a building that stands can now be made into, or nothing with "".
func show_upgrade(kind: String, text: String) -> void:
	visible = kind != ""
	if visible:
		_show("New upgrade unlocked", building_picture, kind, text)


## That people can lay roads, if they can.
func show_roads(can_be_laid: bool) -> void:
	visible = can_be_laid
	if visible:
		_show("Roads unlocked", func(_which: Variant) -> Texture2D: return road_picture.call() if road_picture.is_valid() else null, null, "People walk twice as fast on a road, and buildings beside it serve others along it from farther off. Draw them with the Roads button at the top of the screen.")


## For an Expedition.Goal, or less than 0 for none.
func show_trip(sim: Colony, goal: int) -> void:
	visible = goal >= 0
	if visible:
		_show("New expedition unlocked", trip_picture, goal, "%s. %s" % [Widgets.goal_title(sim, goal as Expedition.Goal), Widgets.goal_purpose(sim, goal as Expedition.Goal)])


## For something else that a party can go to do there.
func show_errand(goal: Expedition.Goal, text: String) -> void:
	show()
	_show("New expedition unlocked", trip_picture, goal, text)


func _show(heading: String, pictures: Callable, which: Variant, text: String) -> void:
	_heading.text = heading
	_picture.texture = pictures.call(which) if pictures.is_valid() else null
	_purpose.text = text
