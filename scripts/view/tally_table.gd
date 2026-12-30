extends GridContainer
## Numbers for one building: this month, last month and in all. See tally.gd.

const Widgets := preload("res://scripts/view/widgets.gd")

const HEADS: Array[String] = ["", "This month", "Last month", "In all"]
const NAME_WIDTH := 150.0
const NUMBER_WIDTH := 82.0

var _cells: Array[Label] = []


func _init() -> void:
	columns = HEADS.size()
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 6)


## Each line is a name and three numbers, as text. One with only a name is a heading for those after it.
func show_lines(lines: Array[Array]) -> void:
	var all: Array[Array] = [HEADS]
	all.append_array(lines)
	while _cells.size() < all.size() * columns:
		_add_cell()
	for i in _cells.size():
		var row := i / columns
		_cells[i].visible = row < all.size()
		if not _cells[i].visible:
			continue
		var line := all[row]
		_cells[i].text = line[i % columns] if i % columns < line.size() else ""
		Widgets.tint(_cells[i], Widgets.INK_FADED if row == 0 or i % columns == 0 and line.size() > 1 else Widgets.INK)


func _add_cell() -> void:
	var cell := Widgets.label()
	var is_name := _cells.size() % columns == 0
	cell.custom_minimum_size.x = NAME_WIDTH if is_name else NUMBER_WIDTH
	if not is_name:
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(cell)
	_cells.append(cell)
