# Advanced Particle Effects for Admiral Game

These are ready-to-use Godot 4 GPUParticles2D scenes for a polished 2D top-down naval game.

## Files
- `effects/explosion.tscn` + `explosion.gd` — Fiery ship destruction burst
- `effects/water_impact.tscn` + `water_impact.gd` — Water splash on impacts
- `effects/muzzle_flash.tscn` — Short gun flash
- `effects/ship_wake.tscn` — Continuous foam trail (attach to boat stern)
- `scripts/effects_manager.gd` — Helper to spawn one-shot effects

## Setup
1. Copy the `effects/` and `scripts/` folders into your Godot project.
2. Instance `ShipWake` as a child of your boat scene (position it at the rear).
3. Add the EffectsManager script to a node in your main scene (or make it an autoload).
4. Call the spawn functions when needed:

```gdscript
# On enemy death
effects_manager.spawn_explosion(enemy.global_position)
effects_manager.spawn_water_impact(enemy.global_position)

# On firing
effects_manager.spawn_muzzle_flash(gun_muzzle.global_position, gun_muzzle.global_rotation)
```

## Tips for polish
- Add a slight screen shake on explosions.
- Use different explosion scales based on ship size.
- Layer a second smoke-only particle system on top of the explosion for more depth.
- Adjust colors in the ParticleProcessMaterial for your art style.

All effects use one-shot or continuous GPUParticles2D for good performance.
