extends RefCounted
## The look of the game's panels, and the small controls they are made from.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Pen := preload("res://scripts/view/pen.gd")

const PARCHMENT := Color(0.91, 0.85, 0.70)
const PARCHMENT_DARK := Color(0.81, 0.72, 0.54)
const INK := Color(0.20, 0.14, 0.09)
const INK_FADED := Color(0.43, 0.33, 0.22)
const WAX := Color(0.58, 0.16, 0.11)  ## For anything that needs attention.
const LEAF := Color(0.29, 0.42, 0.16)  ## For anything that is ready.
const ICON_SIZE := 18.0

const SKILLS := {
	B.Skill.NONE: "",
	B.Skill.CARPENTER: "carpenter",
	B.Skill.WOODSMAN: "woodsman",
}


static var _icons: Dictionary[String, Texture2D] = {}


# --- Wording -----------------------------------------------------------------


## What is going on at a building, in a few words, or "" if nothing is.
static func doing(sim: Colony, site: Building) -> String:
	if sim.needs_trees(site):
		return "needs trees to cut"
	var stage := sim.stage(site)
	if stage == Colony.Stage.DONE:
		return "nobody there" if site.kind == Defs.LUMBER_CAMP else ""
	if sim.workers_at(site.id).is_empty():
		return "needs people"
	if sim.people_short(site) > 0:
		return "needs %d more people" % sim.people_short(site)
	match stage:
		Colony.Stage.FELL:
			return "felling trees"
		Colony.Stage.STOCK:
			return "bringing in provisions"
		Colony.Stage.TREES:
			return "clearing trees"
		Colony.Stage.TIMBER:
			if not sim.has_lumber_camp():
				return "needs a lumber camp"
			return "fetching lumber" if sim.on_the_way(site, B.Good.TIMBER) > 0 else "waiting for lumber"
	if sim.weather.stops_building():
		return "stopped by rain"
	return "laying it out" if site.kind == Defs.LUMBER_CAMP else "building"


## One line on how a building is getting on.
static func site_line(sim: Colony, site: Building) -> String:
	var now := doing(sim, site)
	if now == "":
		return site.title()
	var line := "%s: %s" % [site.title(), now]
	if not site.done and site.work > 0:
		line += ", %d%% built" % int(site.progress() * 100.0)
	return line


static func days(count: int) -> String:
	return "1 day" if count == 1 else "%d days" % count


## How long building will take, which only counts days without rain: "less than a
## day", "about 1 dry day", "about 12 dry days".
static func about(length: float) -> String:
	if length < 0.95:
		return "less than a day"
	return "about 1 dry day" if roundi(length) == 1 else "about %d dry days" % roundi(length)


## How many days something could take: "17–25", or "1 or less".
static func day_range(low: float, high: float) -> String:
	if high <= 1.0:
		return "1 or less"
	return "%d–%d" % [roundi(low), roundi(high)]


static func trees(count: int) -> String:
	return "1 tree" if count == 1 else "%d trees" % count


## The same words with a capital letter to start.
static func sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## "10–15 people", or "up to 5 people" when one is enough.
static func people_range(fewest: int, most: int) -> String:
	if fewest <= 1:
		return "up to %d people" % most
	return "%d–%d people" % [fewest, most]


static func people(count: int) -> String:
	return "1 person" if count == 1 else "%d people" % count


# --- Controls ----------------------------------------------------------------


static func button(text: String, stays_down := false) -> Button:
	var made := Button.new()
	made.text = text
	made.toggle_mode = stays_down
	made.focus_mode = Control.FOCUS_NONE  # So Space pauses, not presses it.
	return made


static func label(text := "") -> Label:
	var made := Label.new()
	made.text = text
	return made


static func title(text := "") -> Label:
	var made := label(text)
	made.add_theme_font_size_override("font_size", 20)
	return made


## A heading with a rule under it.
static func section(text: String) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	var heading := label(text)
	heading.add_theme_font_size_override("font_size", 17)
	column.add_child(heading)
	column.add_child(HSeparator.new())
	return column


static func small(text := "") -> Label:
	var made := label(text)
	made.add_theme_font_size_override("font_size", 12)
	tint(made, INK_FADED)
	return made


