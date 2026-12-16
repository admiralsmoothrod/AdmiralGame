class_name HullCatalog
extends RefCounted

const ORDER := ["cutter", "skiff", "galley", "harpooner", "sloop"]

static func hull(hull_id: String) -> ShipHull:
	return load("res://data/hulls/%s.tres" % hull_id) as ShipHull

static func all() -> Array[ShipHull]:
	var found: Array[ShipHull] = []
	for hull_id in ORDER:
		var item := hull(hull_id)
		if item:
			found.append(item)
	return found
