// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Renderable 2D sprite queued into `SpriteBatch` for automatic sorting and batching.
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
/// Merged draw call produced when adjacent sprites share a texture and layer.
#derive(Eq, Debug)
pub(all) struct DrawBatch {
  texture_id : Int32
  z_order : Int32
  count : Int32
}

///|
/// Sprite batcher supporting Z-order or top-down Y-axis sorting and auto-batching.
pub struct SpriteBatch {
  sprites : Array[Sprite]
  y_sort : Bool
}

///|
/// Create an empty sprite batcher, optionally enabling top-down Y sorting.
pub fn SpriteBatch::new(y_sort~ : Bool = false) -> SpriteBatch {
  { sprites: [], y_sort, }
}

///|
/// Queue a sprite for sorting and batching.
pub fn SpriteBatch::push(self : SpriteBatch, sprite : Sprite) -> Unit {
  self.sprites.push(sprite)
}

///|
/// Remove all queued sprites while keeping allocated capacity.
pub fn SpriteBatch::clear(self : SpriteBatch) -> Unit {
  self.sprites.clear()
}

///|
/// Sort queued sprites and merge consecutive matching texture/layer runs into draw batches.
pub fn SpriteBatch::flush(self : SpriteBatch) -> Array[DrawBatch] {
  if self.sprites.length() == 0 {
    return []
  }
  let y_sort = self.y_sort
  self.sprites.sort_by(fn(a, b) {
    if a.z_order != b.z_order {
      a.z_order.compare(b.z_order)
    } else if y_sort && a.y != b.y {
      a.y.compare(b.y)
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
/// Uniform grid texture atlas mapping frame indices to normalized UV rectangles.
#derive(Eq, Debug)
pub(all) struct TextureAtlas {
  texture_id : Int32
  cols : Int32
  rows : Int32
}

///|
/// Compute normalized `(u0, v0, u1, v1)` UVs for frame `index`.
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
/// Frame-based sprite animation controller stepping across an atlas range.
pub struct AtlasPlayer {
  start_frame : Int32
  frame_count : Int32
  fps : Double
  looping : Bool
  mut elapsed : Double
}

///|
/// Create an atlas animation player over `[start_frame, start_frame + frame_count)`.
pub fn AtlasPlayer::new(
  start_frame : Int32,
  frame_count : Int32,
  fps~ : Double = 12.0,
  looping~ : Bool = true,
) -> AtlasPlayer {
  {
    start_frame,
    frame_count: if frame_count > 0 {
      frame_count
    } else {
      1
    },
    fps: if fps > 0.0 {
      fps
    } else {
      1.0
    },
    looping,
    elapsed: 0.0,
  }
}

///|
/// Advance playback by `dt` seconds and return the active atlas frame index.
pub fn AtlasPlayer::step(self : AtlasPlayer, dt : Double) -> Int32 {
  if dt > 0.0 {
    self.elapsed += dt
  }
  let raw = (self.elapsed * self.fps).to_int()
  let offset = if self.looping {
    raw % self.frame_count
  } else if raw >= self.frame_count {
    self.frame_count - 1
  } else {
    raw
  }
  self.start_frame + offset
}

///|
/// Scalable nine-slice panel preserving unstretched corner insets.
#derive(Eq, Debug)
pub(all) struct NineSlice {
  texture_id : Int32
  left : Double
  right : Double
  top : Double
  bottom : Double
}

///|
/// Compute the stretched inner `(x, y, w, h)` rectangle for target dimensions.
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
