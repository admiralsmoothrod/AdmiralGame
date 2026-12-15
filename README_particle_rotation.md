# GPU-Based Particle Rotation in Godot 4
## For the Admiral Game

Control particle rotation entirely on the GPU inside a `shader_type particles` shader by modifying the `TRANSFORM` matrix.

### Rotation techniques included

| Shader | Behavior | Best for |
|--------|----------|----------|
| `shaders/particle_spin.gdshader` | Constant spin speed | Sparks, glowing bits, simple debris |
| `shaders/particle_tumble.gdshader` | Faster rotation when moving fast | Explosion debris, tumbling wreckage |
| `shaders/particle_lifetime_spin.gdshader` | Fast spin at birth, slows as it dies | Impacts, explosions, muzzle debris |

### Core technique
```glsl
float angle = TIME * spin_speed;
float c = cos(angle);
float s = sin(angle);
mat2 rot = mat2(vec2(c, -s), vec2(s, c));

TRANSFORM[0] = rot * TRANSFORM[0];
TRANSFORM[1] = rot * TRANSFORM[1];
```

### Usage
1. Create a `GPUParticles2D`.
2. Process Material → New ShaderMaterial.
3. Assign one of the rotation shaders.
4. Adjust uniforms (`spin_speed`, `tumble_strength`, colors, etc.).
5. Combine with velocity alignment if you want both direction and spin.

### Combining with previous effects
- Layer `particle_tumble` on top of the glowing embers explosion.
- Use `particle_lifetime_spin` for cannon impact debris.
- Mix with `velocity_aligned` by applying rotation after the stretch alignment.
- Drive `spin_speed` from code for different weapon types.

### Tips
- Store per-particle random values in `CUSTOM` during `start()`.
- Multiply rotation by `life` if you want spin to fade.
- Keep particle counts moderate when using heavy rotation + stretch.
- For very dense effects, prefer the simpler `particle_spin` shader.

These shaders work with all the earlier particle systems (explosions, trails, wakes, velocity alignment).
