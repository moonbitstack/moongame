// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Deterministic snapshot for rollback & cross-target parity checks.
#derive(Eq, Debug)
pub(all) struct ArenaSnapshot {
  tick : Int32
  score : Int32
  paddle_x : Int32
  ball_x : Int32
  ball_y : Int32
  ball_vx : Int32
  ball_vy : Int32
  lives : Int32
  game_over : Bool
  bricks : Array[Bool]
}

///|
/// Lives a fresh round starts with; three missed balls end the round.
let max_lives : Int32 = 3

///|
/// Playable 2D arcade slice (`PaddleArena`) rendering identically across SVG,
/// Record, TTY, and software RGBA8888 backends.
pub struct PaddleArena {
  app : @app.App
  width : Int32
  height : Int32
  cols : Int32
  rows : Int32
  mut tick : Int32
  mut score : Int32
  mut paddle_x : Int32
  paddle_w : Int32
  mut ball_x : Int32
  mut ball_y : Int32
  mut ball_vx : Int32
  mut ball_vy : Int32
  mut lives : Int32
  mut game_over : Bool
  bricks : Array[Bool]
}

///|
/// Create a fresh arena with twelve bricks, a centered paddle, and a ball in play.
pub fn PaddleArena::new(
  config~ : @app.AppConfig = @app.AppConfig::default(),
) -> PaddleArena {
  let cfg = @app.AppConfig::resolve(config~)
  let app = @app.App::from_config(cfg)
  let bricks = Array::make(12, true)
  {
    app,
    width: 160,
    height: 120,
    cols: 20,
    rows: 12,
    tick: 0,
    score: 0,
    paddle_x: 64,
    paddle_w: 32,
    ball_x: 80,
    ball_y: 88,
    ball_vx: 2,
    ball_vy: -2,
    lives: max_lives,
    game_over: false,
    bricks,
  }
}

///|
/// Advance one fixed frame (`input_dir`: -1 left, 0 stay, +1 right).
/// A missed ball costs one of three lives; at zero lives the round ends in a
/// frozen game-over state until `restart` is called.
pub fn PaddleArena::step(self : PaddleArena, input_dir : Int32) -> Unit {
  if self.game_over {
    return
  }
  let _ = self.app.step(self.app.time.fixed_dt)
  self.tick += 1
  if input_dir < 0 {
    self.paddle_x -= 4
  } else if input_dir > 0 {
    self.paddle_x += 4
  }
  if self.paddle_x < 4 {
    self.paddle_x = 4
  } else if self.paddle_x + self.paddle_w > self.width - 4 {
    self.paddle_x = self.width - 4 - self.paddle_w
  }
  self.ball_x += self.ball_vx
  self.ball_y += self.ball_vy
  if self.ball_x <= 4 || self.ball_x >= self.width - 4 {
    self.ball_vx = -self.ball_vx
    self.ball_x += self.ball_vx
  }
  if self.ball_y <= 4 {
    self.ball_vy = -self.ball_vy
    self.ball_y = 4
  }
  // Paddle collision
  if self.ball_vy > 0 &&
    self.ball_y >= self.height - 14 &&
    self.ball_y <= self.height - 8 &&
    self.ball_x >= self.paddle_x &&
    self.ball_x <= self.paddle_x + self.paddle_w {
    self.ball_vy = -self.ball_vy
    self.ball_y = self.height - 15
  }
  // Bottom miss: spend a life, serve again, or end the round at zero.
  if self.ball_y >= self.height - 2 {
    self.lives -= 1
    self.ball_y = self.height / 2
    if self.lives <= 0 {
      self.lives = 0
      self.game_over = true
      self.ball_vx = 0
      self.ball_vy = 0
    } else {
      self.ball_vy = -2
    }
  }
  if !self.game_over {
    // Brick grid (6 cols x 2 rows at y=16..36)
    for row = 0; row < 2; row = row + 1 {
      for col = 0; col < 6; col = col + 1 {
        let idx = row * 6 + col
        if self.bricks[idx] {
          let bx = 10 + col * 24
          let by = 16 + row * 10
          if self.ball_x >= bx &&
            self.ball_x <= bx + 20 &&
            self.ball_y >= by &&
            self.ball_y <= by + 8 {
            self.bricks[idx] = false
            self.ball_vy = -self.ball_vy
            self.score += 10
            break
          }
        }
      }
    }
  }
}

