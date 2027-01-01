extends RefCounted
## The shape of the country round Jamestown, for drawn_land.gd to draw.
##
## Most of it was traced from a map of the island as it is today, from the Park Service's, which was 1,024 dots wide, and is given
## here in its dots, with north at the top. _cells() lays that over the cells, turned an eighth of the way round, so that the
## shore by the fort, which ran from the northwest to the southeast, lies along them, as buildings do. So on the finished map the river
## is at the bottom, the northwest on the left, and north is the corner at the top left. The view turns that corner to the top.
##
## The island is at some 28 cells to the mile. What is off that map is given in cells, and squeezed: the Paspahegh were some five
## miles up the river, Green Spring three and a half miles north, and the James was over two miles wide.

const TO_CELLS := 0.115
const AT := Vector2(6.9, 82.0)  ## Where the top left corner of the traced map goes, in cells.

## The James and the mouth of the Thorofare. Down the north bank from the left edge, round the island, and back along the far bank.
static var JAMES := _round(
	[Vector2(-2, 89), Vector2(5, 90.5)],
	[
		Vector2(0, 100), Vector2(30, 190), Vector2(70, 260), Vector2(95, 300), Vector2(97, 335), Vector2(118, 395),
		# The island, from the west end, where the fort was, round by Goose Hill and Lower Point to Black Point.
		Vector2(140, 440), Vector2(165, 500), Vector2(200, 545), Vector2(260, 590), Vector2(320, 640), Vector2(345, 690),
		Vector2(400, 740), Vector2(450, 800), Vector2(520, 880), Vector2(600, 950), Vector2(680, 985), Vector2(750, 985),
		Vector2(850, 950), Vector2(905, 905), Vector2(915, 870), Vector2(905, 800), Vector2(920, 760), Vector2(1015, 680),
	],
	[
		# Across the mouth of the Thorofare, and on down the north bank.
		Vector2(146, 46), Vector2(146, 37), Vector2(152, 37.5), Vector2(162, 35),
		Vector2(162, 149), Vector2(140, 148), Vector2(110, 150), Vector2(80, 148), Vector2(50, 145), Vector2(25, 139), Vector2(-2, 136),
	],
)

## Salt creeks, each from its mouth up, as points and how many cells it is from the middle to either bank there. Marsh lines their
## banks for about BANKS cells.
static var BACK_RIVER := _creek([
	# Its mouth, past Black Point, where it is called the Thorofare.
	Vector3(1060, 590, 8.0), Vector3(980, 545, 7.5), Vector3(900, 500, 7.5), Vector3(800, 465, 8.0), Vector3(715, 425, 6.5),
	Vector3(650, 405, 5.0), Vector3(600, 392, 3.8), Vector3(555, 382, 3.0), Vector3(510, 372, 2.5), Vector3(475, 340, 1.9),
	# Round Piping Point, by the fort, and into Sandy Bay.
	Vector3(440, 305, 1.7), Vector3(405, 295, 1.6), Vector3(385, 320, 1.5), Vector3(375, 370, 1.5), Vector3(350, 415, 1.5),
	Vector3(315, 448, 1.5), Vector3(280, 460, 1.5), Vector3(240, 440, 1.5), Vector3(205, 408, 1.6), Vector3(180, 385, 2.0),
	Vector3(158, 360, 2.8), Vector3(145, 320, 2.6), Vector3(138, 285, 1.8),
])
static var POWHATAN_CREEK := _creek([
	Vector3(138, 285, 1.7), Vector3(145, 235, 1.5), Vector3(170, 200, 1.6), Vector3(212, 185, 1.6), Vector3(235, 150, 1.6),
	Vector3(270, 115, 1.4), Vector3(330, 110, 1.3), Vector3(375, 105, 1.3), Vector3(385, 75, 1.2), Vector3(420, 60, 1.1),
	Vector3(430, 20, 1.1), Vector3(490, -40, 1.0), Vector3(515, -120, 0.9), Vector3(590, -190, 0.8), Vector3(620, -280, 0.7),
])
static var MILL_CREEK := _creek([
	Vector3(820, 400, 2.5), Vector3(845, 345, 2.0), Vector3(852, 310, 1.4), Vector3(870, 283, 1.2), Vector3(930, 280, 1.2),
	Vector3(950, 235, 1.1), Vector3(918, 190, 1.1), Vector3(945, 145, 1.0), Vector3(900, 120, 1.0), Vector3(888, 70, 0.9),
	Vector3(850, 40, 0.8), Vector3(810, 35, 0.7), Vector3(830, -30, 0.6),
])
## Through the marsh north of the Back River.
static var NORTH_GUT := _creek([
	Vector3(372, 335, 0.9), Vector3(345, 320, 0.8), Vector3(315, 322, 0.7), Vector3(285, 292, 0.6), Vector3(245, 272, 0.5),
])
## On the island, running in from the Thorofare and from the James.
static var KINGSMILL_CREEK := _creek([
	Vector3(725, 470, 1.3), Vector3(712, 515, 0.9), Vector3(690, 548, 0.9), Vector3(650, 565, 0.8), Vector3(600, 562, 0.7),
	Vector3(560, 545, 0.6), Vector3(510, 558, 0.5),
])
static var PASSMORE_CREEK := _creek([
	Vector3(925, 800, 1.5), Vector3(890, 800, 1.3), Vector3(860, 820, 1.2), Vector3(832, 780, 1.1), Vector3(790, 802, 1.1), Vector3(760, 768, 1.0),
	Vector3(715, 775, 0.9), Vector3(690, 802, 0.9), Vector3(640, 760, 0.8), Vector3(590, 770, 0.7), Vector3(540, 740, 0.6), Vector3(480, 715, 0.5),
])
static var PASSMORE_BRANCH := _creek([Vector3(690, 802, 0.8), Vector3(640, 830, 0.6), Vector3(570, 858, 0.5)])
static var CREEKS: Array[Array] = [BACK_RIVER, NORTH_GUT, POWHATAN_CREEK, MILL_CREEK, KINGSMILL_CREEK, PASSMORE_CREEK, PASSMORE_BRANCH]
const BANKS := 1.5
## Where people can wade Powhatan Creek: from this many cells up from its mouth, for so many.
const POWHATAN_FORDS: Array[Vector2i] = [Vector2i(16, 4), Vector2i(44, 4)]

