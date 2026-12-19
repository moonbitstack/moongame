// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn i_str(v : Double) -> String {
  ((v * 10.0).round() / 10.0).to_string()
}

///|
fn clamp_d(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
/// Console 02 — Starfold Squadron (origami shooter using `App` + `SceneGraph`).
struct Dart {
  x : Double
  mut y : Double
  mut alive : Bool
}

///|
struct Foe {
  mut x : Double
  mut y : Double
  mut vx : Double
  vy : Double
  r : Double
  kind : Int32
  mut alive : Bool
}

///|
struct Starfold {
  mut app : @app.App
  mut ship_x : Double
  mut ship_y : Double
  mut tick : Int32
  mut score : Int32
  mut lives : Int32
  mut cooldown : Int32
  mut spawn_cd : Int32
  mut seed : Int32
  mut game_over : Bool
  mut flash : Int32
  mut asset : @spec.AssetHandle
  darts : Array[Dart]
  foes : Array[Foe]
  payload : Bytes
}

///|
fn Starfold::new() -> Starfold {
  let app = @app.App::new(fixed_dt=1.0 / 60.0)
  let root = app.scene.spawn_node("ship", 80.0, 100.0)
  let _ = app.scene.spawn_node("pod_l", -11.0, -2.0, parent=root)
  let _ = app.scene.spawn_node("pod_r", 11.0, -2.0, parent=root)
  let payload = b"starfold-origami-wave-v1"
  let asset = app.assets.load_bytes("arcade/starfold.pak", payload)
  {
    app,
    ship_x: 80.0,
    ship_y: 100.0,
    tick: 0,
    score: 0,
    lives: 3,
    cooldown: 0,
    spawn_cd: 16,
    seed: 1337,
    game_over: false,
    flash: 0,
    asset,
    darts: [],
    foes: [],
    payload,
  }
}

///|
fn star_rand(s : Starfold) -> Double {
  s.seed = (s.seed * 1103515245 + 12345) & 0x7fff_ffff
  (s.seed % 1000).to_double() / 1000.0
}

///|
fn Starfold::reset(self : Starfold) -> Unit {
  self.app = @app.App::new(fixed_dt=1.0 / 60.0)
  let root = self.app.scene.spawn_node("ship", 80.0, 100.0)
  let _ = self.app.scene.spawn_node("pod_l", -11.0, -2.0, parent=root)
  let _ = self.app.scene.spawn_node("pod_r", 11.0, -2.0, parent=root)
  self.ship_x = 80.0
  self.ship_y = 100.0
  self.tick = 0
  self.score = 0
  self.lives = 3
  self.cooldown = 0
  self.spawn_cd = 12
  self.game_over = false
  self.flash = 0
  self.darts.clear()
  self.foes.clear()
  match self.app.assets.reload("arcade/starfold.pak", self.payload) {
    Some(h) => self.asset = h
    None => ()
  }
}

///|
fn Starfold::step(self : Starfold, mask : Int32, auto : Bool) -> Unit {
  if self.game_over {
    return
  }
  self.tick += 1
  if self.flash > 0 {
    self.flash -= 1
  }
  let mut left = (mask & 1) != 0
  let mut right = (mask & 2) != 0
  let mut up = (mask & 4) != 0
  let mut down = (mask & 8) != 0
  let mut fire = (mask & 16) != 0
  if auto && mask == 0 {
    let mut best_x = 80.0 + 36.0 * @math.sin(self.tick.to_double() * 0.04)
    let mut best_y = -1.0
    for f in self.foes {
      if f.alive && f.y > best_y && f.y < self.ship_y {
        best_y = f.y
        best_x = f.x
      }
    }
    if best_x < self.ship_x - 3.0 {
      left = true
    } else if best_x > self.ship_x + 3.0 {
      right = true
    }
    up = false
    down = false
    fire = self.tick % 9 == 0
  }
  let spd = 2.15
  if left {
    self.ship_x -= spd
  }
  if right {
    self.ship_x += spd
  }
  if up {
    self.ship_y -= spd * 0.72
  }
  if down {
    self.ship_y += spd * 0.72
  }
  self.ship_x = clamp_d(self.ship_x, 12.0, 148.0)
  self.ship_y = clamp_d(self.ship_y, 56.0, 108.0)
  // Update SceneGraph root and propagate wing-pod world positions.
  self.app.scene.local_pos.set(0, (self.ship_x, self.ship_y))
  self.app.scene.propagate_transforms()
  let _ = self.app.step(1.0 / 60.0)

  if self.cooldown > 0 {
    self.cooldown -= 1
  }
  if fire && self.cooldown == 0 {
    self.cooldown = 8
    let l_pos = match
      self.app.scene.global_position(self.app.scene.entities[1]) {
      Some(p) => p
      None => (self.ship_x - 9.0, self.ship_y - 2.0)
    }
    let r_pos = match
      self.app.scene.global_position(self.app.scene.entities[2]) {
      Some(p) => p
      None => (self.ship_x + 9.0, self.ship_y - 2.0)
    }
    self.darts.push({ x: l_pos.0, y: l_pos.1 - 3.0, alive: true, })
    self.darts.push({ x: r_pos.0, y: r_pos.1 - 3.0, alive: true, })
  }

  self.spawn_cd -= 1
  if self.spawn_cd <= 0 {
    self.spawn_cd = if self.score > 400 { 22 } else { 32 }
    let fx = 16.0 + star_rand(self) * 128.0
    let vx = (star_rand(self) - 0.5) * 0.7
    let kind : Int32 = if star_rand(self) > 0.65 { 1 } else { 0 }
    self.foes.push({
      x: fx,
      y: -8.0,
      vx,
      vy: 0.72 + star_rand(self) * 0.55,
      r: if kind == 1 {
        7.5
      } else {
        6.0
      },
      kind,
      alive: true,
    })
  }

  for d in self.darts {
    if !d.alive {
      continue
    }
    d.y -= 3.6
    if d.y < -6.0 {
      d.alive = false
    }
  }
  for f in self.foes {
    if !f.alive {
      continue
    }
    f.x += f.vx
    f.y += f.vy
    if f.x < 10.0 || f.x > 150.0 {
      f.vx = -f.vx
    }
    for d in self.darts {
      if !d.alive {
        continue
      }
      let dx = d.x - f.x
      let dy = d.y - f.y
      if dx * dx + dy * dy <= (f.r + 3.0) * (f.r + 3.0) {
        d.alive = false
        f.alive = false
        self.score += if f.kind == 1 { 25 } else { 15 }
        break
      }
    }
    if !f.alive {
      continue
    }
    let sx = self.ship_x - f.x
    let sy = self.ship_y - f.y
    if sx * sx + sy * sy <= (f.r + 6.5) * (f.r + 6.5) {
      f.alive = false
      self.lives -= 1
      self.flash = 10
      if self.lives <= 0 {
        self.lives = 0
        self.game_over = true
      }
    } else if f.y > 128.0 {
      f.alive = false
    }
  }
  // Compact dead entities periodically.
  if self.tick % 40 == 0 {
    let nd : Array[Dart] = []
    for d in self.darts {
      if d.alive {
        nd.push(d)
      }
    }
    self.darts.clear()
    for d in nd {
      self.darts.push(d)
    }
    let nf : Array[Foe] = []
    for f in self.foes {
      if f.alive {
        nf.push(f)
      }
    }
    self.foes.clear()
    for f in nf {
      self.foes.push(f)
    }
  }
}

///|
fn Starfold::render_svg(self : Starfold) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 120'>",
  )
  sb.write_string("<rect width='160' height='120' fill='#1c2c38'/>")
  // Paper starfield scrolling slowly.
  for i in 0..<12 {
    let sx = (i * 37 + 11) % 156 + 2
    let sy = (i * 23 + self.tick * (if i % 2 == 0 { 1 } else { 2 })) % 118
    sb.write_string("<rect x='")
    sb.write_string(sx.to_string())
    sb.write_string("' y='")
    sb.write_string(sy.to_string())
    sb.write_string("' width='2' height='2' fill='#e6d5b2' opacity='0.55'/>")
  }
  // Horizon ridge silhouette.
  sb.write_string(
    "<path d='M0 104 L28 92 L58 100 L96 86 L128 98 L160 90 V120 H0 Z' fill='#283d4c'/>",
  )
  // Origami foes.
  for f in self.foes {
    if !f.alive {
      continue
    }
    let col = if f.kind == 1 { "#d77a54" } else { "#e2bf8c" }
    sb.write_string("<polygon points='")
    sb.write_string(i_str(f.x))
    sb.write_string(",")
    sb.write_string(i_str(f.y + f.r))
    sb.write_string(" ")
    sb.write_string(i_str(f.x - f.r))
    sb.write_string(",")
    sb.write_string(i_str(f.y - f.r * 0.6))
    sb.write_string(" ")
    sb.write_string(i_str(f.x))
    sb.write_string(",")
    sb.write_string(i_str(f.y - f.r))
    sb.write_string(" ")
    sb.write_string(i_str(f.x + f.r))
    sb.write_string(",")
    sb.write_string(i_str(f.y - f.r * 0.6))
    sb.write_string("' fill='")
    sb.write_string(col)
    sb.write_string("' stroke='#121f29' stroke-width='1'/>")
  }
  // Paper darts.
  for d in self.darts {
    if !d.alive {
      continue
    }
    sb.write_string("<polygon points='")
    sb.write_string(i_str(d.x))
    sb.write_string(",")
    sb.write_string(i_str(d.y - 4.0))
    sb.write_string(" ")
    sb.write_string(i_str(d.x - 1.8))
    sb.write_string(",")
    sb.write_string(i_str(d.y + 3.0))
    sb.write_string(" ")
    sb.write_string(i_str(d.x + 1.8))
    sb.write_string(",")
    sb.write_string(i_str(d.y + 3.0))
    sb.write_string("' fill='#fbf2de'/>")
  }
  // Paper fighter ship + SceneGraph wing-pods.
  let ship_col = if self.flash > 0 { "#f07a5a" } else { "#f5ebd4" }
  sb.write_string("<polygon points='")
  sb.write_string(i_str(self.ship_x))
  sb.write_string(",")
  sb.write_string(i_str(self.ship_y - 10.0))
  sb.write_string(" ")
  sb.write_string(i_str(self.ship_x - 10.0))
  sb.write_string(",")
  sb.write_string(i_str(self.ship_y + 7.0))
  sb.write_string(" ")
  sb.write_string(i_str(self.ship_x))
  sb.write_string(",")
  sb.write_string(i_str(self.ship_y + 3.0))
  sb.write_string(" ")
  sb.write_string(i_str(self.ship_x + 10.0))
  sb.write_string(",")
  sb.write_string(i_str(self.ship_y + 7.0))
  sb.write_string("' fill='")
  sb.write_string(ship_col)
  sb.write_string("' stroke='#121f29' stroke-width='1.1'/>")
  sb.write_string("<circle cx='")
  sb.write_string(i_str(self.ship_x - 11.0))
  sb.write_string("' cy='")
  sb.write_string(i_str(self.ship_y - 2.0))
  sb.write_string("' r='2.3' fill='#7fb3a7'/>")
  sb.write_string("<circle cx='")
  sb.write_string(i_str(self.ship_x + 11.0))
  sb.write_string("' cy='")
  sb.write_string(i_str(self.ship_y - 2.0))
  sb.write_string("' r='2.3' fill='#7fb3a7'/>")
  sb.write_string("</svg>")
  sb.to_string()
}