///|
/// Deal a fresh round: three lives, zero score, twelve bricks and the ball
/// served from the centre. Use it after game over or to reset the arena.
pub fn PaddleArena::restart(self : PaddleArena) -> Unit {
  self.tick = 0
  self.score = 0
  self.paddle_x = 64
  self.ball_x = 80
  self.ball_y = 88
  self.ball_vx = 2
  self.ball_vy = -2
  self.lives = max_lives
  self.game_over = false
  for i = 0; i < self.bricks.length(); i = i + 1 {
    self.bricks[i] = true
  }
}

///|
/// Copy the mutable arena state into a detached deterministic snapshot.
pub fn PaddleArena::snapshot(self : PaddleArena) -> ArenaSnapshot {
  {
    tick: self.tick,
    score: self.score,
    paddle_x: self.paddle_x,
    ball_x: self.ball_x,
    ball_y: self.ball_y,
    ball_vx: self.ball_vx,
    ball_vy: self.ball_vy,
    lives: self.lives,
    game_over: self.game_over,
    bricks: self.bricks.copy(),
  }
}

///|
/// Restore the mutable arena state from a snapshot.
pub fn PaddleArena::restore(self : PaddleArena, snap : ArenaSnapshot) -> Unit {
  self.tick = snap.tick
  self.score = snap.score
  self.paddle_x = snap.paddle_x
  self.ball_x = snap.ball_x
  self.ball_y = snap.ball_y
  self.ball_vx = snap.ball_vx
  self.ball_vy = snap.ball_vy
  self.lives = snap.lives
  self.game_over = snap.game_over
  for i = 0; i < self.bricks.length() && i < snap.bricks.length(); i = i + 1 {
    self.bricks[i] = snap.bricks[i]
  }
}

///|
/// Deterministic 64-bit FNV-1a checksum of the arena state.
pub fn PaddleArena::state_hash(self : PaddleArena) -> UInt64 {
  let mut h : UInt64 = 14695981039346656037UL
  let mix = fn(v : Int32) {
    h = h ^ v.to_int64().reinterpret_as_uint64()
    h = h * 1099511628211UL
  }
  mix(self.tick)
  mix(self.score)
  mix(self.paddle_x)
  mix(self.ball_x)
  mix(self.ball_y)
  mix(self.ball_vx)
  mix(self.ball_vy)
  mix(self.lives)
  mix(if self.game_over { 1 } else { 0 })
  for b in self.bricks {
    mix(if b { 1 } else { 0 })
  }
  h
}

