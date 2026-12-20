<div align="center">
  <img src="docs/assets/logo.svg" width="96" height="96" alt="moongame — a papercut gamepad on a paper moon">
  <h1>moongame</h1>
  <p><strong>A layered 2D &amp; 3D game engine assembly for MoonBit.</strong></p>
  <p>
    <a href="https://moonbitstack.github.io/moongame/">Website</a> ·
    <a href="https://moonbitstack.github.io/moongame/guide.html">Guide</a> ·
    <a href="https://moonbitstack.github.io/moongame/api.html">API reference</a> ·
    <a href="https://moonbitstack.github.io/moongame/showcase.html">Live showcase</a> ·
    <a href="https://mooncakes.io/docs/moonbitstack/moongame">mooncakes</a>
  </p>
</div>

## What it is

`moongame` stitches a complete game runtime together from one small `App`. It owns a fixed-step clock, a plugin registry with per-stage hooks, a hierarchical scene graph, a 2D physics world, a path-keyed asset store with hot reload, a rollback session, a deterministic arcade slice, and proof laws for its core invariants.

Eight packages, one dependency for your game:

| Package | What it owns |
|:--|:--|
| `moonbitstack/moongame` | `new_app`, `default_app` — the facade |
| `moonbitstack/moongame/app` | `App`, plugins, fixed-step loop, `AppConfig::resolve`, `GameSession`, `FramePipeline` |
| `moonbitstack/moongame/asset` | `AssetServer` with generation-tracked reload and WAV / GLB validation |
| `moonbitstack/moongame/scene` | `SceneGraph` with hierarchical transform propagation |
| `moonbitstack/moongame/phys` | `add_circle` for dynamic circle bodies |
| `moonbitstack/moongame/spec` | `Stage`, `Time`, `AssetHandle`, `AssetState`, `Transform2D`, `PluginRegistry`, `Plugin` |
| `moonbitstack/moongame/slice` | `PaddleArena` — a deterministic playable slice and its four render backends |
| `moonbitstack/moongame/laws` | Proof laws for fixed-step bounds, stage order, reload generations and plugin counts |

## Install

```bash
moon add moonbitstack/moongame
```

## Quick start

```moonbit
test "first app" {
  let app = @moongame.default_app(fixed_dt=0.02)
  let steps = app.step(0.05)
  assert_eq(steps, 2)
  assert_eq(app.plugins.length(), 4)
  assert_eq(app.time.fixed_steps, 2)
}
```

`default_app` registers the core, physics, audio and rollback plugins. `step(dt)` advances the fixed-step accumulator, integrates physics and fixed-update hooks, runs update hooks, propagates scene transforms, fires render hooks, and returns the number of fixed steps taken.

## At a glance

**Scene hierarchy.** Nodes carry a local offset; one propagation pass sums the chain into cached global positions.

```moonbit
test "scene hierarchy" {
  let scene = @scene.SceneGraph::new()
  let root = scene.spawn_node("root", 10.0, 5.0)
  let child = scene.spawn_node("child", 3.0, -2.0, parent=root)
  let grand = scene.spawn_node("grand", 1.0, 4.0, parent=child)
  scene.propagate_transforms()
  assert_eq(scene.global_position(grand), Some((14.0, 7.0)))
  assert_eq(scene.global_position(child), Some((13.0, 3.0)))
  assert_eq(scene.global_position(root), Some((10.0, 5.0)))
}
```

**Assets with hot reload.** Reloading a path keeps its id and bumps its generation; unknown paths return `None`.

```moonbit
test "asset reload generation" {
  let app = @moongame.new_app()
  let first = app.assets.load_bytes("hero/rabbit.pak", b"sheet-v1")
  let second = app.assets.reload("hero/rabbit.pak", b"sheet-v2").unwrap()
  assert_eq(second.id, first.id)
  assert_eq(second.generation, 2)
  assert_eq(app.assets.reload("hero/none.pak", b"x") is None, true)
}
```

**A playable slice with deterministic rollback.** `PaddleArena` keeps only integer state, so snapshots replay bit-for-bit; one logical frame renders through SVG, Record, TTY and software RGBA8888. A missed ball costs one of three lives, three misses freeze the round in `GAME OVER`, and `restart` deals a fresh board.

```moonbit
test "playable slice" {
  let arena = @slice.PaddleArena::new()
  for f = 1; f <= 120; f = f + 1 {
    let dir = if f % 3 == 0 { 1 } else if f % 5 == 0 { -1 } else { 0 }
    arena.step(dir)
  }
  let snap = arena.snapshot()
  assert_eq(snap.tick, 120)
  assert_eq(snap.lives, 2)
  assert_eq(snap.bricks.length(), 12)
  assert_eq(arena.snapshot(), snap)
  assert_true(arena.state_hash() != 0UL)
}
```

**Plugins.** Implement `@spec.Plugin` with a unique `name()` and a `register(reg)` that adds startup, fixed-update, update and render hooks. Registering the same name twice is refused.

**Sessions and pipelines.** `GameSession::open` runs startup and flushes on close through `@moonsync.Closable`; `FramePipeline` bundles a bounded command queue, an SPSC audio ring, a shared-memory transport and a cancel token.

## Examples

- `src/examples/01-bevy-app` — build an app, spawn a hierarchy, step physics.
- `src/examples/02-arcade-slice` — run `PaddleArena` for 120 frames and render every backend.
- `src/examples/browser` — browser glue that exposes the live demo used on the showcase page.

Run an example with `moon run src/examples/01-bevy-app --target native`.

## Conformance

| Suite | Scope | Command |
| :---: | :--- | :--- |
| Four-target unit tests | `app`, `asset`, `scene`, `phys`, `spec`, `slice` and `laws` | `moon test --target all` |
| Formal laws | Fixed-step bounds, stage ordering, reload generations and plugin counts | `moon prove src/laws` |
| Docs and showcase | API reference, snippet compilation and site checks | `python3 scripts/gen_api.py && python3 scripts/check_snippets.py && python3 scripts/check_site.py` |

## Documentation

- [Guide](https://moonbitstack.github.io/moongame/guide.html) — progressive chapters, each snippet compiled and its output shown.
- [API reference](https://moonbitstack.github.io/moongame/api.html) — every public declaration grouped by package, generated from the interfaces and source comments.
- [Live showcase](https://moonbitstack.github.io/moongame/showcase.html) — drive the compiled engine in your browser.
- `docs/skills/moongame/SKILL.md` — the agent-facing skill that ships with each release.

## License

Apache-2.0. See [LICENSE](LICENSE).
