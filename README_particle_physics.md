# GPU Particle Physics in Godot 4
## For the Admiral Game

Simulate forces entirely on the GPU inside a `shader_type particles` shader by modifying `VELOCITY` and `TRANSFORM` each frame.

### Physics systems included

| Shader | Forces | Best for |
|--------|--------|----------|
| `shaders/physics_gravity_drag.gdshader` | Gravity + air drag | Falling debris, sparks, cannonballs |
| `shaders/physics_turbulence_wind.gdshader` | Wind + procedural turbulence | Smoke, embers, floating wreckage |
| `shaders/physics_bounce.gdshader` | Gravity + simple ground bounce | Debris hitting water or deck |

### Core idea
```glsl
void process() {
	// Apply forces
	VELOCITY.xy += gravity * DELTA;
	VELOCITY.xy *= 1.0 - drag * DELTA;   // damping
	
	// Optional collision response
	if (TRANSFORM[3].y > ground_y) {
		VELOCITY.y = -VELOCITY.y * bounce;
	}
}
```

### Usage
1. Create a `GPUParticles2D`.
2. Process Material → New ShaderMaterial.
3. Assign one of the physics shaders.
4. Tune uniforms (gravity, wind, drag, bounce damping, etc.).
5. Combine with earlier rotation or velocity-alignment shaders if desired.

### Naval-specific ideas
- **Explosion debris**: `physics_gravity_drag` + `particle_tumble`
- **Smoke from damaged ships**: `physics_turbulence_wind`
- **Wreckage on water**: `physics_bounce` with a low bounce value (water absorbs energy)
- **Wind-affected embers**: turbulence shader with warm colors
- Drive `wind` or `gravity` from code based on weather or ship speed

### Limitations
- True collision with arbitrary geometry is expensive on GPU particles.
- The bounce shader uses a simple horizontal plane approximation.
- For complex interactions, hybrid CPU/GPU or a small number of CPUParticles2D may be better.

These physics shaders layer cleanly with the previous glowing, trail, rotation, and velocity-alignment effects.
