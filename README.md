# AdmiralGame

Top-down naval game about starting in a small ship and building up through combat, salvage, and trade.

The target design is [docs/DESIGN.md](docs/DESIGN.md). What you can play is the bay sandbox: pick one of five starter hulls and a sinking mode in one of four save slots, then fight waves while the wind drifts. Ports are not in yet. W and S set the sail (or the oars). A and D steer. Space fires. The mouse wheel, or the + and - keys, zooms the view.

The picture is a top-down Forward+ view. The sea is an FFT ocean vendored from [ManickYoj/godot-ocean-waves-buoyancy](https://github.com/ManickYoj/godot-ocean-waves-buoyancy) (MIT), itself a fork of [2Retr0/GodotOceanWaves](https://github.com/2Retr0/GodotOceanWaves). See [addons/ocean_waves/README.md](addons/ocean_waves/README.md). Sailing stays 2D. The Windows renderer is Vulkan, which is the stable Forward+ path.
