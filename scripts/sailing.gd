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

const ACCEL := 240.0
const COAST := 75.0
const SAIL_TRIM := 0.7
const OAR_TRIM := 0.85
const REVERSE := 0.45
const LATERAL_BLEED := 3.2
const LAY_OFF := 0.2

## Shared by the player and every enemy. trim and rudder are -1..1.
static func step(delta: float, forward: Vector2, velocity: Vector2, sail_amount: float, trim: float, rudder: float, wind_to: Vector2, wind_strength: float, max_speed: float, hull_turn: float, oared: bool) -> Dictionary:
	var amount := sail_amount
	if oared:
		amount = clampf(amount + trim * OAR_TRIM * delta, -REVERSE, 1.0)
	else:
		amount = clampf(amount + trim * SAIL_TRIM * delta, 0.0, 1.0)
	var drive := amount
	if not oared:
		drive *= wind_strength * point_factor(forward, wind_to)
	var target := max_speed * drive
	var forward_speed := velocity.dot(forward)
	var rate := ACCEL if absf(trim) > 0.05 or drive > 0.2 else COAST
	var along := move_toward(forward_speed, target, rate * delta)
	var lateral := velocity - forward * forward_speed
	var next_velocity := forward * along + lateral * maxf(0.0, 1.0 - LATERAL_BLEED * delta)
	var yaw := turn_rate(rudder, next_velocity.length(), max_speed, hull_turn) * delta
	return {"velocity": next_velocity, "yaw": yaw, "sail_amount": amount}

## Heading that makes way. Inside the no-go cone, fall off onto the given tack.
static func course(desired: Vector2, wind_to: Vector2, tack: float) -> Vector2:
	if desired.length() < 0.001:
		return Vector2.UP
	var aim := desired.normalized()
	if wind_to.length() < 0.001:
		return aim
	var wind_from := -wind_to.normalized()
	var into := absf(wrapf(aim.angle() - wind_from.angle(), -PI, PI))
	if into >= INTO_IRONS + LAY_OFF:
		return aim
	var sign_tack := 1.0 if tack >= 0.0 else -1.0
	return wind_from.rotated(sign_tack * (INTO_IRONS + LAY_OFF))
