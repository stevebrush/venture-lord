extends RefCounted
## Round lines and cones in the world, for arrows and bands. They are drawn over everything, so they are shaded here, and only the side
## towards the camera is made.

const ACROSS := 4  ## Strips to the side of a tube that is seen.
const SIDES := 18  ## Of a cone.
const EDGE := Color(0.05, 0.07, 0.03, 0.6)  ## Round each, to be seen against grass and trees.
const EDGE_WIDE := 1.3  ## Points.
const DARKEST := 0.55
const LIGHT := Vector3(-0.45, 0.75, 0.50)  ## Where it comes from: right, up and towards the camera.


static func material(priority: int) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.vertex_color_use_as_albedo = true
	made.vertex_color_is_srgb = true
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.no_depth_test = true
	made.render_priority = priority
	return made


## How many cells a point on the screen is.
static func point(camera: Camera3D) -> float:
	return camera.size / camera.get_viewport().get_visible_rect().size.y


static func _lit(color: Color, normal: Vector3, camera: Camera3D) -> Color:
	var strong := lerpf(DARKEST, 1.0, clampf(0.35 + 0.75 * normal.dot((camera.global_basis * LIGHT).normalized()), 0.0, 1.0))
	return Color(color.r * strong, color.g * strong, color.b * strong, color.a)


## A tube along `points`, with a color for each of them.
static func add_tube(lines: ImmediateMesh, points: PackedVector3Array, colors: PackedColorArray, radius: float, camera: Camera3D) -> void:
	var back := camera.global_basis.z
	var sides: Array[Vector3] = []
	for i in points.size():  # Shared by the two parts that meet there, for no gaps.
		var along := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side := along.cross(back).normalized()
		sides.append(side if side != Vector3.ZERO else camera.global_basis.x)
	for k in ACROSS:
		var one := PI * k / ACROSS
		var two := PI * (k + 1) / ACROSS
		for i in points.size() - 1:
			var a := sides[i] * cos(one) + back * sin(one)
			var b := sides[i] * cos(two) + back * sin(two)
			var c := sides[i + 1] * cos(two) + back * sin(two)
			var d := sides[i + 1] * cos(one) + back * sin(one)
			for each: Array in [[i, a], [i, b], [i + 1, c], [i, a], [i + 1, c], [i + 1, d]]:
				lines.surface_set_color(_lit(colors[each[0]], each[1], camera))
				lines.surface_add_vertex(points[each[0]] + each[1] * radius)


## A ball, which looks like a small round button from anywhere.
static func add_ball(lines: ImmediateMesh, at: Vector3, radius: float, color: Color, camera: Camera3D) -> void:
	var back := camera.global_basis.z
	for i in SIDES:
		var a := camera.global_basis.x * cos(TAU * i / SIDES) + camera.global_basis.y * sin(TAU * i / SIDES)
		var b := camera.global_basis.x * cos(TAU * (i + 1) / SIDES) + camera.global_basis.y * sin(TAU * (i + 1) / SIDES)
		for each: Array in [[at, back], [at + a * radius, a], [at + b * radius, b]]:
			lines.surface_set_color(_lit(color, each[1], camera))
			lines.surface_add_vertex(each[0])


static func add_cone(lines: ImmediateMesh, base: Vector3, tip: Vector3, radius: float, color: Color, camera: Camera3D) -> void:
	var back := camera.global_basis.z
	var way := (tip - base).normalized()
	var one := way.cross(back).normalized()
	if one == Vector3.ZERO:
		one = camera.global_basis.x
	var two := way.cross(one)
	var slope := radius / maxf(0.001, base.distance_to(tip))
	for is_base: bool in [true, false]:
		for i in SIDES:
			var a := one * cos(TAU * i / SIDES) + two * sin(TAU * i / SIDES)
			var b := one * cos(TAU * (i + 1) / SIDES) + two * sin(TAU * (i + 1) / SIDES)
			var normal := -way if is_base else ((a + b).normalized() + way * slope).normalized()
			if normal.dot(back) <= 0.0:
				continue
			for each: Array in [[base + a * radius, a], [base + b * radius, b], [base if is_base else tip, (a + b).normalized()]]:
				lines.surface_set_color(_lit(color, normal if is_base else (each[1] + way * slope).normalized(), camera))
				lines.surface_add_vertex(each[0])
