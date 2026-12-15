#version 450

// Annotated minimal Vulkan-style compute shader
// (Godot-compatible GLSL)

layout(local_size_x = 64) in;  // 64 invocations per work group

// Storage buffer (maps to Vulkan SSBO)
struct Particle {
	vec2 position;   // offset 0
	vec2 velocity;   // offset 8
	float life;      // offset 16
	float max_life;  // offset 20
	vec2 _pad;       // offset 24 (padding to 32 bytes)
};

layout(set = 0, binding = 0, std430) restrict buffer Particles {
	Particle data[];
};

// Push constants (small, fast per-dispatch data)
layout(push_constant) uniform PushConstants {
	float delta_time;
	float gravity;
	uint count;
} pc;

void main() {
	// Global invocation ID = workGroupID * localSize + localInvocationID
	uint id = gl_GlobalInvocationID.x;
	if (id >= pc.count) return;

	Particle p = data[id];

	// Example physics step
	p.velocity.y += pc.gravity * pc.delta_time;
	p.position += p.velocity * pc.delta_time;
	p.life -= pc.delta_time;

	data[id] = p;
}
