// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// State of the browser demo: a real `PaddleArena` slice, a real `App` with
/// gravity and colliding circles, an asset slot that hot-reloads, and a
/// two-bone skeletal arm solved by `moonskel`.
struct Demo {
  mut arena : @slice.PaddleArena
  mut app : @app.App
  mut asset : @spec.AssetHandle
  mut frame : Int32
  mut dir : Int32
  mut reloads : Int32
  payload : Bytes
}

///|
fn Demo::new() -> Demo {
  let arena = @slice.PaddleArena::new()
  let app = @app.App::new(fixed_dt=1.0 / 60.0)
  let _ = app.add_circle(-0.5, 20.0, 1.0, 0.6)
  let _ = app.add_circle(0.5, 20.0, 1.0, 0.6)
  let root = app.scene.spawn_node("root", 40.0, 56.0)
  let _ = app.scene.spawn_node("puppet", 12.0, -8.0, parent=root)
  let payload = b"moongame-paper-rabbit-atlas-v1"
  let asset = app.assets.load_bytes("hero/rabbit_atlas.pak", payload)
  { arena, app, asset, frame: 0, dir: 0, reloads: 0, payload, }
}

///|
let demo : Demo = Demo::new()

///|
fn Demo::reset(self : Demo) -> Unit {
  self.arena = @slice.PaddleArena::new()
  self.app = @app.App::new(fixed_dt=1.0 / 60.0)
  let _ = self.app.add_circle(-0.5, 20.0, 1.0, 0.6)
  let _ = self.app.add_circle(0.5, 20.0, 1.0, 0.6)
  let root = self.app.scene.spawn_node("root", 40.0, 56.0)
  let _ = self.app.scene.spawn_node("puppet", 12.0, -8.0, parent=root)
  self.asset = self.app.assets.load_bytes("hero/rabbit_atlas.pak", self.payload)
  self.frame = 0
  self.dir = 0
  self.reloads = 0
}

///|
fn Demo::step(self : Demo, dir : Int32) -> Unit {
  self.dir = dir
  self.frame += 1
  self.arena.step(dir)
  let _ = self.app.step(1.0 / 60.0)
}

///|
/// Reload the atlas and deal a fresh arena round, so the same button that
/// bumps the asset generation also restarts the game after game over.
fn Demo::reload(self : Demo) -> Unit {
  self.arena.restart()
  match self.app.assets.reload("hero/rabbit_atlas.pak", self.payload) {
    Some(handle) => {
      self.asset = handle
      self.reloads += 1
    }
    None => ()
  }
}

///|
fn fmt3(v : Double) -> String {
  ((v * 1000.0).round() / 1000.0).to_string()
}

///|
fn state_json(d : Demo) -> String {
  let snapshot = d.arena.snapshot()
  let bricks_left = snapshot.bricks
    .iter()
    .fold(init=0, fn(acc, alive) { if alive { acc + 1 } else { acc } })
  let body0 = d.app.physics.bodies[0]
  let body1 = d.app.physics.bodies[1]
  let energy = d.app.kinetic_energy_det(workers=4)
  let arm = @moonskel.two_bone_ik_2d(
    20.0,
    18.0,
    20.0 + 5.0 * @math.sin(d.frame.to_double() * 0.09) + 3.0 * d.dir.to_double(),
    4.0 + 4.0 * @math.cos(d.frame.to_double() * 0.13),
  )
  let (elbow, hand) = arm
  let puppet_pos = match d.app.scene.global_position(d.app.scene.entities[1]) {
    Some(pos) => pos
    None => (0.0, 0.0)
  }
  let asset_state = match d.app.assets.state(d.asset) {
    @spec.AssetState::Pending => "Pending"
    @spec.AssetState::Loaded => "Loaded"
    @spec.AssetState::Failed => "Failed"
  }
  let sb = StringBuilder()
  sb.write_string("{\"tick\":")
  sb.write_string(d.arena.tick.to_string())
  sb.write_string(",\"score\":")
  sb.write_string(d.arena.score.to_string())
  sb.write_string(",\"paddle\":")
  sb.write_string(d.arena.paddle_x.to_string())
  sb.write_string(",\"ballX\":")
  sb.write_string(d.arena.ball_x.to_string())
  sb.write_string(",\"ballY\":")
  sb.write_string(d.arena.ball_y.to_string())
  sb.write_string(",\"ballVx\":")
  sb.write_string(d.arena.ball_vx.to_string())
  sb.write_string(",\"ballVy\":")
  sb.write_string(d.arena.ball_vy.to_string())
  sb.write_string(",\"bricks\":")
  sb.write_string(bricks_left.to_string())
  sb.write_string(",\"lives\":")
  sb.write_string(d.arena.lives.to_string())
  sb.write_string(",\"gameOver\":")
  sb.write_string(if d.arena.game_over { "true" } else { "false" })
  sb.write_string(",\"hash\":\"")
  sb.write_string(d.arena.state_hash().to_string())
  sb.write_string("\",\"bodyAX\":")
  sb.write_string(fmt3(body0.x))
  sb.write_string(",\"bodyAY\":")
  sb.write_string(fmt3(body0.y))
  sb.write_string(",\"bodyBX\":")
  sb.write_string(fmt3(body1.x))
  sb.write_string(",\"bodyBY\":")
  sb.write_string(fmt3(body1.y))
  sb.write_string(",\"energy\":")
  sb.write_string(fmt3(energy))
  sb.write_string(",\"elbowX\":")
  sb.write_string(fmt3(elbow.0))
  sb.write_string(",\"elbowY\":")
  sb.write_string(fmt3(elbow.1))
  sb.write_string(",\"handX\":")
  sb.write_string(fmt3(hand.0))
  sb.write_string(",\"handY\":")
  sb.write_string(fmt3(hand.1))
  sb.write_string(",\"puppetX\":")
  sb.write_string(fmt3(puppet_pos.0))
  sb.write_string(",\"puppetY\":")
  sb.write_string(fmt3(puppet_pos.1))
  sb.write_string(",\"assetGen\":")
  sb.write_string(d.asset.generation.to_string())
  sb.write_string(",\"assetState\":\"")
  sb.write_string(asset_state)
  sb.write_string("\",\"reloads\":")
  sb.write_string(d.reloads.to_string())
  sb.write_string(",\"frame\":")
  sb.write_string(d.frame.to_string())
  sb.write_string("}")
  sb.to_string()
}

///|
/// Commands: `init`, `state`, `step:-1`, `step:0`, `step:1`, `reload`,
/// `view:svg`, `view:record`, `view:tty`.
fn demo_command(cmd : String) -> String {
  match cmd {
    "init" | "reset" => {
      demo.reset()
      state_json(demo)
    }
    "state" => state_json(demo)
    "step:-1" => {
      demo.step(-1)
      state_json(demo)
    }
    "step:1" => {
      demo.step(1)
      state_json(demo)
    }
    "step:0" => {
      demo.step(0)
      state_json(demo)
    }
    "reload" => {
      demo.reload()
      state_json(demo)
    }
    "view:svg" => demo.arena.render_svg() catch { _ => "" }
    "view:record" => demo.arena.render_record() catch { _ => "" }
    "view:tty" => demo.arena.render_tty() catch { _ => "" }
    _ => if cmd.has_prefix("game:") { arcade_command(cmd) } else { "" }
  }
}
