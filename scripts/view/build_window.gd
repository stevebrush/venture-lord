extends "res://scripts/view/float_window.gd"
## Everything that can be built, as a strip of pictures, in tabs by what it is for. The strip
## scrolls sideways, as in RollerCoaster Tycoon, so that the window stays the same size
## however many there are. Choosing one says what it does and what it takes, and the Build
## button closes this, to put it somewhere on the map. The button is shut, and says why,
## while the colony can't start one.

## The player has pressed Build.
signal building_chosen(kind: String)
## The player wants the engineer to work out how to build this.
signal study_chosen(kind: String)

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")
const Research := preload("res://scripts/sim/research.gd")
const RowGrid := preload("res://scripts/view/row_grid.gd")
const Tools := preload("res://scripts/sim/tools.gd")

const PICTURE := Vector2(126, 76)
const TILE := Vector2(140, 108)
const GAP := 6
const WIDTH := 640.0  ## The strip shows four, and part of the next.
const STRIP_HEIGHT := TILE.y + 18.0  ## With its scroll bar.
const BUTTON := Vector2(220, 44)
const LINES := 3  ## Of what it is for, so that the window stays the same size.
const LINE_HEIGHT := 21.0
const LITTLE_WOOD := 5  ## Loads.
const DETAILS_HEIGHT := 122.0  ## Room for as many rows as any building needs.
const FACE := Vector2(45, 54)
const LOCKED := Color(0.35, 0.30, 0.25, 0.45)
const TOOL_HEADINGS := {B.Good.AXE: "Axes", B.Good.HOOKS: "Fish hooks", B.Good.MUSKET: "Muskets"}

## What the engineer works out, and why he hurries when it is pressing.
const STUDIED := {
	Defs.WELL: ["a well", "the water is making people sick"],
	Defs.KITCHEN: ["a kitchen", "so many are eating cold"],
	Defs.SMOKEHOUSE: ["a smokehouse", "the catch is going bad"],
	Defs.HOUSE: ["a house", "people want homes of their own"],
	Defs.CHAPEL: ["a chapel", "so many have died"],
	Defs.WATCH_HOUSE: ["a watch house", "food is being stolen"],
}

enum Tab { SHELTER, FOOD, ORDER }

const TABS := {Tab.SHELTER: "Shelter", Tab.FOOD: "Food", Tab.ORDER: "Order"}
const TAB_OF := {
	Defs.LUMBER_CAMP: Tab.SHELTER, Defs.STOREHOUSE: Tab.SHELTER, Defs.BUNKHOUSE: Tab.SHELTER,
	Defs.OUTPOST: Tab.SHELTER, Defs.HOUSE: Tab.SHELTER,
	Defs.COOK_FIRE: Tab.FOOD, Defs.KITCHEN: Tab.FOOD, Defs.WELL: Tab.FOOD, Defs.FISHING_STAGE: Tab.FOOD, Defs.HUNTING_CAMP: Tab.FOOD,
	Defs.SMOKEHOUSE: Tab.FOOD,
	Defs.FIELD: Tab.FOOD,
	Defs.CHAPEL: Tab.ORDER, Defs.GRAVEYARD: Tab.ORDER, Defs.WATCH_HOUSE: Tab.ORDER,
}

var tiles: Dictionary[String, Dictionary] = {}  ## Kind to its "button", "picture" and "name".
var tabs: Dictionary[int, Button] = {}
var tab := Tab.SHELTER
var chosen := Defs.LUMBER_CAMP  ## The kind that is described.
var build_button: Button
var problem: Label  ## Why it can't be built.
var needs: RowGrid
var engineer: Label  ## What he is working on.
var _done: ProgressBar  ## And how far he has got.
var _name: Label
var _text: Label
var _strip: ScrollContainer
var _sim: Colony


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_title.text = "Build"
	tabs = Widgets.tabs(body, TABS, func(wanted: int) -> void: _turn_to(wanted as Tab))
	_add_engineer()
	_strip = ScrollContainer.new()
	_strip.custom_minimum_size = Vector2(WIDTH, STRIP_HEIGHT)
	_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip.scroll_horizontal_by_default = true  # With the wheel.
	body.add_child(_strip)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", GAP)
	_strip.add_child(line)
	for kind in Defs.CAN_BUILD:
		tiles[kind] = _add_tile(line, kind)
	_name = Widgets.label()
	_name.add_theme_font_size_override("font_size", 19)
	body.add_child(_name)
	_text = Widgets.paragraph(WIDTH)
	_text.custom_minimum_size.y = LINES * LINE_HEIGHT
	body.add_child(_text)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	bottom.custom_minimum_size.y = DETAILS_HEIGHT
	body.add_child(bottom)
	needs = RowGrid.new()
	var room := VBoxContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_child(needs)
	bottom.add_child(room)
	var corner := VBoxContainer.new()
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.add_theme_constant_override("separation", 6)
	bottom.add_child(corner)
	problem = Widgets.paragraph(BUTTON.x)
	Widgets.tint(problem, Widgets.WAX)
	corner.add_child(problem)
	build_button = Widgets.button("Build")
	build_button.theme_type_variation = "GoButton"
	build_button.custom_minimum_size = BUTTON
	build_button.pressed.connect(func() -> void:
		if Research.can_study(_sim, chosen):
			study_chosen.emit(chosen)
		else:
			building_chosen.emit(chosen)
	)
	corner.add_child(build_button)


