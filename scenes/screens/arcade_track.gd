class_name ArcadeTrack
extends RefCounted
## A board route: an ordered list of "layers" (whole rows or columns) to
## visit in order -- a unit walking this route can act on each layer as it
## arrives (ArcadeShooter pops every block of its own color in each layer).
## Not shooter-specific: any minigame that wants "deploy a unit, it walks a
## fixed path and does something at each step" can reuse this (the tower
## defense enemy path, Phase 5, is the same idea run the other way).
##
## LOOP_CW/LOOP_CCW walk the board's full border, one lap; VERTICAL/
## HORIZONTAL are a straight there-and-back along just 2 opposite sides
## (down one vertical edge and back up the other, or across one horizontal
## edge and back along the other) -- 2 legs, not the full 4-sided loop.

enum Type { VERTICAL, HORIZONTAL, LOOP_CW, LOOP_CCW }

## Each step: {"axis": "row"|"col", "index": int, "side": String}. `side` is
## which edge of the board the step sits on -- purely for a caller's own
## travel-marker placement (see ArcadeShooterBoard.edge_point()), the pop
## logic itself only needs axis + index.
static func steps(type: Type, cols: int, rows: int) -> Array[Dictionary]:
	match type:
		Type.VERTICAL:
			return _rows(rows, "left", false) + _rows(rows, "right", true)
		Type.HORIZONTAL:
			return _cols(cols, "top", false) + _cols(cols, "bottom", true)
		Type.LOOP_CW:
			return _rows(rows, "left", false) + _cols(cols, "bottom", false) + _rows(rows, "right", true) + _cols(cols, "top", true)
		Type.LOOP_CCW:
			return _cols(cols, "top", false) + _rows(rows, "right", false) + _cols(cols, "bottom", true) + _rows(rows, "left", true)
	return []


static func _rows(rows: int, side: String, reversed: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var order := range(rows - 1, -1, -1) if reversed else range(rows)
	for r in order:
		out.append({"axis": "row", "index": r, "side": side})
	return out


static func _cols(cols: int, side: String, reversed: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var order := range(cols - 1, -1, -1) if reversed else range(cols)
	for c in order:
		out.append({"axis": "col", "index": c, "side": side})
	return out
