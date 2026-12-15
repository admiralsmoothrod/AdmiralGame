# Exploring GPU Particle Shaders in Godot 4
## For the Admiral Game (naval combat)

Godot 4 GPUParticles2D can use custom `shader_type particles` shaders for advanced control beyond ParticleProcessMaterial.

### What you get with custom particle shaders
- Full control over velocity, color, scale, and transform per particle in the `process()` function
- Access to `TIME`, `DELTA`, `COLOR` (lifetime alpha), `VELOCITY`, `CUSTOM`, `TRANSFORM`
- Procedural effects: flicker, turbulence, heat glow, foam blending, expanding cores
- Better performance than many CPU particles when used carefully

### Included shaders
| File | Use case | Key features |
|------|----------|--------------|
| `shaders/glowing_embers.gdshader` | Explosions, burning debris | Flicker, color ramp, upward bias |
| `shaders/water_foam.gdshader` | Splashes, wakes | Foam/water mix, soft pulse, fast fade |
| `shaders/heat_shimmer.gdshader` | Muzzle flashes, big explosions | Expanding core, turbulence, heat glow |

### How to use a custom particle shader
1. Create a `GPUParticles2D` node.
2. In the inspector, set **Process Material** → New ShaderMaterial.
3. Assign one of the `.gdshader` files above to the ShaderMaterial.
4. Tune the uniforms (glow intensity, colors, etc.) in the inspector.
5. Set Amount, Lifetime, Explosiveness, and One Shot as usual.

### Example scene setup (pseudo)
```
GPUParticles2D
  Amount = 64
  Lifetime = 0.8
  One Shot = true
  Explosiveness = 0.95
  Process Material = ShaderMaterial (glowing_embers.gdshader)
```

### Tips for naval polish
- Layer two GPUParticles2D on an explosion (one glowing_embers + one water_foam) for better depth.
- Drive shader uniforms from code (e.g. raise glow_intensity on critical hits).
- Combine with a simple screen-space distortion or bloom post-process for extra impact.
- Keep particle counts reasonable (32–80) for mobile/web exports.

### Next exploration ideas
- Trail shaders that sample previous positions
- Texture-based particles (use a noise or sprite atlas)
- Collision-aware particles (requires extra setup)
- Combining with Godot’s built-in ParticleProcessMaterial for hybrid control

Copy the `shaders/` folder into your project and experiment. The previous particle scenes can be upgraded by swapping their process material for these shaders.