## `picture_of` takes a kind of building and gives its texture.
func set_pictures(picture_of: Callable) -> void:
	for kind in tiles:
		tiles[kind]["picture"].texture = picture_of.call(kind)


## Describes a kind of building, and turns to its tab.
func choose(kind: String) -> void:
	chosen = kind
	tab = TAB_OF[kind]
	refresh(_sim)
	_scroll_to_chosen()


## The pictures of another tab have to be laid out first.
func _scroll_to_chosen() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	_strip.ensure_control_visible(tiles[chosen]["button"])


## Opens at the first tab, whatever was last looked at, or at a kind of building.
func open(at := "") -> void:
	show()
	if at == "":
		_turn_to(TABS.keys()[0])
	else:
		choose(at)


func _turn_to(wanted: Tab) -> void:
	for kind in _in_order():  # The first there.
		if TAB_OF[kind] == wanted and _is_offered(kind):
			choose(kind)
			return


## What isn't shown at all yet. Fields stay a surprise until there is something to plant in
## them, and a kitchen and a smokehouse until there is a well or a hunter's camp.
const HIDDEN: Array[Defs.Unlock] = [Defs.Unlock.LATER, Defs.Unlock.SEED, Defs.Unlock.WELL, Defs.Unlock.HUNTERS]


func _is_offered(kind: String) -> bool:
	return Construction.waits_for(_sim, kind) not in HIDDEN


## Every kind of building, with those that can be built now before the rest.
func _in_order() -> Array[String]:
	var ready: Array[String] = []
	var locked: Array[String] = []
	for kind in Defs.CAN_BUILD:
		(ready if Construction.waits_for(_sim, kind) == Defs.Unlock.NONE else locked).append(kind)
	return ready + locked


func refresh(sim: Colony) -> void:
	_sim = sim
	if not visible or sim == null:
		return
	for each in tabs:
		tabs[each].set_pressed_no_signal(each == tab)
	var order := _in_order()
	for i in order.size():
		var button: Button = tiles[order[i]]["button"]
		if button.get_index() != i:
			button.get_parent().move_child(button, i)
	for kind in tiles:
		var tile := tiles[kind]
		var is_locked := Construction.waits_for(sim, kind) != Defs.Unlock.NONE
		tile["button"].visible = TAB_OF[kind] == tab and _is_offered(kind)
		tile["button"].set_pressed_no_signal(kind == chosen)
		tile["picture"].modulate = LOCKED if is_locked else Color.WHITE
		Widgets.tint(tile["name"], Widgets.INK_FADED if is_locked else Widgets.INK)
		var got := Research.progress(sim, kind)
		tile["name"].text = Defs.DEFS[kind]["name"] + (" (%d%%)" % got if is_locked and got > 0 and got < 100 else "")
	_show_engineer()
	_describe()
	stay_on_screen()


## What he is at, whichever building is being looked at. He leaves the window once he has
## worked out everything there is.
func _show_engineer() -> void:
	var kind := _sim.studying
	var row := engineer.get_parent().get_parent() as Control
	row.visible = not _sim.unlock_all and Research.ORDER.any(func(each: String) -> bool: return not Research.is_known(_sim, each))
	_done.visible = kind != ""
	var who := Widgets.ENGINEER.replace(", ", ", our ")
	if kind == "":
		var waits := Research.ORDER.any(func(each: String) -> bool: return Research.can_study(_sim, each))
		engineer.text = "%s, will start in the morning." % who if waits else "%s, has nothing to work on for now." % who
		return
	var why := ", twice as fast, as %s" % STUDIED[kind][1] if Research.is_pressing(_sim, kind) else ""
	engineer.text = "%s, is working out how to build %s%s. Ready in about %s." % [who, STUDIED[kind][0], why, Widgets.days(Research.days_left(_sim, kind))]
	Widgets.fill_bar(_done, Research.progress(_sim, kind) / 100.0, 0)


