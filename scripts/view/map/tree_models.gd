extends RefCounted
## Trees, stumps and grass, made by code as stand-ins for models from Blender.

const Maker := preload("res://scripts/view/map/maker.gd")

const BARK := Color(0.17, 0.115, 0.075)


## A clump of leaves or pine needles, to put on cards.
static func leaf_picture(needles: bool) -> ImageTexture:
	const SIZE := 128
	var picture := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 420 if needles else 170:
		var angle := dice.randf() * TAU
		var middle := Vector2.from_angle(angle) * sqrt(dice.randf()) * SIZE * (0.36 if needles else 0.40)
		var long := 13.0 if needles else dice.randf_range(6.0, 9.5)
		var wide := 1.5 if needles else long * 0.55
		var turn := angle + dice.randf_range(-0.5, 0.5) if needles else dice.randf() * TAU
		var light := dice.randf_range(0.62, 1.18) * (0.75 + 0.25 * i / 170.0 if not needles else 1.0)
		var reach := int(long) + 1
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var part := Vector2(x, y).rotated(-turn) / Vector2(long, wide)
				var at := Vector2i(middle) + Vector2i(x, y) + Vector2i(SIZE, SIZE) / 2
				if part.length() < 1.0 and Rect2i(0, 0, SIZE, SIZE).has_point(at):
					var shade := light * (1.0 - 0.22 * absf(part.y))
					picture.set_pixelv(at, Color(minf(shade * 0.80, 1), minf(shade * 0.80, 1), minf(shade * 0.72, 1), 1))
	picture.fix_alpha_edges()
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


## Bare twigs, for the same cards once the leaves have fallen.
static func twig_picture() -> ImageTexture:
	const SIZE := 128
	var picture := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	picture.fill(Color(1, 1, 1, 0))
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for i in 11:
		var angle := TAU * i / 11.0 + dice.randf_range(-0.2, 0.2)
		_twig(picture, dice, Vector2(SIZE, SIZE) / 2.0, angle, SIZE * dice.randf_range(0.26, 0.36), 3)
	picture.fix_alpha_edges()
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


static func _twig(picture: Image, dice: RandomNumberGenerator, from: Vector2, angle: float, long: float, forks: int) -> void:
	var at := from
	for step in int(long):
		at += Vector2.from_angle(angle)
		angle += dice.randf_range(-0.05, 0.05)
		for part: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN] if forks > 0 else [Vector2.ZERO, Vector2.RIGHT]:
			var dot := Vector2i(at + part)
			if Rect2i(1, 1, picture.get_width() - 2, picture.get_height() - 2).has_point(dot):
				picture.set_pixelv(dot, Color(1, 1, 1, 1))
	if forks > 0:
		for side: float in [-1.0, 1.0]:
			_twig(picture, dice, from.lerp(at, dice.randf_range(0.45, 0.95)), angle + side * dice.randf_range(0.35, 0.8), long * 0.62, forks - 1)


## An oak or something like it: a trunk, and a crown of a few round masses.
static func broadleaf(dice: RandomNumberGenerator, leaves: Material, size: float, color: Color) -> ArrayMesh:
	var maker := Maker.new()
	maker.is_plain = true
	var high := 0.95 * size
	maker.tube([
		[0.0, 0.13 * size, 0.13 * size], [0.12, 0.085 * size, 0.085 * size],
		[high, 0.055 * size, 0.055 * size, dice.randf_range(-0.06, 0.06), dice.randf_range(-0.06, 0.06)],
	], 7, BARK)
	# Uneven, with gaps between, so that the outline is a tree's and not a ball's.
	var masses := [[Vector3(dice.randf_range(-0.12, 0.12), high + 0.52 * size, dice.randf_range(-0.12, 0.12)), 0.40 * size]]
	var around := dice.randi_range(6, 8)
	var start := dice.randf() * TAU
	for i in around:
		var angle := start + TAU * i / around + dice.randf_range(-0.35, 0.35)
		var out := Vector3(cos(angle), 0, sin(angle)) * dice.randf_range(0.30, 0.60) * size
		var up := (dice.randf_range(-0.12, 0.10) if i % 2 == 0 else dice.randf_range(0.18, 0.40)) * size
		masses.append([Vector3(0, high + up, 0) + out, dice.randf_range(0.22, 0.36) * size])
	var middle := Vector3(0, high + 0.2 * size, 0)
	for mass: Array in masses.slice(1):  # Limbs, which show when the leaves are down.
		var foot := Vector3(0, high * dice.randf_range(0.62, 0.98), 0)
		var limb: Vector3 = mass[0] - foot
		var side := Vector3.UP.cross(limb).normalized()
		maker.tube([[0.0, 0.034 * size, 0.034 * size], [limb.length(), 0.010 * size, 0.010 * size]], 4, BARK, Basis(side, Vector3.UP.angle_to(limb)), foot)
	for mass: Array in masses:
		_crown(maker, dice, mass[0], mass[1], middle, high - 0.35 * size, high + 0.95 * size, color)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, leaves)
	return mesh


