extends RefCounted
## The line round people and buildings where something hides them. Lay what `over()` gives
## over a model as its `material_overlay`. Things with the same mark share one line where
## they overlap, and those with a lower mark are drawn over the rest.

const MASK := preload("res://scripts/view/map/hidden_mask.gdshader")
const LINE := preload("res://scripts/view/map/hidden_line.gdshader")

const CHOSEN_LINE := preload("res://scripts/view/map/chosen_line.gdshader")

const PERSON := 1
const BUILDING := 2
const WIDE := 0.0013  ## As a part of the height of the screen.
const CHOSEN := 3
const WAYS := 4
const CHOSEN_WIDE := 0.0036  ## The same, for the building that is chosen,
const RIM_WIDE := 0.0052  ## with a dark rim as far out as this.
const CHOSEN_WAYS := 8


## Only keeps the lines round other things off this one.
static func mask(mark: int) -> ShaderMaterial:
	var made := _material(MASK, mark)
	made.render_priority = -2 * mark - 3  # All of these before the sea and the mist, with room for round_it() after them.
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


## A thick line all round something, with a dark rim, drawn over whatever is in front of it.
static func round_it(mark: int, color: Color, rim: Color) -> ShaderMaterial:
	var first := mask(mark)
	first.render_priority = -3  # After all the others, or whatever else has a line would take its mark off where they overlap.
	var last := first
	for each: Array in [[color, CHOSEN_WIDE], [rim, RIM_WIDE]]:  # The rim only goes where the line isn't.
		for i in CHOSEN_WAYS:
			var line := _material(CHOSEN_LINE, mark)
			line.render_priority = first.render_priority + (1 if each[1] == CHOSEN_WIDE else 2)
			line.set_shader_parameter("color", each[0])
			line.set_shader_parameter("aside", Vector2.from_angle(TAU * i / CHOSEN_WAYS) * each[1])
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
