# Vulkan Compute Shader Basics
## And how they map to Godot 4 (Admiral Game)

Godot 4’s `RenderingDevice` API is a thin, convenient wrapper around Vulkan. When you write a `.glsl` compute shader and dispatch it from GDScript, you are ultimately running a **Vulkan compute pipeline**.

---

### 1. What is a compute shader?
A compute shader is a program that runs on the GPU **outside** the normal graphics pipeline (no vertices, no fragments). It is used for general-purpose computation:

- Particle physics
- Image processing
- Culling
- Simulations
- Anything that benefits from massive parallelism

In Vulkan you explicitly:
1. Create a **compute pipeline**
2. Bind descriptor sets (buffers, images, etc.)
3. Set push constants
4. **Dispatch** work groups

---

### 2. Work groups and invocations
```glsl
layout(local_size_x = 64) in;   // 64 threads per work group

void main() {
    uint index = gl_GlobalInvocationID.x;  // unique ID for this thread
    // ... do work on particles[index]
}
```

- `local_size_x/y/z` = threads inside one work group
- `gl_WorkGroupID` = which group
- `gl_GlobalInvocationID` = global thread index
- You dispatch with `vkCmdDispatch(groupCountX, groupCountY, groupCountZ)`

In the earlier particle example we used 64 threads per group and dispatched `ceil(particle_count / 64)` groups.

---

### 3. Memory model (the important part)
Compute shaders read/write **buffers** and **images** via descriptors.

| Vulkan concept       | Godot RenderingDevice equivalent      | Typical use                  |
|----------------------|---------------------------------------|------------------------------|
| Storage Buffer       | `storage_buffer_create` + `RDUniform` | Particle data                |
| Uniform Buffer       | Uniform buffer                        | Read-only parameters         |
| Push Constants       | `compute_list_set_push_constant`      | Per-dispatch values (delta)  |
| Storage Image        | Texture as storage                    | Image processing             |
| Descriptor Set       | `uniform_set_create`                  | Binding buffers to shader    |

**Storage buffers** (`std430` layout) are the most common for particle systems.

---

### 4. Minimal Vulkan compute flow (conceptual)
```
1. Create VkShaderModule from SPIR-V
2. Create VkPipelineLayout (descriptor set layouts + push constants)
3. Create VkComputePipeline
4. Allocate & fill VkBuffer (storage buffer)
5. Create VkDescriptorSet and update it with the buffer
6. Each frame:
   - vkCmdBindPipeline (compute)
   - vkCmdBindDescriptorSets
   - vkCmdPushConstants
   - vkCmdDispatch
7. (Optional) Barrier + read results back or use in graphics pipeline
```

Godot’s `RenderingDevice` hides steps 1–5 and most of the synchronization behind simpler calls (`shader_create_from_spirv`, `compute_pipeline_create`, `uniform_set_create`, `compute_list_dispatch`, etc.).

---

### 5. How the previous particle example maps

| Our code                              | Vulkan equivalent                     |
|---------------------------------------|---------------------------------------|
| `particle_physics.glsl`               | Compute shader (compiled to SPIR-V)   |
| `rd.shader_create_from_spirv`         | Create shader module                  |
| `rd.compute_pipeline_create`          | Create compute pipeline               |
| `rd.storage_buffer_create`            | Create + allocate storage buffer      |
| `RDUniform` + `uniform_set_create`    | Descriptor set                        |
| `compute_list_set_push_constant`      | Push constants                        |
| `compute_list_dispatch`               | `vkCmdDispatch`                       |

---

### 6. Important Vulkan/Godot rules for compute
- **Memory layout must match** exactly between GLSL `struct` and the bytes you upload.
- Use `std430` for storage buffers (tighter packing than `std140`).
- Alignment matters (vec2/vec4, float, etc.).
- You must insert **barriers** if you want to read the buffer on the CPU or use it in a graphics shader in the same frame (Godot handles some of this, but not all).
- Compute shaders cannot directly draw; you either:
  - Read data back to CPU, or
  - Bind the same storage buffer in a vertex/fragment shader.

---

### 7. Practical advice for the Admiral Game
- For explosions, trails, wakes, sparks → stick with `GPUParticles2D` + the custom particle shaders we already made. Much simpler.
- Use a compute shader engine only when you need:
  - Particle-particle interaction
  - Very large counts with custom logic
  - Simulation that must be read back or shared with other systems
- Start from the `compute_particle_physics.gd` + `.glsl` example and add one feature at a time (rendering path, better initialization, double buffering, etc.).

---

### 8. Further reading (official)
- Vulkan Spec: Compute Shaders & Dispatch
- Godot docs: RenderingDevice class & Compute shaders
- Khronos GLSL specification (`layout(local_size_x)`, `gl_GlobalInvocationID`, storage buffers)

This is the foundation underneath the compute particle physics example created earlier.
