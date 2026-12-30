// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Renderable 2D sprite descriptor queued into `SpriteBatch`.
#derive(Eq, Debug)
pub(all) struct Sprite {
  texture_id : Int32
  x : Double
  y : Double
  w : Double
  h : Double
  z_order : Int32
  u0 : Double
  v0 : Double
  u1 : Double
  v1 : Double
}

///|
/// Draw batch produced when sprites sharing a texture and layer are merged.
#derive(Eq, Debug)
pub(all) struct DrawBatch {
  texture_id : Int32
  z_order : Int32
  count : Int32
}

///|
/// Z-sorted auto-batcher merging consecutive sprites sharing a texture id.
pub struct SpriteBatch {
  sprites : Array[Sprite]
}

///|
/// Create an empty sprite batcher.
pub fn SpriteBatch::new() -> SpriteBatch {
  { sprites: [], }
}

///|
/// Queue a sprite for sorting and batching.
pub fn SpriteBatch::push(self : SpriteBatch, sprite : Sprite) -> Unit {
  self.sprites.push(sprite)
}

///|
/// Clear all queued sprites while retaining capacity.
pub fn SpriteBatch::clear(self : SpriteBatch) -> Unit {
  self.sprites.clear()
}

///|
/// Sort by `(z_order, texture_id)` and merge matching neighbors into draw batches.
pub fn SpriteBatch::flush(self : SpriteBatch) -> Array[DrawBatch] {
  if self.sprites.length() == 0 {
    return []
  }
  self.sprites.sort_by(fn(a, b) {
    if a.z_order != b.z_order {
      a.z_order.compare(b.z_order)
    } else {
      a.texture_id.compare(b.texture_id)
    }
  })
  let batches : Array[DrawBatch] = []
  let mut cur_tex = self.sprites[0].texture_id
  let mut cur_z = self.sprites[0].z_order
  let mut cur_n = 1
  for i = 1; i < self.sprites.length(); i = i + 1 {
    let s = self.sprites[i]
    if s.texture_id == cur_tex && s.z_order == cur_z {
      cur_n += 1
    } else {
      batches.push({ texture_id: cur_tex, z_order: cur_z, count: cur_n, })
      cur_tex = s.texture_id
      cur_z = s.z_order
      cur_n = 1
    }
  }
  batches.push({ texture_id: cur_tex, z_order: cur_z, count: cur_n, })
  batches
}

///|
/// Uniform grid texture atlas mapping frame indices to UV rectangles.
#derive(Eq, Debug)
pub(all) struct TextureAtlas {
  texture_id : Int32
  cols : Int32
  rows : Int32
}

///|
/// Compute normalized `(u0, v0, u1, v1)` UVs for the given frame index.
pub fn TextureAtlas::uv_rect(
  self : TextureAtlas,
  index : Int32,
) -> (Double, Double, Double, Double) {
  let safe_cols = if self.cols > 0 { self.cols } else { 1 }
  let safe_rows = if self.rows > 0 { self.rows } else { 1 }
  let total = safe_cols * safe_rows
  let idx = if index < 0 { 0 } else { index % total }
  let col = idx % safe_cols
  let row = idx / safe_cols
  let du = 1.0 / safe_cols.to_double()
  let dv = 1.0 / safe_rows.to_double()
  (
    col.to_double() * du,
    row.to_double() * dv,
    (col + 1).to_double() * du,
    (row + 1).to_double() * dv,
  )
}

///|
/// Scalable nine-slice panel preserving corner insets.
#derive(Eq, Debug)
pub(all) struct NineSlice {
  texture_id : Int32
  left : Double
  right : Double
  top : Double
  bottom : Double
}