///|
fn Starfold::state_json(self : Starfold) -> String {
  "{\"game\":\"starfold\",\"tick\":" +
  self.tick.to_string() +
  ",\"score\":" +
  self.score.to_string() +
  ",\"lives\":" +
  self.lives.to_string() +
  ",\"gameOver\":" +
  (if self.game_over { "true" } else { "false" }) +
  ",\"assetGen\":" +
  self.asset.generation.to_string() +
  ",\"extra\":" +
  self.foes.length().to_string() +
  "}"
}

///|
/// Console 03 — Lantern Hop Runner (endless runner using `App` + fixed physics).
struct LanternObs {
  mut x : Double
  y : Double
  h : Double
  is_coin : Bool
  mut alive : Bool
}

///|
struct RabbitHop {
  mut app : @app.App
  mut py : Double
  mut vy : Double
  mut duck : Bool
  mut on_ground : Bool
  mut tick : Int32
  mut score : Int32
  mut lives : Int32
  mut speed : Double
  mut spawn_cd : Int32
  mut seed : Int32
  mut flash : Int32
  mut game_over : Bool
  mut asset : @spec.AssetHandle
  obs : Array[LanternObs]
  payload : Bytes
}

///|
fn RabbitHop::new() -> RabbitHop {
  let app = @app.App::new(fixed_dt=1.0 / 60.0)
  let payload = b"rabbithop-rooftop-v1"
  let asset = app.assets.load_bytes("arcade/rabbithop.pak", payload)
  {
    app,
    py: 92.0,
    vy: 0.0,
    duck: false,
    on_ground: true,
    tick: 0,
    score: 0,
    lives: 3,
    speed: 1.85,
    spawn_cd: 36,
    seed: 4242,
    flash: 0,
    game_over: false,
    asset,
    obs: [],
    payload,
  }
}

