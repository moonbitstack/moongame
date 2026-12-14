---
name: moongame
description: Use when assembling Bevy-style game apps, plugins, fixed-timestep loops, moonecs scene graphs, or hot-reload assets in MoonBit with moongame.
---

# moongame

## Core Workflow

1. Create an application with `@moongame.default_app(fixed_dt~)` or `@moongame.new_app()`.
2. Register custom `@spec.Plugin` implementations via `app.add_plugin(...)`.
3. Spawn hierarchical entities with `app.scene.spawn_node(...)` and load WAV/GLB assets via `app.assets`.
4. Advance simulation, physics, transform propagation, and render hooks with `app.step(dt)`.
