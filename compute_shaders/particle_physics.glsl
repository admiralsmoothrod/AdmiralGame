#version 450

// Simple compute shader particle physics engine
// Simulates position + velocity with gravity, drag, and bounds.
// Designed for Godot 4 RenderingDevice.

layout(local_size_x = 64) in;

struct Particle {
	vec2 position;
	vec2 velocity;
	float life;
	float max_life;
	vec2 padding;
};

layout(set = 0, binding = 0, std430) restrict buffer ParticleBuffer {
	Particle particles[];
};

layout(push_constant) uniform Params {
	float delta;
	float gravity;
	float drag;
	float bounds;
	uint particle_count;
} params;

void main() {
	uint index = gl_GlobalInvocationID.x;
	if (index >= params.particle_count) return;

	Particle p = particles[index];

	// Skip dead particles
	if (p.life <= 0.0) return;

	// Physics
	p.velocity.y += params.gravity * params.delta;
	p.velocity *= (1.0 - params.drag * params.delta);
	p.position += p.velocity * params.delta;

	// Simple bounds bounce
	if (abs(p.position.x) > params.bounds) {
		p.position.x = sign(p.position.x) * params.bounds;
		p.velocity.x *= -0.6;
	}
	if (p.position.y > params.bounds) {
		p.position.y = params.bounds;
		p.velocity.y *= -0.5;
	}

	// Lifetime
	p.life -= params.delta;
	if (p.life < 0.0) p.life = 0.0;

	particles[index] = p;
}
