extends "res://scripts/view/float_window.gd"
## Everything that can be built, as a strip of pictures, in tabs by what it is for. The strip
## scrolls sideways, as in RollerCoaster Tycoon, so that the window stays the same size
## however many there are. Choosing one says what it does and what it takes, and the Build
## button closes this, to put it somewhere on the map. The button is shut while the colony
## can't start one, and what there is too little of is red.

## The player has pressed Build.
signal building_chosen(kind: String)
## The player wants the engineer to work out how to build this.
signal study_chosen(kind: String)

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildTree := preload("res://scripts/sim/build_tree.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")
const Research := preload("res://scripts/sim/research.gd")
const InventoryView := preload("res://scripts/view/inventory_view.gd")
const Tools := preload("res://scripts/sim/tools.gd")

const PICTURE := Vector2(126, 76)
const TILE := Vector2(140, 88)
const GAP := 6
const WIDTH := 640.0  ## The strip shows four, and part of the next.
const STRIP_HEIGHT := TILE.y + 18.0  ## With its scroll bar.
const BUTTON := Vector2(220, 44)
const FACE := Vector2(45, 54)
const ICON := 26.0
const TOOL_NAMES := {B.Good.AXE: "Axes", B.Good.HOOKS: "Fish hooks", B.Good.MUSKET: "Fowling pieces"}
const LOCKED := Color(0.35, 0.30, 0.25, 0.45)

## What the engineer works out.
const STUDIED := {
	Defs.WELL: "a well", Defs.KITCHEN: "a kitchen", Defs.SMOKEHOUSE: "a smokehouse",
	Defs.HOUSE: "a house", Defs.CHAPEL: "a chapel", Defs.WATCH_HOUSE: "a watch house",
	Defs.COOPERAGE: "a cooperage",
}

## By the trouble that they are an answer to.
enum Tab { FOOD, WORK, LIVING, SAFETY }

const TABS := {Tab.FOOD: "Food", Tab.WORK: "Work", Tab.LIVING: "Living", Tab.SAFETY: "Safety"}
const TAB_OF := {
	Defs.COOK_FIRE: Tab.FOOD, Defs.KITCHEN: Tab.FOOD, Defs.WELL: Tab.FOOD, Defs.WATER_HOUSE: Tab.FOOD, Defs.FISHING_STAGE: Tab.FOOD, Defs.HUNTING_CAMP: Tab.FOOD,
	Defs.FIELD: Tab.FOOD, Defs.SMOKEHOUSE: Tab.FOOD, Defs.COOPERAGE: Tab.FOOD, Defs.HOG_PEN: Tab.FOOD,
	Defs.LUMBER_CAMP: Tab.WORK, Defs.STOREHOUSE: Tab.WORK, Defs.WORKSHOP: Tab.WORK, Defs.TAR_KILN: Tab.WORK, Defs.OUTPOST: Tab.WORK,
	Defs.CLAPBOARD_YARD: Tab.WORK, Defs.DIGGINGS: Tab.WORK,
	Defs.BUNKHOUSE: Tab.LIVING, Defs.HUT: Tab.LIVING, Defs.HOMESTEAD: Tab.LIVING, Defs.HOUSE: Tab.LIVING,
	Defs.MEETING_HOUSE: Tab.LIVING, Defs.SAIL_CHURCH: Tab.LIVING, Defs.CHAPEL: Tab.LIVING, Defs.PUBLIC_HOUSE: Tab.LIVING, Defs.NINE_PINS: Tab.LIVING,
	Defs.SICK_TENT: Tab.SAFETY, Defs.SICK_HOUSE: Tab.SAFETY, Defs.GRAVEYARD: Tab.SAFETY, Defs.WATCH_HOUSE: Tab.SAFETY, Defs.PALISADE: Tab.SAFETY, Defs.WATCHTOWER: Tab.SAFETY,
}

static var KINDS: Array[String] = Defs.CAN_BUILD + Defs.FOR_WAR + Defs.FOR_NEEDS

var tiles: Dictionary[String, Dictionary] = {}  ## Kind to its "button", "picture" and "dot".
var tabs: Dictionary[int, Button] = {}
var _tab_dots: Dictionary[int, Control] = {}
var tab := Tab.FOOD
var fresh: Array[String] = []  ## What has opened since the player last looked, which has a red dot.
var chosen := Defs.LUMBER_CAMP  ## The kind that is described.
var build_button: Button
var problem: Label  ## What has to happen before one can be thought of.
var needs: HBoxContainer  ## A picture and a number for each thing it takes.
var _needed := []  ## What those were last made for.
var engineer: Label  ## What he is working on.
var _done: ProgressBar  ## And how far he has got.
var _name: Label
var _text: Label
var _strip: ScrollContainer
var _sim: Colony
var _is_twice := false  ## Whether the last click was the second of two, which builds it at once.


