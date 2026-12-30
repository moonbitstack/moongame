// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 2D camera supporting integer pixel zoom, smooth follow, bounds, and trauma shake.
#derive(Eq, Debug)
pub(all) struct Camera2D {
  mut x : Double
  mut y : Double
  mut zoom : Double
  mut trauma : Double
  mut shake_time : Double
}

///|
/// Create a 2D camera centered at `(x, y)` with optional zoom factor.
pub fn Camera2D::new(
  x~ : Double = 0.0,
  y~ : Double = 0.0,
  zoom~ : Double = 1.0,
) -> Camera2D {
  {
    x,
    y,
    zoom: if zoom > 0.0 {
      zoom
    } else {
      1.0
    },
    trauma: 0.0,
    shake_time: 0.0,
  }
}

///|
/// Snap camera zoom to the nearest positive integer multiple for crisp pixel art.
pub fn Camera2D::snap_integer_zoom(self : Camera2D, raw_zoom : Double) -> Unit {
  let rounded = raw_zoom.round()
  self.zoom = if rounded >= 1.0 { rounded } else { 1.0 }
}

///|
/// Smoothly follow `(target_x, target_y)` with exponential damping and optional deadzone.
pub fn Camera2D::follow(
  self : Camera2D,
  target_x : Double,
  target_y : Double,
  dt : Double,
  damping~ : Double = 8.0,
  deadzone~ : Double = 0.0,
) -> Unit {
  let dx = target_x - self.x
  let dy = target_y - self.y
  let dist = (dx * dx + dy * dy).sqrt()
  if dist <= deadzone || dt <= 0.0 {
    return
  }
  let alpha = 1.0 - @math.exp(-damping * dt)
  self.x += dx * alpha
  self.y += dy * alpha
}

///|
/// Clamp camera center inside the world rectangle `[min_x, max_x] x [min_y, max_y]`.
pub fn Camera2D::clamp_bounds(
  self : Camera2D,
  min_x : Double,
  max_x : Double,
  min_y : Double,
  max_y : Double,
) -> Unit {
  if self.x < min_x {
    self.x = min_x
  } else if self.x > max_x {
    self.x = max_x
  }
  if self.y < min_y {
    self.y = min_y
  } else if self.y > max_y {
    self.y = max_y
  }
}

///|
/// Add camera shake trauma clamped to `[0.0, 1.0]`.
pub fn Camera2D::add_trauma(self : Camera2D, amount : Double) -> Unit {
  let next = self.trauma + amount
  self.trauma = if next > 1.0 { 1.0 } else if next < 0.0 { 0.0 } else { next }
}

///|
/// Decay trauma over `dt` seconds and return deterministic shake offset `(ox, oy)`.
pub fn Camera2D::step_shake(
  self : Camera2D,
  dt : Double,
  max_offset~ : Double = 12.0,
) -> (Double, Double) {
  let next = self.trauma - dt
  self.trauma = if next > 0.0 { next } else { 0.0 }
  self.shake_time += dt
  let power = self.trauma * self.trauma
  let ox = @math.sin(self.shake_time * 37.0) * power * max_offset
  let oy = @math.cos(self.shake_time * 53.0) * power * max_offset
  (ox, oy)
}

///|
/// Single scrolling parallax layer scaled by `(factor_x, factor_y)`.
#derive(Eq, Debug)
pub(all) struct ParallaxLayer {
  name : String
  factor_x : Double
  factor_y : Double
}

///|
/// Multi-layer parallax scroll offset calculator paired with `Camera2D`.
pub struct Parallax2D {
  layers : Array[ParallaxLayer]
}

///|
/// Create an empty parallax stack.
pub fn Parallax2D::new() -> Parallax2D {
  { layers: [], }
}

///|
/// Add a parallax layer with horizontal and vertical scroll factors.
pub fn Parallax2D::add_layer(
  self : Parallax2D,
  name : String,
  factor_x : Double,
  factor_y : Double,
) -> Unit {
  self.layers.push({ name, factor_x, factor_y, })
}

///|
/// Compute scrolled world offsets for every layer relative to `cam`.
pub fn Parallax2D::offsets(
  self : Parallax2D,
  cam : Camera2D,
) -> Array[(String, Double, Double)] {
  let out : Array[(String, Double, Double)] = []
  for layer in self.layers {
    out.push((layer.name, cam.x * layer.factor_x, cam.y * layer.factor_y))
  }
  out
}