## One round mass of leaves: a dark core, and cards all over it.
static func _crown(
	maker: Maker, dice: RandomNumberGenerator, at: Vector3, radius: float, middle: Vector3,
	low: float, top: float, color: Color
) -> void:
	var core := color.darkened(0.55)
	core.a = 0.5  # So that the shader can tell it from the trunk.
	maker.tube([
		[-radius * 0.62, 0.01, 0.01], [-radius * 0.4, radius * 0.52, radius * 0.52], [radius * 0.1, radius * 0.66, radius * 0.66],
		[radius * 0.5, radius * 0.42, radius * 0.42], [radius * 0.66, 0.01, 0.01],
	], 7, core, Basis(), at)
	for i in 22:
		# Spread evenly over a ball.
		var y := 1.0 - 2.0 * (i + 0.5) / 22.0
		var angle := i * 2.39996 + dice.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle) * sqrt(1.0 - y * y), y, sin(angle) * sqrt(1.0 - y * y))
		if y < -0.75:
			continue
		var place := at + out * radius * Vector3(0.86, 0.80, 0.86)
		var lean := (out + Vector3(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.1, 0.6), dice.randf_range(-0.5, 0.5))).normalized()
		var round_out := ((place - middle).normalized() * 0.6 + out * 0.6 + Vector3.UP * 0.25).normalized()
		var light := lerpf(0.55, 1.15, clampf((place.y - low) / (top - low), 0.0, 1.0)) * dice.randf_range(0.88, 1.12)
		_card(maker, dice, place, lean, radius * dice.randf_range(1.05, 1.55), round_out, color * light)


static func _card(
	maker: Maker, dice: RandomNumberGenerator, at: Vector3, out: Vector3, size: float, light_from: Vector3, color: Color
) -> void:
	var side := out.cross(Vector3.UP if absf(out.y) < 0.95 else Vector3.RIGHT).normalized().rotated(out, dice.randf() * TAU)
	var up := side.cross(out)
	var half := size / 2.0
	var corners := []
	var lights := []
	for part: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var spread := (side * part.x + up * part.y) * half
		corners.append(at + spread)
		lights.append((light_from + spread * 0.5 / size).normalized())
	maker.quad(corners, out, color, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], lights)


## Tiers of drooping branches up a straight trunk.
static func pine(dice: RandomNumberGenerator, needles: Material) -> ArrayMesh:
	var maker := Maker.new()
	maker.is_plain = true
	var color := Color(0.155, 0.255, 0.120)
	const HIGH := 2.35
	maker.tube([[0.0, 0.085, 0.085], [HIGH * 0.9, 0.015, 0.015]], 6, BARK)
	const TIERS := 8
	for tier in TIERS:
		var part := float(tier) / (TIERS - 1)
		var y := lerpf(0.52, HIGH - 0.08, part)
		var reach := lerpf(0.62, 0.10, pow(part, 0.85))
		maker.tube([
			[y - reach * 0.32, reach * 0.62, reach * 0.62], [y + reach * 0.28 + 0.05, 0.02, 0.02],
		], 8, color.darkened(0.6))
		var count := int(lerpf(9, 4, part))
		for i in count:
			var angle := TAU * (i + dice.randf_range(-0.2, 0.2)) / count + tier * 0.7
			var out := Vector3(cos(angle), 0, sin(angle))
			var lean := (out * 0.62 + Vector3.UP).normalized()
			var place := Vector3(0, y - reach * 0.14, 0) + out * reach * 0.60
			var light := lerpf(0.62, 1.25, part) * dice.randf_range(0.85, 1.15)
			_card(maker, dice, place, lean, reach * 1.15 + 0.07, (out + Vector3.UP * 0.55).normalized(), color * light)
	_card(maker, dice, Vector3(0, HIGH, 0), Vector3(1, 0.3, 0).normalized(), 0.22, Vector3.UP, color * 1.3)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, needles)
	return mesh


## A tree that was girdled: its trunk, and what is left of a few limbs.
static func bare(dice: RandomNumberGenerator, material: Material) -> ArrayMesh:
	const GRAY := Color(0.235, 0.205, 0.170)
	var maker := Maker.new()
	maker.is_plain = true
	var high := dice.randf_range(1.15, 1.45)
	maker.tube([[0.0, 0.13, 0.13], [0.12, 0.085, 0.085], [high, 0.022, 0.022, dice.randf_range(-0.08, 0.08), dice.randf_range(-0.08, 0.08)]], 7, GRAY)
	var limbs := dice.randi_range(3, 5)
	for i in limbs:
		var around := Basis(Vector3.UP, TAU * i / limbs + dice.randf_range(-0.4, 0.4))
		var out := around * Basis(Vector3.RIGHT, dice.randf_range(0.7, 1.1))
		maker.tube([[0.0, 0.032, 0.032], [dice.randf_range(0.22, 0.48), 0.009, 0.009]], 5, GRAY.darkened(0.15), out, Vector3(0, high * lerpf(0.45, 0.88, float(i) / limbs), 0))
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	return mesh


static func stump(material: Material) -> ArrayMesh:
	var maker := Maker.new()
	maker.is_plain = true
	maker.tube([[0.0, 0.15, 0.15], [0.05, 0.10, 0.10], [0.15, 0.09, 0.09]], 8, BARK)
	maker.tube([[0.148, 0.078, 0.078], [0.155, 0.078, 0.078]], 8, Color(0.55, 0.39, 0.21))
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	return mesh


## A few blades, bending outward.
static func tuft(material: Material, blades: int, high: float, color: Color) -> ArrayMesh:
	var maker := Maker.new()
	for i in blades:
		var angle := i * 2.39996
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := out.cross(Vector3.UP) * 0.013
		var foot := out * 0.035 * (i % 3)
		var tall := high * (0.65 + (i * 37 % 10) * 0.045)
		var tip := foot + out * tall * 0.45 + Vector3.UP * tall
		var light := (Vector3.UP * 1.5 + out).normalized()
		for point: Array in [[foot - side, 0.55], [foot + side, 0.55], [tip, 1.15]]:
			maker.corner(point[0], light, color * float(point[1]))
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	return mesh
