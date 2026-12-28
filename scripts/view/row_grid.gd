extends GridContainer
## A small table: a mark, a heading, what it says, a note on the right and
## maybe a button. Any of them but the heading can be left out.

const Widgets := preload("res://scripts/view/widgets.gd")

const HEADING_WIDTH := 72.0
const INFO_WIDTH := 30.0

var wraps := false  ## Whether long lines go on below, so that what they say never makes the table wider.
var _rows: Array[Dictionary] = []  ## Each row's controls, made as needed.


func _init() -> void:
	columns = 5
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 6)


## Each row has "heading", and may have "mark" (see Widgets.icon), "text" and its "tint",
## with a "picture" before it (a texture),
## "side", and "button" with an "action", "shut" if it can't be done now, "dot" if it needs doing, and "info" to call for a
## small button beside it that explains. Keeps the controls it has, so a button
## isn't replaced in the middle of a click.
func show_rows(rows: Array[Dictionary]) -> void:
	while _rows.size() < rows.size():
		_rows.append(_add_row(_rows.size()))
	for i in _rows.size():
		var parts := _rows[i]
		for cell: Control in parts["cells"]:
			cell.visible = i < rows.size()
		if i >= rows.size():
			continue
		var row := rows[i]
		parts["mark"].visible = row.has("mark")
		if row.has("mark"):
			parts["mark"].texture = Widgets.icon(row["mark"])
		parts["heading"].text = row["heading"]
		parts["text"].text = row.get("text", "")
		Widgets.tint(parts["text"], row.get("tint", Widgets.INK))
		parts["picture"].visible = row.has("picture")
		parts["picture"].texture = row.get("picture")
		if row.has("picture"):  # Several in a row, such as those of a rating, are as wide as they are.
			var size: Vector2 = row["picture"].get_size()
			parts["picture"].custom_minimum_size.x = maxf(Widgets.ICON_SIZE, Widgets.ICON_SIZE * size.x / size.y)
		parts["side"].text = row.get("side", "")
		parts["button"].visible = row.has("button")
		parts["button"].text = row.get("button", "")
		parts["button"].disabled = row.get("shut", false)
		parts["dot"].visible = row.get("dot", false)
		parts["action"] = row.get("action", Callable())
		parts["info"].visible = row.has("info")
		parts["explain"] = row.get("info", Callable())


func _add_row(index: int) -> Dictionary:
	var mark := Widgets.picture()
	var heading := Widgets.label()
	heading.custom_minimum_size.x = HEADING_WIDTH
	Widgets.tint(heading, Widgets.INK_FADED)
	var text := Widgets.label()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wraps:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var picture := Widgets.picture()
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var said := HBoxContainer.new()
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.add_child(picture)
	said.add_child(text)
	var side := Widgets.label()
	side.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var button := Widgets.button("")
	button.pressed.connect(func() -> void: _rows[index]["action"].call())
	var info := Widgets.button("i")
	info.custom_minimum_size.x = INFO_WIDTH
	info.tooltip_text = "Why does this happen?"
	info.pressed.connect(func() -> void: _rows[index]["explain"].call())
	var buttons := HBoxContainer.new()
	buttons.add_child(button)
	buttons.add_child(info)
	var cells: Array[Control] = []
	for part: Control in [mark, heading, said, side, buttons]:
		# The grid skips anything hidden, so each part hides inside its own cell.
		var cell := MarginContainer.new()
		cell.size_flags_horizontal = part.size_flags_horizontal
		part.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cell.add_child(part)
		add_child(cell)
		cells.append(cell)
	return {
		"cells": cells, "mark": mark, "heading": heading, "text": text, "picture": picture, "side": side,
		"button": button, "dot": Widgets.dot(button), "info": info,
	}