///|
fn hop_rand(r : RabbitHop) -> Double {
  r.seed = (r.seed * 1103515245 + 12345) & 0x7fff_ffff
  (r.seed % 1000).to_double() / 1000.0
}

///|
fn RabbitHop::reset(self : RabbitHop) -> Unit {
  self.app = @app.App::new(fixed_dt=1.0 / 60.0)
  self.py = 92.0
  self.vy = 0.0
  self.duck = false
  self.on_ground = true
  self.tick = 0
  self.score = 0
  self.lives = 3
  self.speed = 1.85
  self.spawn_cd = 32
  self.flash = 0
  self.game_over = false
  self.obs.clear()
  match self.app.assets.reload("arcade/rabbithop.pak", self.payload) {
    Some(h) => self.asset = h
    None => ()
  }
}

///|
fn RabbitHop::step(self : RabbitHop, mask : Int32, auto : Bool) -> Unit {
  if self.game_over {
    return
  }
  self.tick += 1
  if self.flash > 0 {
    self.flash -= 1
  }
  let _ = self.app.step(1.0 / 60.0)
  let mut jump = (mask & 4) != 0 || (mask & 16) != 0
  let duck = (mask & 8) != 0
  if auto && mask == 0 {
    for o in self.obs {
      if o.alive && !o.is_coin && o.x > 26.0 && o.x < 62.0 && o.y > 76.0 {
        jump = true
      }
    }
  }
  self.duck = duck
  if jump && self.on_ground {
    self.vy = -4.65
    self.on_ground = false
  }
  if duck && !self.on_ground {
    self.vy += 0.42
  }
  self.vy += 0.25
  self.py += self.vy
  if self.py >= 92.0 {
    self.py = 92.0
    self.vy = 0.0
    self.on_ground = true
  }
  if self.tick % 240 == 0 && self.speed < 3.4 {
    self.speed += 0.14
  }
  if self.tick % 6 == 0 {
    self.score += 1
  }
  self.spawn_cd -= 1
  if self.spawn_cd <= 0 {
    self.spawn_cd = 42 + (hop_rand(self) * 34.0).to_int()
    let roll = hop_rand(self)
    if roll < 0.34 {
      // Wax seal collectible floating above rooftop.
      self.obs.push({
        x: 170.0,
        y: 66.0 + hop_rand(self) * 14.0,
        h: 9.0,
        is_coin: true,
        alive: true,
      })
    } else if roll < 0.56 {
      // High hanging paper lantern (duck under or jump over).
      self.obs.push({ x: 170.0, y: 74.0, h: 12.0, is_coin: false, alive: true, })
    } else {
      // Ground lantern block.
      self.obs.push({
        x: 170.0,
        y: 92.0,
        h: 13.0 + hop_rand(self) * 8.0,
        is_coin: false,
        alive: true,
      })
    }
  }
  let rx = 34.0
  let rh = if self.duck { 9.0 } else { 15.0 }
  let rtop = self.py - rh
  for o in self.obs {
    if !o.alive {
      continue
    }
    o.x -= self.speed
    if o.x < -16.0 {
      o.alive = false
      continue
    }
    let ox_hit = (o.x - rx).abs() < 8.0
    if o.is_coin {
      if ox_hit && (o.y - (rtop + rh * 0.5)).abs() < 12.0 {
        o.alive = false
        self.score += 20
      }
    } else {
      let otop = o.y - o.h
      let ov_y = self.py > otop + 2.0 && rtop < o.y - 2.0
      if ox_hit && ov_y {
        o.alive = false
        self.lives -= 1
        self.flash = 12
        if self.lives <= 0 {
          self.lives = 0
          self.game_over = true
        }
      }
    }
  }
  if self.tick % 60 == 0 {
    let keep : Array[LanternObs] = []
    for o in self.obs {
      if o.alive {
        keep.push(o)
      }
    }
    self.obs.clear()
    for o in keep {
      self.obs.push(o)
    }
  }
}

