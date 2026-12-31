extends RefCounted
## The shape of the country round Jamestown, for drawn_land.gd to draw. Places are cells
## of the finished map, with north at the top.
##
## The island and what is close to it are at about 26 cells to the mile, as near as they
## can be got from the Park Service's map. West of Powhatan Creek the country is squeezed,
## so that the Paspahegh, who were some five miles up the river, are on the map at all. So
## is the James: it was over two miles wide. The west end of the island reaches a few cells farther into it than it
## did, and more of it is dry, so that there is room for a town.

## The James. Its north bank from the west edge of the map to the east, with Sandy Bay
## and the shore of the island on the way, and then its south bank back again.
const JAMES: PackedVector2Array = [
	Vector2(-2, 55), Vector2(8, 57), Vector2(20, 59), Vector2(32, 61), Vector2(44, 62),
	Vector2(52, 63.5), Vector2(56, 66), Vector2(59, 70), Vector2(60.5, 75), Vector2(61.5, 79),
	# Sandy Bay.
	Vector2(63, 80.5), Vector2(65.5, 80), Vector2(67, 81.5), Vector2(67.3, 84), Vector2(66, 86),
	# The island, from the west end, where the fort was, round to Black Point.
	# Its bank ran southeast from there. Here it winds south past the fort, whose river side can so lie along the cells: a
	# little cove below the landing place, a blunt point by the gate, and a longer cove before it turns east.
	Vector2(65.5, 88), Vector2(66.3, 92), Vector2(67.4, 95), Vector2(69, 97.2), Vector2(68.8, 99.2),
	Vector2(66.6, 101.4), Vector2(64.6, 103.6), Vector2(64.3, 105.6), Vector2(66, 107.8), Vector2(68.3, 109.6), Vector2(69.4, 112),
	Vector2(69, 114.6), Vector2(70.6, 117.2), Vector2(74.5, 118), Vector2(78, 116.8), Vector2(82, 117.4), Vector2(87, 119.6), Vector2(94, 119.8),
	Vector2(102, 120.7), Vector2(108, 122), Vector2(112.8, 122.1), Vector2(118.6, 120.7),
	Vector2(123.7, 115.6), Vector2(129.5, 109.8), Vector2(132.4, 104.7), Vector2(134, 103),
	# Across the mouth of the Thorofare, and on down the north bank.
	Vector2(138, 93), Vector2(144, 94), Vector2(150, 97), Vector2(156, 101), Vector2(162, 104),
	# The far bank.
	Vector2(162, 146), Vector2(150, 148), Vector2(135, 150), Vector2(120, 149), Vector2(100, 145),
	Vector2(80, 140), Vector2(60, 135), Vector2(40, 128), Vector2(20, 122), Vector2(-2, 118),
]

## Salt creeks, each from its mouth up, as points and how far it is from the middle to
## either bank there. Marsh lines their banks for about BANKS cells.
const BACK_RIVER: Array[Vector3] = [
	# Its mouth, past Black Point, where it is called the Thorofare.
	Vector3(138, 102, 5.0), Vector3(134.5, 99.6, 4.8), Vector3(130.5, 96, 4.6), Vector3(126, 92.4, 4.3),
	Vector3(120, 88.7, 3.9), Vector3(112.8, 85.1, 3.4), Vector3(105.6, 81.5, 2.9), Vector3(98.3, 78.6, 2.4),
	Vector3(92, 76.8, 2.0), Vector3(87.5, 76.3, 1.8), Vector3(83.5, 77.5, 1.6), Vector3(82, 82.5, 1.4),
	# Round the west end of the island, and nearly to Sandy Bay.
	Vector3(80, 88.5, 1.3), Vector3(75, 88.4, 1.2), Vector3(70.8, 87.6, 1.0),
]
const POWHATAN_CREEK: Array[Vector3] = [
	Vector3(54, 64, 2.2), Vector3(60, 63, 1.9), Vector3(66, 63, 1.7), Vector3(72, 62, 1.5),
	Vector3(80, 61, 1.4), Vector3(88, 60, 1.3), Vector3(95, 57, 1.2), Vector3(99, 50, 1.1),
	Vector3(100, 42, 1.0), Vector3(98, 34, 0.9), Vector3(100, 26, 0.8), Vector3(99, 18, 0.7),
]
const MILL_CREEK: Array[Vector3] = [
	Vector3(120, 85, 1.2), Vector3(122, 80, 1.1), Vector3(124, 72, 1.0), Vector3(122, 66, 0.9),
	Vector3(126, 60, 0.8), Vector3(125, 52, 0.7), Vector3(127, 45, 0.6),
]
const GLEBE_GUT: Array[Vector3] = [
	Vector3(131, 86, 0.8), Vector3(131, 79, 0.7), Vector3(134, 74, 0.6), Vector3(133, 68, 0.5),
]
## On the island, running in from the Thorofare and from the James.
const KINGSMILL_CREEK: Array[Vector3] = [
	Vector3(115, 88, 0.9), Vector3(111, 90, 0.8), Vector3(108, 92, 0.7), Vector3(104, 95, 0.6),
	Vector3(99, 98, 0.5),
]
const PASSMORE_CREEK: Array[Vector3] = [
	Vector3(109, 122.5, 0.9), Vector3(107, 118, 0.8), Vector3(103, 115, 0.7), Vector3(98, 114, 0.6),
	Vector3(93, 112, 0.5),
]
const CREEKS: Array[Array] = [BACK_RIVER, POWHATAN_CREEK, MILL_CREEK, GLEBE_GUT, KINGSMILL_CREEK, PASSMORE_CREEK]
const BANKS := 1.8
## Where people can wade Powhatan Creek: from this many cells up from its mouth, for so many.
const POWHATAN_FORDS: Array[Vector2i] = [Vector2i(13, 4), Vector2i(36, 4)]

