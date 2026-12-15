# GPU Particle Velocity Alignment in Godot 4
## For the Admiral Game

Velocity alignment orients particles so they point in the direction they are moving. This is essential for sparks, debris, projectile trails, and muzzle flashes.

### How it works in a particle shader
In `shader_type particles`, you control the particle’s orientation with the `TRANSFORM` matrix:

```glsl
vec2 dir = normalize(VELOCITY);
TRANSFORM[0] = dir * length;          // X-axis = direction of travel
TRANSFORM[1] = vec2(-dir.y, dir.x) * width;  // Y-axis = perpendicular
```

### Included shaders
| Shader | Style | Best for |
|--------|-------|----------|
| `shaders/velocity_aligned.gdshader` | Full alignment + speed-based stretch | Sparks, debris, hard trails |
| `shaders/velocity_billboard.gdshader` | Soft billboard with partial stretch | Soft explosions, smoke, glowing bits |

### Usage
1. Create a `GPUParticles2D`.
2. Set Process Material → New ShaderMaterial.
3. Assign one of the shaders above.
4. Tune uniforms (`max_stretch`, colors, etc.).
5. Give particles some initial velocity (via ParticleProcessMaterial or by setting `VELOCITY` in `start()`).

### Comparison of techniques

| Technique | Pros | Cons |
|-----------|------|------|
| Full velocity alignment | Clear direction, great for trails | Can look stiff if stretch is too high |
| Billboard + stretch | Softer, more organic | Less obvious direction |
| Godot built-in trail | Continuous ribbon | Less control over individual particles |
| Hybrid (this + trails) | Best of both | Slightly higher cost |

### Practical tips for naval effects
- **Sparks / debris**: Use `velocity_aligned` with high `max_stretch`.
- **Muzzle flash**: Short lifetime + strong alignment for directional burst.
- **Wake foam**: Prefer the earlier `wake_trail` shader (softer, less rigid).
- **Projectiles**: Combine `velocity_aligned` or `projectile_trail` with trail_enabled for a solid ribbon.
- Drive `max_stretch` from code based on weapon type or ship speed.

### Example (manual velocity in start)
```glsl
void start() {
	VELOCITY = vec3(randf_range(-40.0, 40.0), randf_range(-80.0, -20.0), 0.0);
}
```

These shaders work alongside the previous glowing, heat, water, and trail shaders. You can layer a velocity-aligned spark system on top of an explosion for extra detail.