func _init() -> void:
	super(true, Vector2(-SIDE, TOP))
	_title.text = "Build"
	tabs = Widgets.tabs(body, TABS, func(wanted: int) -> void: _turn_to(wanted as Tab))
	for each in tabs:
		_tab_dots[each] = Widgets.dot(tabs[each])
	_add_engineer()
	_strip = ScrollContainer.new()
	_strip.custom_minimum_size = Vector2(WIDTH, STRIP_HEIGHT)
	_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip.scroll_horizontal_by_default = true  # With the wheel.
	body.add_child(_strip)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", GAP)
	_strip.add_child(line)
	for kind in KINDS:
		tiles[kind] = _add_tile(line, kind)
	_name = Widgets.label()
	_name.add_theme_font_size_override("font_size", 15)
	body.add_child(_name)
	_text = Widgets.paragraph(WIDTH)
	body.add_child(_text)
	problem = Widgets.paragraph(WIDTH)
	Widgets.tint(problem, Widgets.INK_FADED)
	body.add_child(problem)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	body.add_child(bottom)
	needs = HBoxContainer.new()
	needs.add_theme_constant_override("separation", 20)
	needs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(needs)
	build_button = Widgets.button("Build")
	build_button.theme_type_variation = "GoButton"
	build_button.custom_minimum_size = BUTTON
	build_button.pressed.connect(func() -> void:
		if Research.can_study(_sim, chosen):
			study_chosen.emit(chosen)
		else:
			building_chosen.emit(chosen)
	)
	bottom.add_child(build_button)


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


## Opens at the first tab with something that can be built, whatever was last looked at, or at a kind of building. What is new goes first.
func open(at := "") -> void:
	show()
	if at == "" and not fresh.is_empty():
		choose(_first_new())
	elif at == "":
		var ready := TABS.keys().filter(func(each: Tab) -> bool: return KINDS.any(func(kind: String) -> bool: return TAB_OF[kind] == each and Construction.waits_for(_sim, kind) == Defs.Unlock.NONE))
		_turn_to(ready[0] if not ready.is_empty() else TABS.keys()[0])
	else:
		choose(at)


## What is new and comes first, by the tabs.
func _first_new() -> String:
	var those := _in_order().filter(func(kind: String) -> bool: return fresh.has(kind))
	var first := those.map(func(kind: String) -> int: return TAB_OF[kind]).min() as int
	return those.filter(func(kind: String) -> bool: return TAB_OF[kind] == first)[0]


func _turn_to(wanted: Tab) -> void:
	for kind in _in_order():  # The first there.
		if TAB_OF[kind] == wanted and _is_offered(kind):
			choose(kind)
			return


## What isn't shown at all yet where there is an engineer: whatever there has been no cause to think of. So all that is
## grayed out is for the engineer to work out, or has been spoken of and needs a ship.
const HIDDEN: Array[Defs.Unlock] = [Defs.Unlock.LATER, Defs.Unlock.SEED, Defs.Unlock.DEATH, Defs.Unlock.TROUBLE, Defs.Unlock.GOLD, Defs.Unlock.HOGS, Defs.Unlock.TOLD, Defs.Unlock.WAR, Defs.Unlock.SPRING, Defs.Unlock.RAID]


func _is_offered(kind: String) -> bool:
	var waits := Construction.waits_for(_sim, kind)
	if _sim.picks_work:  # All that there will ever be, so that the player can plan for it.
		return BuildTree.is_there(_sim, kind)
	return waits not in HIDDEN and (waits != Defs.Unlock.SHIP or Research.is_suggested(_sim, kind))


## Every kind of building: those that can be built, with the newest last, and then the rest. Where people choose their own work, the
## order is always that of build_tree.gd.
func _in_order() -> Array[String]:
	var ready: Array[String] = []
	var locked: Array[String] = []
	for kind in BuildTree.kinds() + KINDS.filter(func(each: String) -> bool: return not BuildTree.kinds().has(each)) if _sim.picks_work else KINDS:
		(ready if Construction.waits_for(_sim, kind) == Defs.Unlock.NONE else locked).append(kind)
	if _sim.picks_work:
		return ready + locked
	var places: Dictionary[String, int] = {}
	for i in KINDS.size():  # Whatever only the testing controls have opened comes after.
		var opened := _sim.opened.find(KINDS[i])
		places[KINDS[i]] = opened if opened >= 0 else _sim.opened.size() + i
	ready.sort_custom(func(a: String, b: String) -> bool: return places[a] < places[b])
	return ready + locked


func refresh(sim: Colony) -> void:
	_sim = sim
	if not visible or sim == null:
		return
	for each in tabs:
		tabs[each].set_pressed_no_signal(each == tab)
		tabs[each].visible = KINDS.any(func(kind: String) -> bool: return TAB_OF[kind] == each and _is_offered(kind))
		_tab_dots[each].visible = fresh.any(func(kind: String) -> bool: return TAB_OF[kind] == each)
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
		tile["dot"].visible = fresh.has(kind)
		tile["picture"].modulate = LOCKED if is_locked else Color.WHITE
	_show_engineer()
	_describe()
	stay_on_screen()


