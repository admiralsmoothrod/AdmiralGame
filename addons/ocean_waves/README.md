# Ocean waves

Vendored from [ManickYoj/godot-ocean-waves-buoyancy](https://github.com/ManickYoj/godot-ocean-waves-buoyancy) (MIT), a fork of [2Retr0/GodotOceanWaves](https://github.com/2Retr0/GodotOceanWaves) by Ethan Truong.

The fork adds CPU displacement readback (`get_wave_height`) used for hull buoyancy. Depth tint ideas also draw on krautdev and Lucactus22's forks of the same ocean. Demo scenes, boat models, ImGui, and the debug-draw addon are not included.

Godot 4.8 needed three small fixes before the compute ocean would run: push constants are the shader's exact byte size, each pipeline gets descriptor sets built from its own shader (a write-only image cannot be reused as read-only), and the FFT kernel stays in the workgroup barrier when the map is smaller than 1024. The spectrum texture is RGBA16F to match the shader.

See `LICENSE` in this folder.