///|
/// Compute the inner stretch region `(x, y, w, h)` for a target panel size.
pub fn NineSlice::center_rect(
  self : NineSlice,
  width : Double,
  height : Double,
) -> (Double, Double, Double, Double) {
  let inner_w = width - self.left - self.right
  let inner_h = height - self.top - self.bottom
  (
    self.left,
    self.top,
    if inner_w > 0.0 {
      inner_w
    } else {
      0.0
    },
    if inner_h > 0.0 {
      inner_h
    } else {
      0.0
    },
  )
}

///|
/// Tile grid layer supporting solid collision extraction.
pub struct Tilemap {
  width : Int32
  height : Int32
  tile_size : Double
  tiles : Array[Int32]
}

///|
/// Create an empty tilemap filled with zero (empty) tile ids.
pub fn Tilemap::new(
  width : Int32,
  height : Int32,
  tile_size~ : Double = 16.0,
) -> Tilemap {
  let w = if width > 0 { width } else { 1 }
  let h = if height > 0 { height } else { 1 }
  { width: w, height: h, tile_size, tiles: Array::make(w * h, 0), }
}

///|
/// Set the tile id at `(x, y)` if inside bounds.
pub fn Tilemap::set_tile(
  self : Tilemap,
  x : Int32,
  y : Int32,
  tile_id : Int32,
) -> Unit {
  if x >= 0 && x < self.width && y >= 0 && y < self.height {
    self.tiles[y * self.width + x] = tile_id
  }
}

///|
/// Read the tile id at `(x, y)`, returning zero when out of bounds.
pub fn Tilemap::get_tile(self : Tilemap, x : Int32, y : Int32) -> Int32 {
  if x >= 0 && x < self.width && y >= 0 && y < self.height {
    self.tiles[y * self.width + x]
  } else {
    0
  }
}

///|
/// Extract merged horizontal solid collision spans `(x, y, w, h)` in world space.
pub fn Tilemap::solid_rects(
  self : Tilemap,
) -> Array[(Double, Double, Double, Double)] {
  let rects : Array[(Double, Double, Double, Double)] = []
  for y = 0; y < self.height; y = y + 1 {
    let mut run_start = -1
    for x = 0; x <= self.width; x = x + 1 {
      let solid = x < self.width && self.get_tile(x, y) != 0
      if solid && run_start < 0 {
        run_start = x
      } else if !solid && run_start >= 0 {
        let rx = run_start.to_double() * self.tile_size
        let ry = y.to_double() * self.tile_size
        let rw = (x - run_start).to_double() * self.tile_size
        rects.push((rx, ry, rw, self.tile_size))
        run_start = -1
      }
    }
  }
  rects
}

///|
/// 2D point light source with quadratic attenuation.
#derive(Eq, Debug)
pub(all) struct PointLight2D {
  x : Double
  y : Double
  radius : Double
  intensity : Double
}

///|
/// Evaluate attenuated light factor at `(px, py)` clamped to `[0.0, intensity]`.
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
/// 2D camera with integer-zoom support and trauma-based screen shake.
#derive(Eq, Debug)
pub(all) struct Camera2D {
  mut x : Double
  mut y : Double
  zoom : Double
  mut trauma : Double
}

///|
/// Create a 2D camera centered at `(x, y)`.
pub fn Camera2D::new(
  x~ : Double = 0.0,
  y~ : Double = 0.0,
  zoom~ : Double = 1.0,
) -> Camera2D {
  { x, y, zoom, trauma: 0.0, }
}

///|
/// Add camera shake trauma clamped to `[0.0, 1.0]`.
pub fn Camera2D::add_trauma(self : Camera2D, amount : Double) -> Unit {
  let next = self.trauma + amount
  self.trauma = if next > 1.0 { 1.0 } else if next < 0.0 { 0.0 } else { next }
}

///|
/// Decay trauma linearly by `dt` and return current shake magnitude (`trauma^2`).
pub fn Camera2D::step_shake(self : Camera2D, dt : Double) -> Double {
  let next = self.trauma - dt
  self.trauma = if next > 0.0 { next } else { 0.0 }
  self.trauma * self.trauma
}
