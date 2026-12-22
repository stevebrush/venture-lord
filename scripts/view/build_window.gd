extends "res://scripts/view/float_window.gd"
## Everything that can be built: a picture, what it is for and what it costs, in tabs by
## what it is for. Choosing one closes this, to put it somewhere on the map.

signal building_chosen(kind: String)

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")

const PICTURE := Vector2(78, 52)
const TEXT_WIDTH := 330.0
const COST_WIDTH := 96.0
const MOST_HEIGHT := 560.0

enum Tab { SHELTER, FOOD, ORDER }

const TABS := {Tab.SHELTER: "Shelter", Tab.FOOD: "Food", Tab.ORDER: "Order"}
const TAB_OF := {
	Defs.LUMBER_CAMP: Tab.SHELTER, Defs.STOREHOUSE: Tab.SHELTER, Defs.BUNKHOUSE: Tab.SHELTER,
	Defs.COOK_FIRE: Tab.FOOD, Defs.WELL: Tab.FOOD, Defs.FISHING_STAGE: Tab.FOOD, Defs.HUNTING_CAMP: Tab.FOOD,
	Defs.FIELD: Tab.FOOD,
	Defs.CHAPEL: Tab.ORDER, Defs.GRAVEYARD: Tab.ORDER, Defs.WATCH_HOUSE: Tab.ORDER,
}

var rows: Dictionary[String, Dictionary] = {}  ## Kind to its controls.
var tabs: Dictionary[int, Button] = {}
var tab := Tab.SHELTER
var _sim: Colony

var _list: VBoxContainer
var _scroll: ScrollContainer


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_title.text = "Build"
	tabs = Widgets.tabs(body, TABS, func(chosen: int) -> void:
		tab = chosen as Tab
		refresh(_sim)
	)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)
	for kind in Defs.CAN_BUILD:
		rows[kind] = _add_row(kind)


## `picture_of` takes a kind of building and gives its texture.
func set_pictures(picture_of: Callable) -> void:
	for kind in rows:
		rows[kind]["picture"].texture = picture_of.call(kind)


## Turns to the tab a kind of building is in.
func show_tab_of(kind: String) -> void:
	tab = TAB_OF.get(kind, Tab.SHELTER)
	refresh(_sim)


func refresh(sim: Colony) -> void:
	_sim = sim
	if not visible or sim == null:
		return
	for each in tabs:
		tabs[each].set_pressed_no_signal(each == tab)
	for kind in rows:
		var row := rows[kind]
		var unlock := Construction.waits_for(sim, kind)
		var waits := Widgets.waits_for(unlock)
		var is_locked := waits[0] != ""
		# Fields stay a surprise until there is something to plant in them.
		row["button"].visible = unlock != Defs.Unlock.LATER and unlock != Defs.Unlock.SEED and TAB_OF.get(kind, Tab.SHELTER) == tab
		row["button"].disabled = is_locked
		row["picture"].modulate = Color(0.35, 0.30, 0.25, 0.45) if is_locked else Color.WHITE
		row["text"].text = waits[1] if is_locked else Widgets.purpose(kind)
		row["cost"].text = waits[0] if is_locked else cost(kind)
		row["crew"].text = "" if is_locked else Widgets.people(Defs.DEFS[kind]["workers"])
		var can_pay := Construction.lumber_problem(sim, kind) == ""
		var can_staff: bool = sim.idle_count() >= int(Defs.DEFS[kind]["workers"])
		Widgets.tint(row["crew"], Widgets.INK if can_staff else Widgets.WAX)
		Widgets.tint(row["name"], Widgets.INK_FADED if is_locked else Widgets.INK)
		# Red is for what stops it being started.
		Widgets.tint(row["cost"], Widgets.INK_FADED if is_locked else (Widgets.INK if can_pay else Widgets.WAX))
	_scroll.custom_minimum_size = Vector2(
		_list.get_combined_minimum_size().x + 14.0, minf(_list.get_combined_minimum_size().y, MOST_HEIGHT)
	)
	stay_on_screen()


static func cost(kind: String) -> String:
	if kind == Defs.FIELD:
		return "%d seed corn" % B.SEED_PER_FIELD
	var lumber: int = Defs.DEFS[kind]["timber"]
	return "%d lumber" % lumber if lumber > 0 else "no lumber"


func _add_row(kind: String) -> Dictionary:
	var def: Dictionary = Defs.DEFS[kind]
	var button := Widgets.button("")
	button.theme_type_variation = "RowButton"
	button.custom_minimum_size = Vector2(PICTURE.x + TEXT_WIDTH + COST_WIDTH + 44.0, PICTURE.y + 14.0)
	button.pressed.connect(func() -> void: building_chosen.emit(kind))
	_list.add_child(button)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	line.add_theme_constant_override("separation", 12)
	button.add_child(line)
	var picture := TextureRect.new()
	picture.custom_minimum_size = PICTURE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	line.add_child(picture)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(column)
	var name_label := Widgets.label(def["name"])
	name_label.add_theme_font_size_override("font_size", 17)
	column.add_child(name_label)
	var text := Widgets.small()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = TEXT_WIDTH
	column.add_child(text)
	var price := Widgets.label()
	price.custom_minimum_size.x = COST_WIDTH
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var crew := Widgets.label()
	crew.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var takes := VBoxContainer.new()
	takes.add_theme_constant_override("separation", 1)
	takes.alignment = BoxContainer.ALIGNMENT_CENTER
	takes.add_child(price)
	takes.add_child(crew)
	line.add_child(takes)
	for part: Control in [line, picture, column, name_label, text, takes, price, crew]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return {"button": button, "picture": picture, "name": name_label, "text": text, "cost": price, "crew": crew}
