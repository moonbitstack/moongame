// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 2D point light with quadratic falloff and optional normal-map response.
#derive(Eq, Debug)
pub(all) struct PointLight2D {
  x : Double
  y : Double
  radius : Double
  intensity : Double
}

///|
/// Evaluate quadratic attenuation at `(px, py)` clamped to `[0.0, intensity]`.
pub fn PointLight2D::sample(
  self : PointLight2D,
  px : Double,
  py : Double,
) -> Double {
  if self.radius <= 0.0 || self.intensity <= 0.0 {
    return 0.0
  }
  let dx = px - self.x
  let dy = py - self.y
  let dist_sq = dx * dx + dy * dy
  let rad_sq = self.radius * self.radius
  if dist_sq >= rad_sq {
    return 0.0
  }
  let falloff = 1.0 - dist_sq / rad_sq
  self.intensity * falloff * falloff
}

///|
/// Evaluate attenuated intensity modulated by a 2D surface normal `(nx, ny)`.
pub fn PointLight2D::sample_normal(
  self : PointLight2D,
  px : Double,
  py : Double,
  nx : Double,
  ny : Double,
) -> Double {
  let base = self.sample(px, py)
  if base <= 0.0 {
    return 0.0
  }
  let lx = self.x - px
  let ly = self.y - py
  let len = (lx * lx + ly * ly).sqrt()
  if len <= 1.0e-9 {
    return base
  }
  let ndotl = (lx * nx + ly * ny) / len
  if ndotl <= 0.0 {
    0.0
  } else {
    base * ndotl
  }
}

///|
/// Line-segment shadow occluder used by 2D point lights.
#derive(Eq, Debug)
pub(all) struct LightOccluder2D {
  ax : Double
  ay : Double
  bx : Double
  by : Double
}

///|
/// Return whether the segment from `(lx, ly)` to `(px, py)` intersects this occluder.
pub fn LightOccluder2D::blocks(
  self : LightOccluder2D,
  lx : Double,
  ly : Double,
  px : Double,
  py : Double,
) -> Bool {
  let r_x = px - lx
  let r_y = py - ly
  let s_x = self.bx - self.ax
  let s_y = self.by - self.ay
  let denom = r_x * s_y - r_y * s_x
  if denom.abs() <= 1.0e-12 {
    return false
  }
  let q_x = self.ax - lx
  let q_y = self.ay - ly
  let t = (q_x * s_y - q_y * s_x) / denom
  let u = (q_x * r_y - q_y * r_x) / denom
  t > 1.0e-6 && t < 1.0 - 1.0e-6 && u >= 0.0 && u <= 1.0
}

///|
/// Scene-wide 2D lighting field aggregating ambient light, point lights, and occluders.
pub struct LightField2D {
  ambient : Double
  lights : Array[PointLight2D]
  occluders : Array[LightOccluder2D]
}

///|
/// Create a 2D light field with the given ambient base intensity.
pub fn LightField2D::new(ambient~ : Double = 0.1) -> LightField2D {
  { ambient, lights: [], occluders: [], }
}

///|
/// Add a point light to the field.
pub fn LightField2D::add_light(
  self : LightField2D,
  light : PointLight2D,
) -> Unit {
  self.lights.push(light)
}

///|
/// Add a segment occluder to cast dynamic shadows.
pub fn LightField2D::add_occluder(
  self : LightField2D,
  occ : LightOccluder2D,
) -> Unit {
  self.occluders.push(occ)
}

///|
/// Evaluate total shadowed illumination at `(px, py)` with optional surface normal.
pub fn LightField2D::sample_point(
  self : LightField2D,
  px : Double,
  py : Double,
  nx~ : Double = 0.0,
  ny~ : Double = 0.0,
) -> Double {
  let mut total = self.ambient
  let has_normal = nx * nx + ny * ny > 1.0e-9
  for light in self.lights {
    let mut blocked = false
    for occ in self.occluders {
      if occ.blocks(light.x, light.y, px, py) {
        blocked = true
        break
      }
    }
    if !blocked {
      let contrib = if has_normal {
        light.sample_normal(px, py, nx, ny)
      } else {
        light.sample(px, py)
      }
      total += contrib
    }
  }
  total
}
