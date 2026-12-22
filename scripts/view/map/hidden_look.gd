extends RefCounted
## The line round people and buildings where something hides them. Lay what `over()` gives
## over a model as its `material_overlay`. Things with the same mark share one line where
## they overlap, and those with a lower mark are drawn over the rest.

const MASK := preload("res://scripts/view/map/hidden_mask.gdshader")
const LINE := preload("res://scripts/view/map/hidden_line.gdshader")

const PERSON := 1
const BUILDING := 2
const WIDE := 0.0013  ## As a part of the height of the screen.
const WAYS := 4


## Only keeps the lines round other things off this one.
static func mask(mark: int) -> ShaderMaterial:
	var made := _material(MASK, mark)
	made.render_priority = -2 * mark  # All of these before any of the lines, and all before the sea and the mist.
	return made


static func over(mark: int, color: Color) -> ShaderMaterial:
	var first := mask(mark)
	var last := first
	for i in WAYS:
		var line := _material(LINE, mark)
		line.render_priority = first.render_priority + 1
		line.set_shader_parameter("color", color)
		line.set_shader_parameter("aside", Vector2.from_angle(TAU * (i + 0.5) / WAYS) * WIDE)
		last.next_pass = line
		last = line
	return first


## A shader can only have its mark written into it.
static func _material(shader: Shader, mark: int) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader
	if mark != 1:
		made.shader = Shader.new()
		made.shader.code = shader.code.replace(", 1;", ", %d;" % mark)
	return made
