extends "res://scripts/view/modal.gd"
## What to plant in a field, side by side: what each gives, when it can be sown, how long it takes and what it does
## to the ground, or to leave it to rest. One that would come to nothing can't be chosen.

signal chosen(field: Building, kind: int)  ## A Crops.Kind, or RESTS.
signal closed

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Pen := preload("res://scripts/view/pen.gd")

const RESTS := -1
const NOTHING := -2
const CARD := 158.0
const PICTURE := Vector2i(132, 74)
const HEADINGS := 58.0
const PAPER := Color(0.93, 0.87, 0.73)
const CHOSEN := Color(0.99, 0.95, 0.83)
const GAIN := Palette.GOOD_INK

static var _pictures: Dictionary[int, Texture2D] = {}

var cards: Dictionary[int, Button] = {}
var done: Button
var cancel: Button
var kind := NOTHING

var _sim: Colony
var _field: Building
var _row: HBoxContainer
var _ground: Label
var _why: Label


func _init() -> void:
	super()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(Widgets.title("What to plant"))
	_ground = Widgets.label()
	column.add_child(_ground)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	column.add_child(_row)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	column.add_child(foot)
	_why = Widgets.label()
	_why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_why)
	cancel = Widgets.button("Cancel")
	done = Widgets.button("Done")
	done.theme_type_variation = "GoButton"
	for each: Button in [cancel, done]:
		each.custom_minimum_size.x = 110
		foot.add_child(each)
	cancel.pressed.connect(func() -> void: closed.emit())
	done.pressed.connect(func() -> void: chosen.emit(_field, kind))


## Opens on what the field is to have, if the player has said.
func open(sim: Colony, field: Building) -> void:
	_sim = sim
	_field = field
	_ground.text = "%d squares of %s." % [field.tended, Widgets.ground(field.crop)]
	Widgets.clear(_row)
	cards.clear()
	for each in Crops.known(sim):
		_add(each)
	_add_rest()
	choose(field.crop.kind if field.crop.planned else RESTS if field.crop.fallow else NOTHING)
	visible = true


## Any card can be looked at, but only one that would give a harvest can be planted.
func choose(which: int) -> void:
	kind = which
	for each in cards:
		cards[each].set_pressed_no_signal(each == kind)
	var problem := Crops.problem(_sim, _field, kind) if kind >= 0 else ""
	done.disabled = kind == NOTHING or problem != ""
	_why.text = "%s." % problem if problem != "" else ""
	Widgets.tint(_why, Widgets.WAX)


func _add(which: int) -> void:
	var about: Dictionary = Crops.KINDS[which]
	var problem := Crops.problem(_sim, _field, which)
	var seed := Crops.spare_seed(_sim, _field, which)
	var column := _card(which, Widgets.CROPS[which])
	_line(column, "Seed", "None" if seed <= 0 else "For %d" % (seed * Crops.SEED_CELLS), Widgets.WAX if seed <= 0 else Widgets.AMBER if seed < Crops.seed_for(_field) else Widgets.INK)
	_line(column, "To eat" if Crops.is_food(which) else "To sell", Widgets.barrels(Crops.expected(_field, which)))
	_line(column, "Takes", Widgets.days(about["days"]))
	_line(column, "Needs", "Nobody" if Crops.hands(which) == 0 else Widgets.people(Crops.hands(which, _field)))
	_line(column, "Plant", "\n".join(about["sow"].map(func(each: Array) -> String: return "%s – %s" % [_date(each[0]), _date(each[1])])), Widgets.WAX if problem != "" and seed > 0 else Widgets.INK, 2)
	var gain := Crops.soil_after(_field.crop, which) - _field.crop.soil
	_line(column, "Soil after", "No change" if gain == 0 else "%d%%, from %d%%" % [_field.crop.strength(_field.crop.soil + gain), _field.crop.strength()], GAIN if gain > 0 else Widgets.WAX if gain < 0 else Widgets.INK)
	cards[which].get_child(0).modulate.a = 1.0 if problem == "" else 0.55


func _add_rest() -> void:
	var column := _card(RESTS, "Nothing")
	var words := Widgets.paragraph(CARD - 20.0)
	var crop := _field.crop
	words.text = "The soil isn't worn, so there is no need to rest it." if crop.soil >= crop.natural else "The ground rests. After a year its soil is as good as at first, but breaking off sooner gives nothing."
	if crop.rested > 0:
		words.text += "\n\n%d of %d days so far." % [crop.rested, B.SOIL_RESTS]
	column.add_child(words)


## The whole card is a button.
func _card(which: int, title: String) -> VBoxContainer:
	var button := Widgets.button("", true)
	button.add_theme_stylebox_override("normal", Widgets.box(PAPER, 1, 8))
	button.add_theme_stylebox_override("hover", Widgets.box(CHOSEN, 1, 8))
	for state: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, Widgets.box(CHOSEN, 3, 8))
	button.pressed.connect(choose.bind(which))
	_row.add_child(button)
	cards[which] = button
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	column.position = Vector2(10, 10)
	column.custom_minimum_size.x = CARD - 20.0
	button.add_child(column)
	button.custom_minimum_size = Vector2(CARD, 0)
	column.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = column.get_combined_minimum_size().y + 20.0)
	var image := Widgets.scene_picture(Vector2(PICTURE))
	image.texture = picture(which)
	column.add_child(image)
	var heading := Widgets.label(title)
	heading.add_theme_font_size_override("font_size", 14)
	column.add_child(heading)
	return column