///|
fn RabbitHop::render_svg(self : RabbitHop) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 120'>",
  )
  sb.write_string("<rect width='160' height='120' fill='#f3e7ce'/>")
  // Warm moon disc.
  sb.write_string("<circle cx='122' cy='30' r='16' fill='#e4c493'/>")
  // Distant ink hills scrolling slowly.
  let hill_off = -((self.tick.to_double() * 0.35).to_int() % 80)
  sb.write_string("<path d='M")
  sb.write_string(hill_off.to_string())
  sb.write_string(
    " 92 Q20 68 40 92 T120 92 T200 92 T280 92 V120 H-80 Z' fill='#8ca4b0' opacity='0.55'/>",
  )
  // Corrugated ground strip.
  sb.write_string("<rect x='0' y='92' width='160' height='28' fill='#4a3b30'/>")
  sb.write_string(
    "<line x1='0' y1='92' x2='160' y2='92' stroke='#2b2018' stroke-width='2'/>",
  )
  let dash_off = -((self.tick.to_double() * self.speed).to_int() % 18)
  for i in 0..<11 {
    let tx = dash_off + i * 18
    sb.write_string("<rect x='")
    sb.write_string(tx.to_string())
    sb.write_string("' y='98' width='8' height='3' fill='#6c5545'/>")
  }
  // Obstacles & wax seals.
  for o in self.obs {
    if !o.alive {
      continue
    }
    if o.is_coin {
      sb.write_string("<circle cx='")
      sb.write_string(i_str(o.x))
      sb.write_string("' cy='")
      sb.write_string(i_str(o.y))
      sb.write_string(
        "' r='4.8' fill='#c9894b' stroke='#6d4220' stroke-width='1.1'/>",
      )
    } else {
      sb.write_string("<rect x='")
      sb.write_string(i_str(o.x - 5.5))
      sb.write_string("' y='")
      sb.write_string(i_str(o.y - o.h))
      sb.write_string("' width='11' height='")
      sb.write_string(i_str(o.h))
      sb.write_string(
        "' rx='3' fill='#b95c44' stroke='#2b2018' stroke-width='1.1'/>",
      )
      sb.write_string("<rect x='")
      sb.write_string(i_str(o.x - 3.5))
      sb.write_string("' y='")
      sb.write_string(i_str(o.y - o.h + 3.0))
      sb.write_string("' width='7' height='4' fill='#f6d9a8'/>")
    }
  }
  // Papercut rabbit hero.
  let rx = 34.0
  let body_col = if self.flash > 0 { "#d96348" } else { "#fbf6ec" }
  let body_h = if self.duck { 8.0 } else { 13.0 }
  sb.write_string("<ellipse cx='")
  sb.write_string(i_str(rx))
  sb.write_string("' cy='")
  sb.write_string(i_str(self.py - body_h * 0.5))
  sb.write_string("' rx='7' ry='")
  sb.write_string(i_str(body_h * 0.5))
  sb.write_string("' fill='")
  sb.write_string(body_col)
  sb.write_string("' stroke='#2b2018' stroke-width='1.2'/>")
  // Ears tilt back when ducking.
  let ear_dx = if self.duck { -5.0 } else { -1.5 }
  let ear_dy = if self.duck { -6.0 } else { -13.0 }
  sb.write_string("<line x1='")
  sb.write_string(i_str(rx - 1.0))
  sb.write_string("' y1='")
  sb.write_string(i_str(self.py - body_h))
  sb.write_string("' x2='")
  sb.write_string(i_str(rx + ear_dx))
  sb.write_string("' y2='")
  sb.write_string(i_str(self.py - body_h + ear_dy + 4.0))
  sb.write_string(
    "' stroke='#2b2018' stroke-width='3' stroke-linecap='round'/>",
  )
  sb.write_string("<line x1='")
  sb.write_string(i_str(rx + 2.5))
  sb.write_string("' y1='")
  sb.write_string(i_str(self.py - body_h))
  sb.write_string("' x2='")
  sb.write_string(i_str(rx + ear_dx + 3.0))
  sb.write_string("' y2='")
  sb.write_string(i_str(self.py - body_h + ear_dy + 5.0))
  sb.write_string(
    "' stroke='#2b2018' stroke-width='3' stroke-linecap='round'/>",
  )
  sb.write_string("<circle cx='")
  sb.write_string(i_str(rx + 3.5))
  sb.write_string("' cy='")
  sb.write_string(i_str(self.py - body_h * 0.6))
  sb.write_string("' r='1.3' fill='#2b2018'/>")
  sb.write_string("</svg>")
  sb.to_string()
}

