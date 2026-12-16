# AdmiralGame

Top-down naval game about starting in a small ship and building up through combat, salvage, and trade.

The target design is [docs/DESIGN.md](docs/DESIGN.md). What you can play is the bay sandbox: pick one of five starter hulls and a sinking mode in one of four save slots, then fight waves while the wind drifts. Ports and the procedural sea are not in yet. W and S set the sail (or the oars). A and D steer. Space fires.

The picture stays top-down on the GL Compatibility renderer. That is the 2D path, and it runs without Vulkan, which is what a modest machine needs. Forward+ would not draw this scene any better.
