class_name VisualSettings
extends RefCounted

## One place for the picture. quality is 0 low, 1 medium, 2 high.
## Shadows, waves, and clouds all read these. Gameplay does not.

static var quality: int = 1

## Light travels down-right. Shadows fall this way. The sea shader
## uses the opposite vector, toward the sun.
const SUN_SHADOW := Vector2(0.48, 0.68)

static func detail() -> float:
	match clampi(quality, 0, 2):
		0:
			return 0.45
		2:
			return 1.55
		_:
			return 1.0

static func sun_dir() -> Vector2:
	return -SUN_SHADOW.normalized()

static func shadow_offset(scale: float = 16.0) -> Vector2:
	return SUN_SHADOW.normalized() * scale

static func cloud_coverage() -> float:
	return 0.34 if quality == 0 else 0.5

static func ocean_size() -> float:
	# Covers the top-down view. A wider mesh with a coarse grid
	# showed up as squares through the shallow water.
	return 1400.0

static func ocean_subdiv() -> int:
	match clampi(quality, 0, 2):
		0:
			return 90
		2:
			return 260
		_:
			return 170

static func bed_subdiv() -> int:
	match clampi(quality, 0, 2):
		0:
			return 180
		2:
			return 560
		_:
			return 360

static func wave_count() -> int:
	match clampi(quality, 0, 2):
		0:
			return 2
		2:
			return 4
		_:
			return 3

static func shadows_on() -> bool:
	return quality > 0
