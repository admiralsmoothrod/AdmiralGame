class_name Disposition
extends RefCounted

## Tunable mood of every ship that is not the player.
## Threat radius, wary time, raid chance, and the flee threshold live here.

enum State { CALM, WARY, HOSTILE, FLEEING }

const THREAT_RADIUS := 260.0
const THREAT_MIN := 120.0
const THREAT_MAX := 480.0
const GUNS_ARC := 0.6
const GUNS_BONUS := 1.4
const WARY_TIME := 2.5
const WARY_DECAY := 1.6
const TERRITORY_RADIUS := 460.0
const TERRITORY_WARY_SCALE := 0.45
const SHOT_NOTICE := 78.0
const ALERT_CORE := 200.0
const ALERT_RANGE := 620.0
const NEEDY := 0.35
const RAID_CHANCE := 0.1
const RAID_INTERVAL := 5.0
const EASY_HEALTH := 0.45
const CREW_GAP := 2
const FLEE_HEALTH := 0.28
const OUTMATCH := 1.6
const LOSE_RANGE := 1050.0
const LOSE_TIME := 8.0
const CALM_TIME := 6.0
const POPULATION := 6
const RESPAWN_AFTER := 12.0
const FLAGSHIP_CHANCE := 0.35

static func power(hull_class: int, health_ratio: float) -> float:
	return float(hull_class) * 2.0 + clampf(health_ratio, 0.0, 1.0)

static func threat_radius(player_power: float, ship_power: float, guns_on: bool) -> float:
	var radius := THREAT_RADIUS * clampf(1.0 + (player_power - ship_power) * 0.22, 0.65, 1.6)
	if guns_on:
		radius *= GUNS_BONUS
	return clampf(radius, THREAT_MIN, THREAT_MAX)

static func guns_aimed(forward: Vector2, to_ship: Vector2) -> bool:
	if forward.length() < 0.001 or to_ship.length() < 0.001:
		return false
	var into := absf(wrapf(forward.angle() - to_ship.angle(), -PI, PI))
	return into <= GUNS_ARC

static func easy_target(player_class: int, enemy_class: int, health_ratio: float, player_crew: int, enemy_crew: int) -> bool:
	if health_ratio < EASY_HEALTH:
		return true
	if player_class < enemy_class:
		return true
	return enemy_crew - player_crew >= CREW_GAP

static func raid_succeeds(supplies: float, easy: bool, roll: float) -> bool:
	if supplies > NEEDY or not easy:
		return false
	return roll < RAID_CHANCE

static func should_flee(health_ratio: float, hostile: bool, player_power: float, ship_power: float, threatened: bool) -> bool:
	if health_ratio <= FLEE_HEALTH and (hostile or threatened):
		return true
	if not hostile or not threatened or health_ratio > 0.75:
		return false
	return player_power >= ship_power + OUTMATCH
