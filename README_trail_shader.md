# Trail Shader for Admiral Game

Custom GPU particle trail shaders for projectiles and ship wakes in Godot 4.

## Files
- `shaders/projectile_trail.gdshader` — Stretching, fading trail for cannonballs / bullets
- `shaders/wake_trail.gdshader` — Soft expanding foam trail for boats
- `effects/projectile_trail.tscn` — Ready-to-use GPUParticles2D with trails enabled

## How to use the projectile trail
1. Instance `projectile_trail.tscn` as a child of your projectile.
2. Position it at the rear of the projectile.
3. The shader stretches particles along velocity and fades from bright head to transparent tail.
4. Enable **Trail Enabled** and adjust **Trail Lifetime** on the GPUParticles2D for a continuous ribbon.

### Code example (spawn trail with projectile)
```gdscript
# When firing
var trail = preload("res://effects/projectile_trail.tscn").instantiate()
projectile.add_child(trail)
trail.position = Vector2(-12, 0)  # behind the projectile
```

## How to use the wake trail
1. Create a GPUParticles2D on your boat.
2. Assign `wake_trail.gdshader` via a ShaderMaterial as the Process Material.
3. Set Lifetime to 1.2–2.0, Amount to 40–60, and keep it emitting.
4. Position the emitter at the stern.

## Tips
- Combine with the earlier glowing_embers or heat_shimmer shaders on the same projectile for a bright core + trail.
- For thicker trails, increase Amount and Trail Lifetime.
- On low-end devices, lower Amount or disable trails and rely on the stretched particles alone.
- You can drive `stretch_amount` or colors from code for different weapon types.

These work with the previous particle effects and shader materials.