///|
fn RabbitHop::state_json(self : RabbitHop) -> String {
  "{\"game\":\"rabbithop\",\"tick\":" +
  self.tick.to_string() +
  ",\"score\":" +
  self.score.to_string() +
  ",\"lives\":" +
  self.lives.to_string() +
  ",\"gameOver\":" +
  (if self.game_over { "true" } else { "false" }) +
  ",\"assetGen\":" +
  self.asset.generation.to_string() +
  ",\"extra\":" +
  self.obs.length().to_string() +
  "}"
}

///|
/// Console 04 — Marionette Star Catcher (two-bone IK arm from `moonskel`).
struct FallingToken {
  x : Double
  mut y : Double
  vy : Double
  bad : Bool
  mut alive : Bool
}

///|
struct Marionette {
  mut app : @app.App
  mut tx : Double
  mut ty : Double
  mut tick : Int32
  mut score : Int32
  mut lives : Int32
  mut spawn_cd : Int32
  mut seed : Int32
  mut flash : Int32
  mut game_over : Bool
  mut asset : @spec.AssetHandle
  tokens : Array[FallingToken]
  payload : Bytes
}

///|
fn Marionette::new() -> Marionette {
  let app = @app.App::new(fixed_dt=1.0 / 60.0)
  let payload = b"marionette-ik-v1"
  let asset = app.assets.load_bytes("arcade/marionette.pak", payload)
  {
    app,
    tx: 108.0,
    ty: 56.0,
    tick: 0,
    score: 0,
    lives: 3,
    spawn_cd: 20,
    seed: 9091,
    flash: 0,
    game_over: false,
    asset,
    tokens: [],
    payload,
  }
}

///|
fn mar_rand(m : Marionette) -> Double {
  m.seed = (m.seed * 1103515245 + 12345) & 0x7fff_ffff
  (m.seed % 1000).to_double() / 1000.0
}

