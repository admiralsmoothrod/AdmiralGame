class_name Sailing
extends RefCounted

## Point of sail and turning radius. Wind vectors point where the wind blows toward.

const INTO_IRONS := 0.785
const CLOSE_HAULED := 1.31
const BEAM := 2.01
const BROAD := 2.70

static func point_factor(heading: Vector2, wind_to: Vector2) -> float:
	if heading.length() < 0.001 or wind_to.length() < 0.001:
		return 0.0
	var wind_from := -wind_to.normalized()
	var into := absf(wrapf(heading.normalized().angle() - wind_from.angle(), -PI, PI))
	if into < INTO_IRONS:
		return 0.05
	if into < CLOSE_HAULED:
		return lerpf(0.34, 0.58, (into - INTO_IRONS) / (CLOSE_HAULED - INTO_IRONS))
	if into < BEAM:
		return lerpf(0.78, 1.0, 1.0 - absf(into - PI * 0.5) / 0.45)
	if into < BROAD:
		return 0.9
	return 0.68

static func turn_rate(rudder: float, speed: float, max_speed: float, hull_turn: float) -> float:
	var ratio := clampf(speed / maxf(max_speed, 1.0), 0.0, 1.0)
	var tightness := lerpf(1.15, 0.4, ratio)
	return rudder * hull_turn * tightness