func _line(column: VBoxContainer, heading: String, text: String, color := Widgets.INK, lines := 1) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	var name_part := Widgets.small(heading)
	name_part.custom_minimum_size.x = HEADINGS - 10.0
	name_part.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(name_part)
	var words := Widgets.small(text)
	Widgets.tint(words, color)
	words.custom_minimum_size.y = 17.0 if lines == 1 else 40.0
	row.add_child(words)
	column.add_child(row)


static func _date(day: Vector2i) -> String:
	return "%d %s" % [day.y, Calendar.MONTHS[day.x - 1].left(3)]


## Each growing in its rows. Drawn once.
static func picture(which: int) -> Texture2D:
	if not _pictures.has(which):
		var pen := Pen.new(PICTURE, Vector2.ZERO)
		pen.poly([Vector2(0, 0), Vector2(132, 0), Vector2(132, 40), Vector2(0, 40)], Color(0.70, 0.80, 0.84))
		pen.poly([Vector2(0, 26), Vector2(30, 20), Vector2(70, 25), Vector2(108, 18), Vector2(132, 24), Vector2(132, 44), Vector2(0, 44)], Color(0.40, 0.50, 0.30))
		pen.poly([Vector2(0, 38), Vector2(132, 38), Vector2(132, 74), Vector2(0, 74)], Color(0.40, 0.28, 0.17) if which != RESTS else Color(0.47, 0.42, 0.24))
		for row in 2:
			var ground := 52.0 + row * 17.0
			if which != RESTS:
				pen.line(Vector2(0, ground + 1.5), Vector2(132, ground + 1.5), 4.0, Color(0.30, 0.20, 0.12))
			for i in 7:
				_plant(pen, which, Vector2(10.0 + i * 19.0 + (row * 8.0 - 4.0), ground), i + row * 7)
		_pictures[which] = pen.finish()["texture"]
	return _pictures[which]


static func _plant(pen: Pen, which: int, at: Vector2, i: int) -> void:
	const GREEN := Color(0.25, 0.44, 0.15)
	var leaf := GREEN.lightened(0.08 * (i % 3))
	match which:
		Crops.Kind.MAIZE:
			pen.line(at, at + Vector2(0, -32), 2.0, leaf)
			for side: float in [-1.0, 1.0]:
				for up: float in [-8.0, -17.0]:
					pen.poly([at + Vector2(0, up), at + Vector2(side * 6.5, up - 6.5), at + Vector2(side * 10.0, up - 1.0), at + Vector2(side * 5.5, up - 3.5)], leaf)
			pen.ellipse(at + Vector2(2.6, -17), Vector2(2.0, 4.4), Color(0.93, 0.76, 0.24))
			pen.line(at + Vector2(0, -32), at + Vector2(0, -37), 1.4, Color(0.80, 0.68, 0.38))
		Crops.Kind.PEAS:
			pen.line(at + Vector2(0, 0), at + Vector2(0, -24), 1.2, Color(0.55, 0.42, 0.26))
			for up in 5:
				pen.ellipse(at + Vector2(3.6 if up % 2 == 0 else -3.6, -3.0 - up * 4.4), Vector2(3.8, 2.8), leaf)
			for pod: Vector2 in [Vector2(5.0, -9.0), Vector2(-5.0, -15.0)]:
				pen.ellipse(at + pod, Vector2(1.7, 4.2), Color(0.60, 0.76, 0.32))
		Crops.Kind.BEANS:
			for spot: Vector2 in [Vector2(-6, -4), Vector2(0, -7), Vector2(6, -4)]:
				pen.ellipse(at + spot, Vector2(5.6, 4.0), leaf)
			if i % 2 == 0:
				pen.ellipse(at + Vector2(1, -2.4), Vector2(5.4, 4.2), Color(0.86, 0.50, 0.14))
				pen.line(at + Vector2(1, -6.0), at + Vector2(1, 1.2), 0.9, Color(0.70, 0.36, 0.10))
		Crops.Kind.WHEAT:
			for x: float in [-7.0, -3.5, 0.0, 3.5, 7.0]:
				var sway := sin(x + i) * 1.6
				pen.line(at + Vector2(x, 0), at + Vector2(x + sway, -19), 1.0, Color(0.74, 0.62, 0.28))
				pen.ellipse(at + Vector2(x + sway, -22), Vector2(1.4, 4.0), Color(0.88, 0.72, 0.32))
		Crops.Kind.TOBACCO:
			pen.line(at, at + Vector2(0, -26), 1.8, leaf.lightened(0.15))
			for up in 4:
				var from := at + Vector2(0, -3.0 - up * 6.0)
				var out := 9.5 - up * 1.6
				for side: float in [-1.0, 1.0]:
					pen.poly([from, from + Vector2(side * out * 0.5, -5.0), from + Vector2(side * out, -1.5), from + Vector2(side * out * 0.5, 1.5)], leaf.lightened(0.05 * up))
			pen.ellipse(at + Vector2(0, -28), Vector2(2.6, 2.0), Color(0.86, 0.62, 0.66))
		RESTS:
			if i % 2 == 0:
				for x: float in [-3.0, 0.0, 3.0]:
					pen.line(at + Vector2(x, 0), at + Vector2(x * 1.9, -6.0), 1.2, GREEN.lightened(0.15))