///|
fn Marionette::reset(self : Marionette) -> Unit {
  self.app = @app.App::new(fixed_dt=1.0 / 60.0)
  self.tx = 108.0
  self.ty = 56.0
  self.tick = 0
  self.score = 0
  self.lives = 3
  self.spawn_cd = 18
  self.flash = 0
  self.game_over = false
  self.tokens.clear()
  match self.app.assets.reload("arcade/marionette.pak", self.payload) {
    Some(h) => self.asset = h
    None => ()
  }
}

///|
fn Marionette::step(self : Marionette, mask : Int32, auto : Bool) -> Unit {
  if self.game_over {
    return
  }
  self.tick += 1
  if self.flash > 0 {
    self.flash -= 1
  }
  let _ = self.app.step(1.0 / 60.0)
  let spd = if (mask & 16) != 0 { 3.3 } else { 2.1 }
  let mut mx = 0.0
  let mut my = 0.0
  if (mask & 1) != 0 {
    mx -= 1.0
  }
  if (mask & 2) != 0 {
    mx += 1.0
  }
  if (mask & 4) != 0 {
    my -= 1.0
  }
  if (mask & 8) != 0 {
    my += 1.0
  }
  if auto && mask == 0 {
    let mut best_x = 96.0 + 28.0 * @math.sin(self.tick.to_double() * 0.05)
    let mut best_y = 60.0
    let mut best_d = 9999.0
    for t in self.tokens {
      if t.alive && !t.bad && t.y > 10.0 && t.y < 105.0 {
        let d = (t.x - self.tx).abs() + (t.y - self.ty).abs()
        if d < best_d {
          best_d = d
          best_x = t.x
          best_y = t.y
        }
      }
    }
    if best_x < self.tx - 2.0 {
      mx = -1.0
    } else if best_x > self.tx + 2.0 {
      mx = 1.0
    }
    if best_y < self.ty - 2.0 {
      my = -1.0
    } else if best_y > self.ty + 2.0 {
      my = 1.0
    }
  }
  self.tx = clamp_d(self.tx + mx * spd, 46.0, 146.0)
  self.ty = clamp_d(self.ty + my * spd, 18.0, 102.0)

  // Solve two-bone IK arm anchored at shoulder (42, 68).
  let sx = 42.0
  let sy = 68.0
  let (_, hand_rel) = @moonskel.two_bone_ik_2d(
    42.0,
    38.0,
    self.tx - sx,
    self.ty - sy,
  )
  let hx = sx + hand_rel.0
  let hy = sy + hand_rel.1

  self.spawn_cd -= 1
  if self.spawn_cd <= 0 {
    self.spawn_cd = 26 + (mar_rand(self) * 18.0).to_int()
    self.tokens.push({
      x: 56.0 + mar_rand(self) * 90.0,
      y: -6.0,
      vy: 0.72 + mar_rand(self) * 0.55,
      bad: mar_rand(self) < 0.28,
      alive: true,
    })
  }

  for t in self.tokens {
    if !t.alive {
      continue
    }
    t.y += t.vy
    let dx = t.x - hx
    let dy = t.y - hy
    if dx * dx + dy * dy <= 10.5 * 10.5 {
      t.alive = false
      if t.bad {
        self.lives -= 1
        self.flash = 12
        if self.lives <= 0 {
          self.lives = 0
          self.game_over = true
        }
      } else {
        self.score += 20
      }
    } else if t.y > 126.0 {
      t.alive = false
    }
  }
  if self.tick % 60 == 0 {
    let keep : Array[FallingToken] = []
    for t in self.tokens {
      if t.alive {
        keep.push(t)
      }
    }
    self.tokens.clear()
    for t in keep {
      self.tokens.push(t)
    }
  }
}