## What he is at, whichever building is being looked at. He is only there when there
## is something for him to do.
func _show_engineer() -> void:
	var kind := _sim.studying
	var row := engineer.get_parent().get_parent() as Control
	row.visible = kind != "" and not _sim.unlock_all or Research.is_idle(_sim)
	_done.visible = kind != ""
	var who := Widgets.ENGINEER.replace(", ", ", our ")
	if kind == "":
		engineer.text = "%s, is waiting to be asked. Choose something grayed out for him to work out." % who
		return
	engineer.text = "%s, is working out how to build %s. Ready in %s." % [who, STUDIED[kind], Widgets.days(Research.days_left(_sim, kind))]
	Widgets.fill_bar(_done, Research.share_done(_sim, kind), 0)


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
	beside.add_child(engineer)
	_done = Widgets.bar()
	beside.add_child(_done)


## The corner for something he hasn't worked out yet: the button puts him to it.
func _offer_study() -> void:
	var is_at_it := _sim.studying == chosen
	var time := Widgets.days(Research.days_left(_sim, chosen))
	problem.text = "The engineer is working this out." if is_at_it else "The engineer could work this out in %s." % time
	problem.show()
	build_button.disabled = is_at_it
	build_button.text = "Being worked out" if is_at_it else "Ask the engineer"


func _describe() -> void:
	var plan := Building.new()  # Not anywhere yet.
	plan.kind = chosen
	var is_any_crop: bool = chosen == Defs.FIELD and _sim.picks_work
	_name.text = "Field" if is_any_crop else Defs.DEFS[chosen]["name"]
	_text.text = Widgets.purpose(chosen, _sim.picks_work)
	_show_needs(plan)
	if Research.can_study(_sim, chosen):
		_offer_study()
		return
	var waits: String = Widgets.opens_when(_sim, chosen)
	if waits == "" and chosen == Defs.HOMESTEAD and Homesteads.couple_free(_sim).is_empty():
		waits = "It takes a couple with no homestead yet."
	problem.text = waits
	problem.visible = waits != ""
	var none: Array[Vector2i] = []
	build_button.text = "Build"
	build_button.disabled = waits != "" or Construction.start_problem(_sim, plan, Crews.suggest_workers(_sim, plan), none) != ""


## What it takes. Whatever there is too little of is red.
func _show_needs(plan: Building) -> void:
	var list := _needs_of(plan)
	if list == _needed:
		return
	_needed = list
	Widgets.clear(needs)
	for need: Array in list:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		pair.tooltip_text = need[3]
		needs.add_child(pair)
		var image := Widgets.picture()
		image.custom_minimum_size = Vector2.ONE * ICON
		image.texture = Widgets.icon(need[0]) if need[0] is String else InventoryView.picture(need[0])
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(image)
		var count := Widgets.label(need[1])
		Widgets.tint(count, Widgets.INK if need[2] else Widgets.WAX)
		pair.add_child(count)


## Each as [picture, how many, whether there are enough, its name].
func _needs_of(plan: Building) -> Array:
	var list := []
	var lumber: int = plan.def()["timber"]
	if chosen == Defs.PALISADE:  # It depends on how long it is.
		list.append(["lumber", "1 for every %d feet" % roundi(2.0 / W.HALF_LOADS[Palisade.Part.POST] * B.FEET), true, "Lumber"])
	elif lumber > 0:
		list.append(["lumber", str(lumber), Construction.lumber_to_spare(_sim) >= lumber, "Lumber"])
	if plan.is_field() and not _sim.picks_work:
		list.append([B.Good.SEED, str(B.SEED_PER_FIELD), Farming.seed_to_spare(_sim) >= B.SEED_PER_FIELD, "Seed corn"])
	if Outposts.food_for(_sim, chosen) > 0:
		list.append([B.Good.FOOD, str(Outposts.food_for(_sim, chosen)), Outposts.food_problem(_sim, chosen) == "", "Barrels of food"])
	var fewest := plan.workers_fewest()
	var crew := "%d–%d" % [fewest, plan.workers_full()] if plan.crew_varies() else str(plan.workers_full())
	if not _sim.picks_work:
		list.append(["idle", crew, _sim.free_count() >= fewest, "People"])
	var tool := Tools.needed_at(_sim, plan)
	if tool != B.Good.NONE:
		list.append([tool, str(plan.workers_full()), Tools.spare(_sim, tool, plan) >= fewest, TOOL_NAMES[tool]])
	var going := plan.workers_full() if _sim.picks_work else clampi(_sim.free_count(), fewest, plan.workers_full())
	if chosen != Defs.PALISADE:
		list.append(["time", Widgets.days(maxi(1, ceili(Construction.days_for(plan, going * _sim.work_speed / 100.0)))), true, "Time to build"])
	return list


func _add_tile(line: Container, kind: String) -> Dictionary:
	var button := Widgets.button("", true)
	button.theme_type_variation = "TileButton"
	button.custom_minimum_size = TILE
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_is_twice = event.double_click
	)
	button.pressed.connect(func() -> void:  # As the button comes up again, so that the map never sees that.
		choose(kind)
		if _is_twice and build_button.text == "Build" and not build_button.disabled:
			building_chosen.emit(kind)
		_is_twice = false
	)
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
	button.tooltip_text = Defs.DEFS[kind]["name"]
	for part: Control in [column, picture]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return {"button": button, "picture": picture, "dot": Widgets.dot(button)}
