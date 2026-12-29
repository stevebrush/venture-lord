extends VBoxContainer
## What many people have in common, such as what they are doing: a line for each thing with how many there are and a
## face for each of them. Click one to see who they are.

signal chosen(what: String)

const Faces := preload("res://scripts/view/faces.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const HIGH := 52.0
const PAD := 8.0

var rows: Dictionary[String, Dictionary] = {}  ## By what they have in common.


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 1)


## Each group has "what", "looks" for the faces, and maybe a "tint". They are shown in the order given. Rows that stay are
## kept, so that a click isn't lost.
func show_groups(groups: Array[Dictionary]) -> void:
	var wanted: Dictionary[String, bool] = {}
	for i in groups.size():
		var what: String = groups[i]["what"]
		wanted[what] = true
		if not rows.has(what):
			rows[what] = _add_row(what)
		var row := rows[what]
		row["count"].text = str(groups[i]["looks"].size())
		Widgets.tint(row["said"], groups[i].get("tint", Widgets.INK))
		row["faces"].show_looks(groups[i]["looks"])
		if row["button"].get_index() != i:
			move_child(row["button"], i)
	for what: String in rows.keys():
		if not wanted.has(what):
			rows[what]["button"].queue_free()
			remove_child(rows[what]["button"])
			rows.erase(what)


func _add_row(what: String) -> Dictionary:
	var button := Widgets.button("")
	button.theme_type_variation = "RowButton"
	button.custom_minimum_size.y = HIGH
	button.pressed.connect(func() -> void: chosen.emit(what))
	add_child(button)
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.offset_left = PAD
	page.offset_right = -PAD
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", 0)
	button.add_child(page)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(line)
	var said := Widgets.label(what)
	said.clip_text = true
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(said)
	var count := Widgets.label()
	line.add_child(count)
	var faces := Faces.new()
	page.add_child(faces)
	for part: Control in [said, count]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return {"button": button, "said": said, "count": count, "faces": faces}