///|
fn Marionette::render_svg(self : Marionette) -> String {
  let sx = 42.0
  let sy = 68.0
  let (elbow_rel, hand_rel) = @moonskel.two_bone_ik_2d(
    42.0,
    38.0,
    self.tx - sx,
    self.ty - sy,
  )
  let ex = sx + elbow_rel.0
  let ey = sy + elbow_rel.1
  let hx = sx + hand_rel.0
  let hy = sy + hand_rel.1
  let sb = StringBuilder()
  sb.write_string(
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 160 120'>",
  )
  sb.write_string("<rect width='160' height='120' fill='#2f3b44'/>")
  // Subtle stage curtain arcs.
  sb.write_string("<path d='M0 0 H160 V14 Q80 28 0 14 Z' fill='#4e332a'/>")
  sb.write_string(
    "<circle cx='42' cy='68' r='78' fill='none' stroke='#f2e1c2' stroke-width='0.6' stroke-dasharray='3 4' opacity='0.28'/>",
  )
  // Falling tokens.
  for t in self.tokens {
    if !t.alive {
      continue
    }
    if t.bad {
      sb.write_string("<circle cx='")
      sb.write_string(i_str(t.x))
      sb.write_string("' cy='")
      sb.write_string(i_str(t.y))
      sb.write_string(
        "' r='5' fill='#151b1f' stroke='#d46d51' stroke-width='1.2'/>",
      )
    } else {
      sb.write_string("<polygon points='")
      sb.write_string(i_str(t.x))
      sb.write_string(",")
      sb.write_string(i_str(t.y - 5.5))
      sb.write_string(" ")
      sb.write_string(i_str(t.x + 5.0))
      sb.write_string(",")
      sb.write_string(i_str(t.y))
      sb.write_string(" ")
      sb.write_string(i_str(t.x))
      sb.write_string(",")
      sb.write_string(i_str(t.y + 5.5))
      sb.write_string(" ")
      sb.write_string(i_str(t.x - 5.0))
      sb.write_string(",")
      sb.write_string(i_str(t.y))
      sb.write_string("' fill='#e9c687' stroke='#4e3820' stroke-width='1'/>")
    }
  }
  // Rabbit torso anchored left.
  let body_col = if self.flash > 0 { "#d96348" } else { "#f4ead5" }
  sb.write_string("<rect x='14' y='56' width='30' height='46' rx='8' fill='")
  sb.write_string(body_col)
  sb.write_string("' stroke='#1f1914' stroke-width='1.3'/>")
  sb.write_string("<circle cx='28' cy='46' r='11' fill='")
  sb.write_string(body_col)
  sb.write_string("' stroke='#1f1914' stroke-width='1.3'/>")
  sb.write_string("<ellipse cx='24' cy='28' rx='3.2' ry='10' fill='")
  sb.write_string(body_col)
  sb.write_string("' stroke='#1f1914' stroke-width='1.1'/>")
  sb.write_string("<ellipse cx='32' cy='29' rx='3.2' ry='9.5' fill='")
  sb.write_string(body_col)
  sb.write_string("' stroke='#1f1914' stroke-width='1.1'/>")
  // Two-bone articulated paper arm + brass brads.
  sb.write_string("<line x1='")
  sb.write_string(i_str(sx))
  sb.write_string("' y1='")
  sb.write_string(i_str(sy))
  sb.write_string("' x2='")
  sb.write_string(i_str(ex))
  sb.write_string("' y2='")
  sb.write_string(i_str(ey))
  sb.write_string(
    "' stroke='#d9c3a0' stroke-width='7' stroke-linecap='round'/>",
  )
  sb.write_string("<line x1='")
  sb.write_string(i_str(ex))
  sb.write_string("' y1='")
  sb.write_string(i_str(ey))
  sb.write_string("' x2='")
  sb.write_string(i_str(hx))
  sb.write_string("' y2='")
  sb.write_string(i_str(hy))
  sb.write_string(
    "' stroke='#f4ead5' stroke-width='5.6' stroke-linecap='round'/>",
  )
  sb.write_string("<circle cx='")
  sb.write_string(i_str(sx))
  sb.write_string("' cy='")
  sb.write_string(i_str(sy))
  sb.write_string("' r='4' fill='#c89152' stroke='#3d2614' stroke-width='1'/>")
  sb.write_string("<circle cx='")
  sb.write_string(i_str(ex))
  sb.write_string("' cy='")
  sb.write_string(i_str(ey))
  sb.write_string(
    "' r='3.5' fill='#c89152' stroke='#3d2614' stroke-width='1'/>",
  )
  sb.write_string("<circle cx='")
  sb.write_string(i_str(hx))
  sb.write_string("' cy='")
  sb.write_string(i_str(hy))
  sb.write_string(
    "' r='5' fill='#7fb3a7' stroke='#1b2e33' stroke-width='1.1'/>",
  )
  // Target reticle.
  sb.write_string("<circle cx='")
  sb.write_string(i_str(self.tx))
  sb.write_string("' cy='")
  sb.write_string(i_str(self.ty))
  sb.write_string(
    "' r='3' fill='none' stroke='#f2e1c2' stroke-width='1' opacity='0.65'/>",
  )
  sb.write_string("</svg>")
  sb.to_string()
}

///|
fn Marionette::state_json(self : Marionette) -> String {
  "{\"game\":\"marionette\",\"tick\":" +
  self.tick.to_string() +
  ",\"score\":" +
  self.score.to_string() +
  ",\"lives\":" +
  self.lives.to_string() +
  ",\"gameOver\":" +
  (if self.game_over { "true" } else { "false" }) +
  ",\"assetGen\":" +
  self.asset.generation.to_string() +
  ",\"extra\":" +
  self.tokens.length().to_string() +
  "}"
}