## Empty space that pushes whatever comes after it to the far side.
static func gap() -> Control:
	var made := Control.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## A small picture, to fill with icon().
static func picture() -> TextureRect:
	var made := TextureRect.new()
	made.custom_minimum_size = Vector2.ONE * ICON_SIZE
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return made


## "box", "box_ticked", "tick", "cross" or "dot".
static func icon(kind: String) -> Texture2D:
	if not _icons.has(kind):
		var pen := Pen.new(Vector2i(20, 20), Vector2(10, 10))
		if kind.begins_with("box"):
			for side: Array in [[8.0, INK], [6.6, Color(0.98, 0.95, 0.86)]]:
				var s: float = side[0]
				pen.poly([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)], side[1])
		if kind == "tick" or kind == "box_ticked":
			_stroke(pen, [Vector2(-5, 0.5), Vector2(-1.5, 4.5), Vector2(5, -4.5)], LEAF)
		elif kind == "cross":
			_stroke(pen, [Vector2(-4.5, -4.5), Vector2(4.5, 4.5)], WAX)
			_stroke(pen, [Vector2(4.5, -4.5), Vector2(-4.5, 4.5)], WAX)
		elif kind == "dot":
			pen.ellipse(Vector2.ZERO, Vector2(2.4, 2.4), INK_FADED)
		_icons[kind] = pen.finish()["texture"]
	return _icons[kind]


static func _stroke(pen: Pen, points: Array[Vector2], color: Color) -> void:
	for i in points.size():
		pen.ellipse(points[i], Vector2.ONE * 1.4, color)
		if i > 0:
			pen.line(points[i - 1], points[i], 2.8, color)


static func tint(control: Control, color: Color) -> void:
	control.add_theme_color_override("font_color", color)


static func clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "serif"])
	theme.default_font = font
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", box(PARCHMENT, 2, 10))
	var rule := StyleBoxLine.new()
	rule.color = Color(INK_FADED, 0.6)
	theme.set_stylebox("separator", "HSeparator", rule)
	theme.set_stylebox("background", "ProgressBar", box(PARCHMENT_DARK, 1, 4))
	theme.set_stylebox("fill", "ProgressBar", box(Color(0.60, 0.62, 0.34), 1, 4))
	theme.set_color("font_color", "ProgressBar", INK)
	theme.set_stylebox("normal", "Button", box(PARCHMENT_DARK, 1, 8))
	theme.set_stylebox("hover", "Button", box(PARCHMENT_DARK.lightened(0.2), 1, 8))
	theme.set_stylebox("pressed", "Button", box(INK_FADED, 1, 8))
	theme.set_stylebox("hover_pressed", "Button", box(INK_FADED.lightened(0.1), 1, 8))
	theme.set_stylebox("disabled", "Button", box(PARCHMENT.darkened(0.06), 1, 8))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", PARCHMENT)
	theme.set_color("font_hover_pressed_color", "Button", PARCHMENT)
	theme.set_color("font_disabled_color", "Button", Color(INK_FADED, 0.6))
	# Rows in a list: plain until pointed at, and only lightly shaded when ticked.
	theme.set_type_variation("RowButton", "Button")
	theme.set_stylebox("normal", "RowButton", _row(Color(PARCHMENT_DARK, 0.0)))
	theme.set_stylebox("disabled", "RowButton", _row(Color(PARCHMENT_DARK, 0.0)))
	theme.set_stylebox("hover", "RowButton", _row(Color(PARCHMENT_DARK, 0.5)))
	theme.set_stylebox("pressed", "RowButton", _row(Color(PARCHMENT_DARK, 0.75)))
	theme.set_stylebox("hover_pressed", "RowButton", _row(PARCHMENT_DARK))
	return theme


static func _row(color: Color) -> StyleBoxFlat:
	var made := box(color, 0, 8)
	made.set_corner_radius_all(2)
	return made


static func box(color: Color, border: int, side: int) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = color
	made.border_color = Color(0.36, 0.26, 0.16)
	made.set_border_width_all(border)
	made.set_corner_radius_all(3)
	made.content_margin_left = side
	made.content_margin_right = side
	made.content_margin_top = side * 0.5
	made.content_margin_bottom = side * 0.5
	return made
