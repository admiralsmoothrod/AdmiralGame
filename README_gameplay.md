# Admiral Game - Core Gameplay

Basic playable loop with all the particle effects integrated.

## Controls
- Arrow keys / WASD: Move and rotate
- Space / ui_accept: Shoot

## Core loop
1. Sail your small boat
2. Shoot enemy ships
3. Enemies explode with the advanced particle effects we built
4. Every 5 kills you level up (faster speed + faster fire rate)
5. Continuous wake trail behind your boat
6. Projectile trails + muzzle flashes

## Setup in Godot
1. Copy all folders (`scenes/`, `scripts/`, `effects/`, `shaders/`, `assets/`) into your project.
2. Import the generated boat images as textures (rename/copy the imagine images to `assets/player_boat.png` and `assets/enemy_ship.png`).
3. Assign the particle scenes in the inspector:
   - Player: projectile_scene, muzzle_flash_scene, wake_scene
   - Enemy: explosion_scene, water_impact_scene
   - Projectile: trail_scene
4. Create a Main scene, instance PlayerBoat, add an EnemySpawner node.
5. Make sure input map has ui_up/down/left/right and ui_accept.

## Particle integration
- Wake: continuous on boat stern
- Muzzle flash: on every shot
- Projectile trail: attached to bullets
- Explosion + water impact: on enemy death
- All previous shaders (glow, heat, velocity align, rotation, physics) can be swapped into these scenes for extra polish.

The game already looks sweet with the effects layered in. Next we can add UI, more upgrade tiers, different enemy types, or water shader background.
