extends Node2D
## Outlines an area of ground: what is being dragged over, where a building would
## go, or the building that is selected.

const Iso := preload("res://scripts/view/iso.gd")

const AREA := Color(0.98, 0.83, 0.42)
const GOOD := Color(0.66, 0.90, 0.46)
const POOR := Color(1.0, 0.80, 0.20)  ## It can go here, but there is a drawback.
const BAD := Color(0.93, 0.32, 0.22)
const SELECTED := Color(1.0, 0.96, 0.82)

var _iso: Iso
var _rect := Rect2i()
var _color := AREA


func setup(iso: Iso) -> void:
	_iso = iso


func show_area(rect: Rect2i, color: Color) -> void:
	if rect == _rect and color == _color:
		return
	_rect = rect
	_color = color
	queue_redraw()


func clear_area() -> void:
	show_area(Rect2i(), AREA)


func _draw() -> void:
	if not _rect.has_area():
		return
	var corners := _iso.outline(_rect)
	draw_colored_polygon(corners, Color(_color, 0.22))
	corners.append(corners[0])
	draw_polyline(corners, _color, 2.0, true)
