extends RefCounted

## Gerstner waves shared by the ocean shader and the ship bob.
## The shader uniforms are filled from this table so the two cannot drift.
## Directions are offsets from the wind, not a single diagonal.

## One long swell along the wind, a weaker train beside it, then small chop.
## Steepness stays low so the surface is not a rubber sheet.
const REL := [0.0, 0.26, -0.7, 1.2, 0.0]
const AMP := [12.0, 5.5, 1.8, 0.7, 0.0]
const LEN := [540.0, 270.0, 110.0, 58.0, 40.0]
const STEEP := [0.15, 0.12, 0.08, 0.06, 0.0]
const PHASE := [0.35, 1.9, 3.4, 0.8, 0.0]
const SPD := [0.38, 0.62, 1.05, 1.45, 0.0]

static var time := 0.0
static var wind := Vector2.RIGHT
static var cam := Vector2.ZERO
static var world_seed := 1.0
static var _water: Node = null

static func advance(delta: float, wind_to: Vector2) -> void:
	time += delta
	if wind_to.length() > 0.001:
		wind = wind_to.normalized()

static func active_count() -> int:
	return clampi(VisualSettings.wave_count(), 1, 5)

static func sample(x: float, z: float) -> Vector3:
	var pos := Vector3(x, 0.0, z)
	var base := wind.angle()
	var n := active_count()
	for i in n:
		pos += _one(Vector2(x, z), base + REL[i], AMP[i], LEN[i], STEEP[i], PHASE[i], SPD[i])
	return pos

static func height(x: float, z: float) -> float:
	return sample(x, z).y

## Height of the surface that actually sits at this world point.
## sample() is the height of the rest vertex that then slides sideways.
static func bind_water(node: Node) -> void:
	_water = node

static func height_at(x: float, z: float) -> float:
	if _water and is_instance_valid(_water) and _water.has_method("get_wave_height"):
		return _water.get_wave_height(Vector3(x, 0.0, z))
	var moved := sample(x, z)
	var rest_x := x - (moved.x - x)
	var rest_z := z - (moved.z - z)
	return sample(rest_x, rest_z).y

static func _one(xz: Vector2, ang: float, amp: float, length: float, steep: float, phase: float, spd: float) -> Vector3:
	var dir := Vector2(cos(ang), sin(ang))
	var k := TAU / length
	var f := k * dir.dot(xz) - time * spd + phase
	var along := steep * amp * cos(f)
	return Vector3(dir.x * along, amp * sin(f), dir.y * along)

static func set_view(at: Vector2, seed_value: float) -> void:
	cam = at
	if seed_value != 0.0:
		world_seed = seed_value

static func _wrapped(v: float) -> float:
	return wrapf(v, -PI, PI)

static func apply(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	var base := wind.angle()
	mat.set_shader_parameter("wave_time", time)
	mat.set_shader_parameter("cam_xz", cam)
	mat.set_shader_parameter("wind_dir", Vector2(wind.x, wind.y))
	mat.set_shader_parameter("world_seed", world_seed)
	mat.set_shader_parameter("streak_phase", _wrapped(cam.dot(wind) * 0.045))
	mat.set_shader_parameter("rip_phase", _wrapped(cam.x * 0.73 + cam.y * 0.19))
	_apply_bed_phases(mat)
	for i in 5:
		var use := i < active_count()
		var ang: float = base + float(REL[i])
		var dir := Vector2(cos(ang), sin(ang))
		var cam_phase := _wrapped((TAU / LEN[i]) * dir.dot(cam))
		mat.set_shader_parameter("amp%d" % i, AMP[i] if use else 0.0)
		mat.set_shader_parameter("len%d" % i, LEN[i])
		mat.set_shader_parameter("steep%d" % i, STEEP[i])
		mat.set_shader_parameter("phase%d" % i, PHASE[i])
		mat.set_shader_parameter("spd%d" % i, SPD[i])
		mat.set_shader_parameter("ang%d" % i, ang)
		mat.set_shader_parameter("cam_phase%d" % i, cam_phase if use else 0.0)

static func apply_bed(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("wave_time", time)
	mat.set_shader_parameter("world_seed", world_seed)
	mat.set_shader_parameter("rip_phase", _wrapped(cam.x * 0.52 + cam.y * 0.07))
	_apply_bed_phases(mat)

static func _apply_bed_phases(mat: ShaderMaterial) -> void:
	var s := world_seed
	mat.set_shader_parameter("bed_b1", _wrapped(cam.x * 0.0038 + s * 0.17))
	mat.set_shader_parameter("bed_b2", _wrapped(cam.y * 0.0031 + s * 0.31))
	mat.set_shader_parameter("bed_r1", _wrapped(cam.x * 0.017 + s * 0.17 * 1.7))
	mat.set_shader_parameter("bed_r2", _wrapped(cam.y * 0.015 + s * 0.31 * 1.3))
	var center_a := Vector2(cos(s * 1.7), sin(s * 1.7)) * 220.0
	var center_b := Vector2(cos(s * 2.9), sin(s * 2.9)) * 640.0
	mat.set_shader_parameter("shoal0", center_a - cam)
	mat.set_shader_parameter("shoal1", center_b - cam)

static func detail_normal(seed: int) -> ImageTexture:
	var res := 128
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in res * res:
		heights[i] = rng.randf()
	for _pass in 3:
		var nxt := heights.duplicate()
		for y in res:
			for x in res:
				var acc := 0.0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var xx: int = (x + dx) & (res - 1)
						var yy: int = (y + dy) & (res - 1)
						acc += heights[yy * res + xx]
				nxt[y * res + x] = acc / 9.0
		heights = nxt
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	for y in res:
		for x in res:
			var left := heights[y * res + ((x - 1) & (res - 1))]
			var right := heights[y * res + ((x + 1) & (res - 1))]
			var up := heights[((y - 1) & (res - 1)) * res + x]
			var down := heights[((y + 1) & (res - 1)) * res + x]
			var nx := left - right
			var nz := up - down
			var ny := 0.55
			var mag := sqrt(nx * nx + ny * ny + nz * nz)
			img.set_pixel(x, y, Color(nx / mag * 0.5 + 0.5, ny / mag * 0.5 + 0.5, nz / mag * 0.5 + 0.5))
	var tex := ImageTexture.create_from_image(img)
	return tex
