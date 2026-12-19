---
name: moongame
description: "Use when assembling a MoonBit game or simulation with moongame: App/Plugin loops, fixed-step time, SceneGraph hierarchy, 2D physics circles, hot-reload AssetServer, rollback sessions, or the playable PaddleArena slice with its render backends."
---

# moongame

## Install and import

```bash
moon add moonbitstack/moongame
```

```moonbit
test "quick start" {
  let app = @moongame.default_app(fixed_dt=0.02)
  let steps = app.step(0.05)
  assert_eq(steps, 2)
  assert_eq(app.plugins.length(), 4)
}
```

`@moongame.default_app` preloads the core, physics, audio and rollback plugins. Use `@moongame.new_app` for an empty shell and `@moongame/app`'s `AppConfig::resolve` when you want to toggle built-in plugins.

## Add a plugin

```moonbit
struct ScoreLog {
  log : Array[String]
}

impl @spec.Plugin for ScoreLog with fn name(_self) {
  "game.score_log"
}

impl @spec.Plugin for ScoreLog with fn register(self, reg) {
  reg.add_startup(fn() { self.log.push("start") })
  reg.add_fixed_update(fn(_dt) { self.log.push("fixed") })
  reg.add_update(fn(_dt) { self.log.push("update") })
  reg.add_render(fn() { self.log.push("render") })
}

test "plugin hooks fire once per stage" {
  let log : Array[String] = []
  let app = @app.App::new(fixed_dt=0.02)
  assert_true(app.add_plugin({ log, }))
  assert_false(app.add_plugin({ log, }))
  assert_eq(app.step(0.02), 1)
  assert_eq(log, ["start", "fixed", "update", "render"])
}
```

Plugin names are unique: adding the same name twice returns `false` and the second plugin's hooks never register.

## Scenes, assets and physics

```moonbit
test "scene, asset and gravity in one app" {
  let app = @moongame.new_app()
  let root = app.scene.spawn_node("root", 10.0, 5.0)
  let child = app.scene.spawn_node("child", 3.0, -2.0, parent=root)
  let first = app.assets.load_bytes("hero/rabbit.pak", b"sheet-v1")
  let next = app.assets.reload("hero/rabbit.pak", b"sheet-v2").unwrap()
  assert_eq(next.generation, first.generation + 1)
  let body = app.add_circle(0.0, 5.0, 1.0, 0.5)
  ignore(app.step(1.0 / 60.0))
  assert_eq(app.scene.global_position(child), Some((13.0, 3.0)))
  assert_true(app.physics.bodies[body].y < 5.0)
}
```

## Playable slice and backends

```moonbit
test "slice renders four backends" {
  let arena = @slice.PaddleArena::new()
  for f = 1; f <= 120; f = f + 1 {
    let dir = if f % 3 == 0 { 1 } else if f % 5 == 0 { -1 } else { 0 }
    arena.step(dir)
  }
  let snap = arena.snapshot()
  assert_eq(snap.tick, 120)
  assert_eq(snap.lives, 2)
  let svg = arena.render_svg() catch { _ => "" }
  let record = arena.render_record() catch { _ => "" }
  let tty = arena.render_tty() catch { _ => "" }
  let rgba = arena.render_rgba() catch { _ => b"" }
  assert_true(svg != "")
  assert_true(record != "")
  assert_true(tty != "")
  assert_eq(rgba.length(), 160 * 120 * 4)
}
```

`PaddleArena::step` takes only `-1`, `0` or `1`; `snapshot` and `restore` round-trip the exact state, `state_hash` gives a deterministic checksum, and `restart` resets lives, score, bricks and ball after `game_over`.

## Gotchas

- `Time::advance` keeps a remainder in `accumulator`; `App::step` returns the number of fixed steps it executed, which can be zero for tiny deltas or more than one for long frames.
- `AppConfig::resolve` gives flat arguments priority over the input record by default; pass `wins=Base` to let the record keep its value.
- `AssetServer::reload` returns `None` for paths that were never loaded; use `load_bytes`, `load_wav` or `load_glb` first.
- Close `GameSession` and `FramePipeline` through `@moonsync.Closable::close_sync` (or `@moonsync.with_resource`) so their resources flush even on error.
- `PaddleArena` coordinates are integers on a 160 by 120 grid; input dir is clamped, each missed ball costs one of three lives, three misses freeze the round in `game_over`, and `restart` deals a fresh round.
