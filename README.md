# moongame

Cross-platform 2D/3D game engine assembly layer in MoonBit, built on `moonecs` `App`/`Plugin` architecture and integrating `moonphys`, `moonaudio`, `moongltf`, `moonskel`, `moonpath`, `moonmind`, `moonroll`, `mooni18n`, `moonsurf`, `moonapp`, `moonpane`, `moongfx`, and `moon3d`.

## Packages

- `spec` — `Stage`, `Time` (fixed-timestep accumulator), `AssetHandle`, `PluginRegistry`, and open `Plugin` trait.
- `asset` — `AssetServer` with generation-tracked hot-reload plus `moonaudio` WAV & `moongltf` GLB loaders.
- `scene` — `SceneGraph` built on `moonecs` `ChildOf`/`Children` hierarchical transform propagation.
- `app` — `App` runtime loop and built-in `CorePlugin`, `PhysicsPlugin`, `AudioPlugin`, and `NetRollbackPlugin`.

## Quick Start

```moonbit
test "readme quick start" {
  let app = @moongame.default_app(fixed_dt=0.02)
  let steps = app.step(0.05)
  assert_eq(steps, 2)
  assert_eq(app.plugins.length(), 4)
}
```

## Conformance

- Fixed-timestep game loop, scene hierarchy transforms, and input/asset invariants proved in `src/laws` (`moon prove src/laws`) and checked via `scripts/verify_game_ref.py`.