///|
/// Build the logical `Frame` that every rendering backend consumes.
pub fn PaddleArena::to_frame(self : PaddleArena) -> @surf_spec.Frame {
  let bg = @moonrgba.Color::rgb(16, 20, 32)
  let brick_col = @moonrgba.Color::rgb(96, 180, 255)
  let paddle_col = @moonrgba.Color::rgb(240, 240, 255)
  let ball_col = @moonrgba.Color::rgb(255, 196, 64)
  let draw : Array[@surf_spec.DrawCmd] = []
  for row = 0; row < 2; row = row + 1 {
    for col = 0; col < 6; col = col + 1 {
      let idx = row * 6 + col
      if self.bricks[idx] {
        let bx = Float::from_int(10 + col * 24)
        let by = Float::from_int(16 + row * 10)
        draw.push(
          Rect(
            rect=@moonmath.Rect::new(
              @moonmath.Vec2::new(bx, by),
              @moonmath.Vec2::new(Float::from_int(20), Float::from_int(8)),
            ),
            radius=1.0,
            fill=Some(Solid(brick_col)),
            stroke=None,
          ),
        )
      }
    }
  }
  draw.push(
    Rect(
      rect=@moonmath.Rect::new(
        @moonmath.Vec2::new(
          Float::from_int(self.paddle_x),
          Float::from_int(self.height - 12),
        ),
        @moonmath.Vec2::new(Float::from_int(self.paddle_w), Float::from_int(6)),
      ),
      radius=2.0,
      fill=Some(Solid(paddle_col)),
      stroke=None,
    ),
  )
  draw.push(
    Circle(
      cx=self.ball_x.to_double(),
      cy=self.ball_y.to_double(),
      r=3.0,
      fill=Some(Solid(ball_col)),
      stroke=None,
    ),
  )
  draw.push(
    TextRun(
      x=6.0,
      y=10.0,
      text="SCORE=\{self.score} LIVES=\{self.lives} T=\{self.tick}",
      size=10.0,
      font="mono",
      color=paddle_col,
      align=Start,
    ),
  )
  if self.game_over {
    draw.push(
      TextRun(
        x=80.0,
        y=64.0,
        text="GAME OVER",
        size=14.0,
        font="mono",
        color=ball_col,
        align=Center,
      ),
    )
  }
  let cells = @surf_spec.CellGrid::new(self.cols, self.rows)
  cells.put_str(0, 0, "SCORE=\{self.score} L\{self.lives}")
  let px_col = self.paddle_x * self.cols / self.width
  let pw_col = if self.paddle_w * self.cols / self.width > 1 {
    self.paddle_w * self.cols / self.width
  } else {
    2
  }
  cells.fill_rect(px_col, self.rows - 1, pw_col, 1, glyph="=")
  let bx_col = self.ball_x * self.cols / self.width
  let by_row = self.ball_y * self.rows / self.height
  cells.put_str(bx_col, by_row, "o")
  let vp = @surf_spec.Viewport::new(
    self.width.to_double(),
    self.height.to_double(),
    cols=self.cols,
    rows=self.rows,
  )
  @surf_spec.Frame::new(
    vp,
    background=bg,
    title="moongame-arcade-slice",
    draw~,
    cells~,
  )
}

///|
/// Render the current arena frame to an SVG document.
pub fn PaddleArena::render_svg(
  self : PaddleArena,
) -> String raise @surf_spec.Refused {
  let vp = @surf_spec.Viewport::new(
    self.width.to_double(),
    self.height.to_double(),
    cols=self.cols,
    rows=self.rows,
  )
  let svg = @surf_svg.SvgBackend::new(vp)
  @surf_spec.Backend::present(svg, self.to_frame())
  svg.output()
}

///|
/// Render the current arena frame to the text record backend.
pub fn PaddleArena::render_record(
  self : PaddleArena,
) -> String raise @surf_spec.Refused {
  let vp = @surf_spec.Viewport::new(
    self.width.to_double(),
    self.height.to_double(),
    cols=self.cols,
    rows=self.rows,
  )
  let rec = @surf_record.RecordBackend::new(vp)
  @surf_spec.Backend::present(rec, self.to_frame())
  rec.last().unwrap()
}

///|
/// Render the current arena frame to an ANSI terminal frame.
pub fn PaddleArena::render_tty(
  self : PaddleArena,
) -> String raise @surf_spec.Refused {
  let vp = @surf_spec.Viewport::new(
    self.width.to_double(),
    self.height.to_double(),
    cols=self.cols,
    rows=self.rows,
  )
  let tty = @surf_tty.TtyBackend::new(vp)
  @surf_spec.Backend::present(tty, self.to_frame())
  tty.last_output()
}

///|
/// Render the current arena frame to a software RGBA8888 pixel buffer.
pub fn PaddleArena::render_rgba(
  self : PaddleArena,
) -> Bytes raise @surf_spec.Refused {
  let vp = @surf_spec.Viewport::new(
    self.width.to_double(),
    self.height.to_double(),
    cols=self.cols,
    rows=self.rows,
  )
  let gfx = @gfx_surf.SoftSurfBackend::new(vp)
  @surf_spec.Backend::present(gfx, self.to_frame())
  Bytes::from_array(gfx.pixels())
}