## The neck that joined the island to the land by the Glasshouse, which the tide covered. It washed away long since, and Sandy
## Bay is larger for it.
static var NECK := _creek([Vector3(108, 325, 1.6), Vector3(122, 375, 1.6), Vector3(150, 430, 1.6)])

## The Chickahominy, fresh up above the tide, in cells. The Paspahegh lived on the point where it meets the James.
const CHICKAHOMINY: Array[Vector3] = [
	Vector3(8, 93, 4.2), Vector3(10, 85, 3.6), Vector3(8, 75, 3.2), Vector3(11, 64, 2.8), Vector3(9, 53, 2.5),
	Vector3(12, 42, 2.2), Vector3(10, 30, 2.0), Vector3(13, 19, 1.8), Vector3(11, 9, 1.7), Vector3(12, -1, 1.6),
]
const RIVER_FORDS: Array[Vector2i] = [Vector2i(27, 4), Vector2i(52, 4)]
const TOWN := Vector2i(24, 76)
const SPRING := Vector2i(28, 30)  ## Green Spring, where Governor Berkeley built his house later.

## Marsh, as middles, sizes and how far each is turned, in degrees. Then dry ground, which is laid over it.
static var MARSH := _ovals([
	[Vector2(270, 300), Vector2(150, 120), 20.0],  # North of the Back River.
	[Vector2(600, 365), Vector2(130, 30), 18.0],
	[Vector2(480, 440), Vector2(135, 105), 25.0],  # Back River Marsh.
	[Vector2(660, 540), Vector2(190, 85), 20.0],  # About Kingsmill Creek.
	[Vector2(520, 590), Vector2(150, 60), 15.0],  # Pitch and Tar Swamp.
	[Vector2(880, 630), Vector2(140, 65), 20.0],  # Black Point.
	[Vector2(880, 740), Vector2(70, 60), 0.0],
	[Vector2(700, 860), Vector2(260, 130), 20.0],  # About Passmore Creek, and down to Lower Point.
	[Vector2(500, 760), Vector2(110, 60), 45.0],  # Goose Hill.
])
static var DRY := _ovals([
	[Vector2(372, 555), Vector2(200, 150), 45.0],  # Where the fort was, with more firm ground than there was.
	[Vector2(690, 672), Vector2(300, 62), 4.0],  # The ridge down the middle of the island.
	[Vector2(450, 665), Vector2(100, 55), 40.0],  # Between them.
])

## The ships put in at the west end of the island, where the water was so deep close in that they were tied to the trees. The
## colony's first open ground is just inland.
const LANDING := Vector2i(76, 107)
const GLADE := Vector2i(82, 98)
## Where the fort stood, or near enough: a triangle with its longest side to the river, open ground inside it, and no trees in
## the way. Its sides were 420, 300 and 300 feet. Here they are about 300 each, so that men at the corners can guard all of it.
const FORT: Array[Vector2i] = [Vector2i(70, 103), Vector2i(95, 103), Vector2i(83, 81)]
const FORT_ROOM := 2.5  ## Cells round it that are clear too.
const DEEP_WITHIN := 9.0  ## Cells of the landing place where the river is deep right up to the bank.


static func _cells(dots: Vector2) -> Vector2:
	return dots.rotated(-PI / 4.0) * TO_CELLS + AT


static func _round(before: Array[Vector2], traced: Array[Vector2], after: Array[Vector2]) -> PackedVector2Array:
	var line := PackedVector2Array(before)
	for each in traced:
		line.append(_cells(each))
	line.append_array(PackedVector2Array(after))
	return line


static func _creek(traced: Array[Vector3]) -> Array[Vector3]:
	var line: Array[Vector3] = []
	for each in traced:
		var at := _cells(Vector2(each.x, each.y))
		line.append(Vector3(at.x, at.y, each.z))
	return line


static func _ovals(traced: Array[Array]) -> Array[Array]:
	var found: Array[Array] = []
	for each in traced:
		found.append([_cells(each[0]), (each[1] as Vector2) * TO_CELLS, float(each[2]) - 45.0])
	return found
