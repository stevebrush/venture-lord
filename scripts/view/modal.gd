extends Control
## A window in the middle of the screen that covers everything else, so nothing
## behind it can be clicked.

const Widgets := preload("res://scripts/view/widgets.gd")

var panel: PanelContainer
var shade := ColorRect.new()  ## Over everything behind it.
var middle := CenterContainer.new()  ## Where the panel goes.


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	shade.color = Color(0.05, 0.05, 0.04, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	panel = PanelContainer.new()
	middle.add_child(panel)
