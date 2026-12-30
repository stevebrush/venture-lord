extends RefCounted
## What settlers have already set out to do, so two don't chase the same thing.
## Worked out fresh from the settlers each time, so it can never go stale.

const B := preload("res://scripts/sim/balance.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Settler := preload("res://scripts/sim/settler.gd")

var trees: Dictionary[Vector2i, int] = {}  ## To how many are felling each, or digging up its stump.
var piles: Dictionary[Vector3i, int] = {}
var stock: Dictionary[Vector2i, int] = {}  ## (building id, good) to amount.
var inbound: Dictionary[Vector2i, int] = {}  ## (building id, good) to amount.


static func of(sim: Colony) -> Claims:
	var claims := Claims.new()
	for settler in sim.settlers:
		match settler.task:
			Settler.Task.CHOP, Settler.Task.GRUB:
				claims.trees[settler.target] = claims.trees.get(settler.target, 0) + 1
			Settler.Task.HAUL:
				var going := Vector2i(settler.to_id, settler.good)
				claims.inbound[going] = claims.inbound.get(going, 0) + settler.load
				if settler.carrying != B.Good.NONE:
					continue
				if settler.from_id == Settler.FROM_GROUND:
					var pile := Vector3i(settler.target.x, settler.target.y, settler.good)
					claims.piles[pile] = claims.piles.get(pile, 0) + settler.load
				else:
					var store := Vector2i(settler.from_id, settler.good)
					claims.stock[store] = claims.stock.get(store, 0) + settler.load
	return claims