func _add_engineer() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var face := TextureRect.new()
	face.custom_minimum_size = FACE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture = Portrait.of(Widgets.ENGINEER)
	row.add_child(face)
	var beside := VBoxContainer.new()
	beside.alignment = BoxContainer.ALIGNMENT_CENTER
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(beside)
	engineer = Widgets.paragraph(WIDTH - FACE.x - 12.0)
	engineer.custom_minimum_size.y = 2 * LINE_HEIGHT  # So that the window stays the same size.
	beside.add_child(engineer)
	_done = Widgets.bar()
	beside.add_child(_done)


## The corner for something he hasn't worked out yet: the button puts him to it.
func _offer_study() -> void:
	var is_at_it := _sim.studying == chosen
	var time := Widgets.days(Research.days_left(_sim, chosen))
	problem.text = "The engineer is working this out." if is_at_it else "The engineer could work this out in about %s." % time
	Widgets.tint(problem, Widgets.INK_FADED)
	build_button.disabled = is_at_it
	build_button.text = "Being worked out" if is_at_it else "Work on this now"


func _describe() -> void:
	var plan := Building.new()  # Not anywhere yet.
	plan.kind = chosen
	var why_not := Widgets.waits_for(Construction.waits_for(_sim, chosen))[1]
	if why_not == "":
		var trees: Array[Vector2i] = []
		why_not = Construction.start_problem(_sim, plan, Crews.suggest_workers(_sim, plan), trees)
	_name.text = Defs.DEFS[chosen]["name"]
	_text.text = Widgets.purpose(chosen)
	needs.show_rows(_rows_for(plan))
	if Research.can_study(_sim, chosen):
		_offer_study()
		return
	problem.text = why_not if why_not != "" else _firewood_note(plan)
	Widgets.tint(problem, Widgets.WAX if why_not != "" else Widgets.AMBER)
	build_button.disabled = why_not != ""
	var lumber: int = plan.def()["timber"]
	build_button.text = "Build" if lumber == 0 else "Build:  %d lumber" % lumber


## What paying for it would leave to burn, if that is little and there are fires to keep.
func _firewood_note(plan: Building) -> String:
	var cost: int = plan.def()["timber"]
	var left := Construction.lumber_to_spare(_sim) - cost
	if cost == 0 or left > LITTLE_WOOD or not _sim.buildings.any(func(each: Building) -> bool: return each.done and each.job() == Defs.Job.COOK):
		return ""
	return "This leaves %s to burn at your cook fires." % ("no lumber" if left <= 0 else "only %d lumber" % left)


## What it takes, and what the colony has. A cross is for what stops it being started.
func _rows_for(plan: Building) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var lumber: int = plan.def()["timber"]
	if lumber > 0:
		rows.append(_row("Lumber", lumber, maxi(0, Construction.lumber_to_spare(_sim)), "to spare"))
	if plan.is_field():
		rows.append(_row("Seed corn", B.SEED_PER_FIELD, maxi(0, Farming.seed_to_spare(_sim)), "to spare"))
	if chosen == Defs.OUTPOST:
		rows.append(_row("Food", B.OUTPOST_FOOD, Outposts.food_in_store(_sim), "barrels in store"))
	var fewest := plan.workers_fewest()
	rows.append(_row("People", plan.workers_full(), _sim.free_count(), "idle", fewest))
	var busy := _sim.free_count() - _sim.idle_count()
	if busy > 0 and _sim.idle_count() < plan.workers_full():
		rows[-1]["side"] = "%d idle, %d with duties of their own" % [_sim.idle_count(), busy]
	var going := clampi(_sim.free_count(), fewest, plan.workers_full())
	var tool := Tools.needed_at(plan)
	if tool != B.Good.NONE:
		rows.append(_row(TOOL_HEADINGS[tool], plan.workers_full(), maxi(0, Tools.spare(_sim, tool, plan)), "to spare", fewest))
	var time := Widgets.sentence(Widgets.about(Construction.days_for(plan, going)))
	if plan.crew_varies():
		rows[-1]["text"] = "%d to %d" % [fewest, plan.workers_full()]
		time += " with %d" % going
	rows.append({"mark": "dot", "heading": "Time", "text": time})
	return rows


static func _row(heading: String, wanted: int, there: int, word: String, fewest := wanted) -> Dictionary:
	return {
		"mark": "tick" if there >= fewest else "cross", "heading": heading, "text": str(wanted),
		"side": "%d %s" % [there, word],
	}


func _add_tile(line: Container, kind: String) -> Dictionary:
	var button := Widgets.button("", true)
	button.theme_type_variation = "TileButton"
	button.custom_minimum_size = TILE
	button.pressed.connect(func() -> void: choose(kind))
	line.add_child(button)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 1)
	button.add_child(column)
	var picture := TextureRect.new()
	picture.custom_minimum_size = PICTURE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(picture)
	var name_label := Widgets.label(Defs.DEFS[kind]["name"])
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)
	for part: Control in [column, picture, name_label]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return {"button": button, "picture": picture, "name": name_label}
