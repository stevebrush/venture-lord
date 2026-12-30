extends RefCounted
## The colors that mean something, by what they mean. A color says how something is, and a picture or a word what it is. No color is
## ever the only thing that says it, as some players can't tell red from green. Anything new that says how things stand takes its color
## from here, and never makes one of its own. What only decorates (wood, parchment, gold in a title) may have any color, but
## not one of these. The whole rule is under "What colors mean" in CLAUDE.md.
##
## Each has up to three strengths: a bright one for lines on the map, a deep one with "SIGN" for behind a white picture and for bars, and
## a dark one with "INK" for words on parchment.

## Good, working, near enough.
const GOOD := Color(0.40, 0.86, 0.28)
const GOOD_SIGN := Color(0.20, 0.50, 0.16)
const GOOD_INK := Color(0.29, 0.42, 0.16)

## It works, but not as well as it might.
const POOR := Color(1.0, 0.80, 0.16)
const POOR_SIGN := Color(0.74, 0.49, 0.03)
const POOR_INK := Color(0.63, 0.38, 0.04)

## Harmful, stopped, or waiting for the player.
const BAD := Color(1.0, 0.27, 0.17)
const BAD_SIGN := Color(0.76, 0.15, 0.10)
const BAD_INK := Color(0.58, 0.16, 0.11)

## Not there, or turned off.
const MISSING := Color(0.74, 0.73, 0.70)
const MISSING_SIGN := Color(0.52, 0.51, 0.49)
const MISSING_INK := Color(0.43, 0.33, 0.22)

## Only so that the player knows: neither good nor bad.
const NEWS := Color(0.28, 0.62, 1.0)
const NEWS_SIGN := Color(0.16, 0.43, 0.70)

## What the player has chosen, and how far it reaches. In a window, dark ink stands for this, as white can't be seen on parchment.
const CHOSEN := Color(1.0, 0.97, 0.85)

const ON_SIGN := Color(0.97, 0.96, 0.92)  ## The picture on any sign.

## Laid over a building that is only planned, which is lit like any other.
const GOOD_GHOST := Color(0.62, 0.78, 0.45, 0.70)
const POOR_GHOST := Color(0.88, 0.72, 0.32, 0.70)
const BAD_GHOST := Color(0.86, 0.30, 0.22, 0.70)

## Laid on the ground, the stronger the better a place is. It has to be seen on grass and on snow, where white and a duller green can't.
const GOOD_GROUND := Color(0.40, 0.95, 0.20)
## The same for where a well could go, at the edge of each kind of ground. It fades away farther in. Duller than the outline of the well.
const GOOD_WATER := Color(0.30, 0.62, 0.22, 0.62)
const POOR_GROUND := Color(0.85, 0.68, 0.22, 0.42)
const BAD_GROUND := Color(0.72, 0.18, 0.12, 0.42)
const RIM := Color(0.05, 0.07, 0.03, 0.55)  ## Round lines on the map, so that pale ones show on snow.

const STRETCHED_FROM := 0.5


## For what is so much of a reach away, from 0 to 1: green, and yellower toward the edge.
static func within_reach(pull: float) -> Color:
	return GOOD.lerp(POOR, clampf((pull - STRETCHED_FROM) / (1.0 - STRETCHED_FROM), 0.0, 1.0))