## The neck that joined the island to the land by the Glasshouse, which the tide covered.
## It washed away long since, and Sandy Bay is where it was.
const NECK: Array[Vector3] = [Vector3(66, 86, 1.6), Vector3(70.5, 87.6, 1.6)]

## The Chickahominy, fresh up above the tide. The Paspahegh lived on the point where it
## meets the James.
const CHICKAHOMINY: Array[Vector3] = [
	Vector3(10, 59, 4.2), Vector3(11, 52, 3.6), Vector3(9, 45, 3.0), Vector3(12, 37, 2.6),
	Vector3(10, 28, 2.2), Vector3(13, 19, 1.9), Vector3(11, 10, 1.7), Vector3(12, -1, 1.6),
]
const RIVER_FORDS: Array[Vector2i] = [Vector2i(27, 4), Vector2i(46, 4)]
const TOWN := Vector2i(27, 47)
## Green Spring, some three and a half miles north and a little west of the island, where Governor Berkeley built his
## house later. It is farther east here than it was, as the country west of Powhatan Creek is squeezed.
const SPRING := Vector2i(42, 9)

## Marsh, as middles, sizes and how far each is turned, in degrees. Then dry ground, which
## is laid over it.
const MARSH: Array[Array] = [
	[Vector2(92, 84), Vector2(9, 5), 20.0],  # Back River Marsh.
	[Vector2(108, 92), Vector2(9, 5), 30.0],  # About Kingsmill Creek.
	[Vector2(88, 99), Vector2(10, 4), 25.0],  # Pitch and Tar Swamp.
	[Vector2(102, 114), Vector2(13, 5), 20.0],  # About Passmore Creek.
	[Vector2(116, 111), Vector2(7, 6), 0.0],
	[Vector2(111, 117.5), Vector2(11, 5), 5.0],  # The bank by the fort was dry, and this is well east of it.
	[Vector2(126, 104), Vector2(7, 5), 40.0],  # Black Point.
	[Vector2(120, 98), Vector2(6, 5), 0.0],
	[Vector2(74, 79), Vector2(7, 5), 0.0],  # By the Glasshouse.
	[Vector2(64, 76), Vector2(3, 4), 0.0],
]
const DRY: Array[Array] = [
	[Vector2(76, 96), Vector2(13, 8), 38.0],  # Where the fort was, with more firm ground than there was.
	[Vector2(104, 105), Vector2(18, 5), 25.0],  # The ridge down the middle of the island.
]

## The ships put in at the west end of the island, where the water was so deep close in
## that they were tied to the trees. The colony's first open ground is just inland.
const LANDING := Vector2i(67, 93)
const GLADE := Vector2i(73, 94)
## Where the fort stood, or near enough: a triangle with its longest side to the river, open ground inside it, and no trees in
## the way. Its sides were 420, 300 and 300 feet, and are shorter here, so that men at the corners can guard all of it. The river
## side lies along the cells, as buildings do, so that a town can be laid out against it.
const FORT: Array[Vector2i] = [Vector2i(72, 91), Vector2i(72, 113), Vector2i(90, 102)]
const FORT_ROOM := 2.5  ## Cells round it that are clear too.
const DEEP_WITHIN := 9.0  ## Cells of the landing place where the river is deep right up to the bank.