///|
struct BrickConsole {
  arena : @slice.PaddleArena
  app : @app.App
  mut asset : @spec.AssetHandle
  payload : Bytes
}

///|
fn BrickConsole::new() -> BrickConsole {
  let arena = @slice.PaddleArena::new()
  let app = @app.App::new(fixed_dt=1.0 / 60.0)
  let payload = b"arcade-brick-v1"
  let asset = app.assets.load_bytes("arcade/brick.pak", payload)
  { arena, app, asset, payload, }
}

///|
fn BrickConsole::reset(self : BrickConsole) -> Unit {
  self.arena.restart()
  match self.app.assets.reload("arcade/brick.pak", self.payload) {
    Some(h) => self.asset = h
    None => ()
  }
}

///|
fn BrickConsole::step(self : BrickConsole, mask : Int32, auto : Bool) -> Unit {
  if self.arena.game_over {
    return
  }
  let mut dir : Int32 = 0
  if (mask & 1) != 0 {
    dir = -1
  } else if (mask & 2) != 0 {
    dir = 1
  } else if auto && mask == 0 {
    let center = self.arena.paddle_x + 16
    if self.arena.ball_x > center + 2 {
      dir = 1
    } else if self.arena.ball_x < center - 2 {
      dir = -1
    }
  }
  self.arena.step(dir)
  let _ = self.app.step(1.0 / 60.0)
}

///|
fn BrickConsole::state_json(self : BrickConsole) -> String {
  let snap = self.arena.snapshot()
  let bricks_left = snap.bricks
    .iter()
    .fold(init=0, fn(acc, alive) { if alive { acc + 1 } else { acc } })
  "{\"game\":\"brick\",\"tick\":" +
  self.arena.tick.to_string() +
  ",\"score\":" +
  self.arena.score.to_string() +
  ",\"lives\":" +
  self.arena.lives.to_string() +
  ",\"bricks\":" +
  bricks_left.to_string() +
  ",\"gameOver\":" +
  (if self.arena.game_over { "true" } else { "false" }) +
  ",\"assetGen\":" +
  self.asset.generation.to_string() +
  "}"
}

///|
let brick_game : BrickConsole = BrickConsole::new()

///|
let starfold_game : Starfold = Starfold::new()

///|
let rabbithop_game : RabbitHop = RabbitHop::new()

///|
let marionette_game : Marionette = Marionette::new()

///|
fn parse_mask_i(s : String) -> Int32 {
  let mut v = 0
  for i in 0..<s.length() {
    let c = s[i].to_int()
    if c >= 48 && c <= 57 {
      v = v * 10 + (c - 48)
    } else {
      break
    }
  }
  v
}

///|
fn arcade_command(cmd : String) -> String {
  let parts = cmd.split(":").to_array()
  if parts.length() < 3 {
    return ""
  }
  let which = parts[1].to_owned()
  let op = parts[2].to_owned()
  let arg = if parts.length() >= 4 { parts[3].to_owned() } else { "0" }
  let mask = parse_mask_i(arg)
  match which {
    "brick" =>
      match op {
        "init" | "reset" | "reload" => {
          brick_game.reset()
          brick_game.state_json()
        }
        "state" => brick_game.state_json()
        "auto" => {
          brick_game.step(0, true)
          brick_game.state_json()
        }
        "step" => {
          brick_game.step(mask, false)
          brick_game.state_json()
        }
        "svg" => brick_game.arena.render_svg() catch { _ => "" }
        _ => ""
      }
    "starfold" =>
      match op {
        "init" | "reset" | "reload" => {
          starfold_game.reset()
          starfold_game.state_json()
        }
        "state" => starfold_game.state_json()
        "auto" => {
          starfold_game.step(0, true)
          starfold_game.state_json()
        }
        "step" => {
          starfold_game.step(mask, false)
          starfold_game.state_json()
        }
        "svg" => starfold_game.render_svg()
        _ => ""
      }
    "rabbithop" =>
      match op {
        "init" | "reset" | "reload" => {
          rabbithop_game.reset()
          rabbithop_game.state_json()
        }
        "state" => rabbithop_game.state_json()
        "auto" => {
          rabbithop_game.step(0, true)
          rabbithop_game.state_json()
        }
        "step" => {
          rabbithop_game.step(mask, false)
          rabbithop_game.state_json()
        }
        "svg" => rabbithop_game.render_svg()
        _ => ""
      }
    "marionette" =>
      match op {
        "init" | "reset" | "reload" => {
          marionette_game.reset()
          marionette_game.state_json()
        }
        "state" => marionette_game.state_json()
        "auto" => {
          marionette_game.step(0, true)
          marionette_game.state_json()
        }
        "step" => {
          marionette_game.step(mask, false)
          marionette_game.state_json()
        }
        "svg" => marionette_game.render_svg()
        _ => ""
      }
    _ => ""
  }
}
