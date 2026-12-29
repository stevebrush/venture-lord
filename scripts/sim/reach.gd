extends RefCounted
## On trial, in Survival (`sim.picks_work`): how far buildings reach, in whole cells. A building reaches the cells within so far of its
## middle, and any other that stands on one of them is near enough. The map lights those cells, so what counts can be seen.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")


## How far from their work people will sleep.
static func daily(sim: Colony) -> float:
	return B.NEEDS_WITHIN if sim.picks_work else B.EATS_WITHIN


static func middle(rect: Rect2i) -> Vector2:
	return Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0


## How far the closest cell of `to` is from the middle of `from`.
static func gap(from: Rect2i, to: Rect2i) -> float:
	var at := middle(from)
	return at.distance_to(Vector2(Vector2i(at.round()).clamp(to.position, to.end - Vector2i.ONE)))


static func touches(from: Rect2i, within: float, to: Rect2i) -> bool:
	return gap(from, to) <= within


static func cells(from: Rect2i, within: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var at := middle(from)
	var far := ceili(within)
	for y in range(floori(at.y) - far, ceili(at.y) + far + 1):
		for x in range(floori(at.x) - far, ceili(at.x) + far + 1):
			if at.distance_to(Vector2(x, y)) <= within:
				found.append(Vector2i(x, y))
	return found
