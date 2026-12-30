// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Periodic frame animation entry attached to a tile id.
#derive(Eq, Debug)
pub(all) struct TileAnim {
  frames : Array[Int32]
  fps : Double
}

///|
/// Sample the active tile frame at time `elapsed` seconds.
pub fn TileAnim::sample(self : TileAnim, elapsed : Double) -> Int32 {
  if self.frames.length() == 0 {
    return 0
  }
  if self.fps <= 0.0 || elapsed <= 0.0 {
    return self.frames[0]
  }
  let idx = (elapsed * self.fps).to_int() % self.frames.length()
  self.frames[idx]
}

///|
/// Axis-aligned world-space rectangle for tilemap chunk culling or collisions.
#derive(Eq, Debug)
pub(all) struct TileRect {
  x : Double
  y : Double
  w : Double
  h : Double
}

///|
/// Chunked 2D tile grid with auto-tile bitmasks, animations, and collision merging.
pub struct Tilemap {
  width : Int32
  height : Int32
  tile_size : Double
  chunk_size : Int32
  tiles : Array[Int32]
  anims : Map[Int32, TileAnim]
}

///|
/// Create an empty tilemap filled with zero (empty) tile ids.
pub fn Tilemap::new(
  width : Int32,
  height : Int32,
  tile_size~ : Double = 16.0,
  chunk_size~ : Int32 = 16,
) -> Tilemap {
  let w = if width > 0 { width } else { 1 }
  let h = if height > 0 { height } else { 1 }
  let cs = if chunk_size > 0 { chunk_size } else { 16 }
  {
    width: w,
    height: h,
    tile_size,
    chunk_size: cs,
    tiles: Array::make(w * h, 0),
    anims: Map([]),
  }
}

///|
/// Set the tile id at `(x, y)` if within map bounds.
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
/// Register a frame animation for `tile_id`.
pub fn Tilemap::set_anim(
  self : Tilemap,
  tile_id : Int32,
  anim : TileAnim,
) -> Unit {
  self.anims[tile_id] = anim
}

///|
/// Resolve the displayed tile id at `(x, y)` for animation time `elapsed`.
pub fn Tilemap::sample_tile(
  self : Tilemap,
  x : Int32,
  y : Int32,
  elapsed : Double,
) -> Int32 {
  let id = self.get_tile(x, y)
  match self.anims.get(id) {
    Some(anim) => anim.sample(elapsed)
    None => id
  }
}

///|
/// Compute a 4-bit cardinal neighbor mask (N=1, E=2, S=4, W=8) for auto-tiling.
pub fn Tilemap::autotile_mask(
  self : Tilemap,
  x : Int32,
  y : Int32,
  match_id : Int32,
) -> Int32 {
  let mut mask = 0
  if self.get_tile(x, y - 1) == match_id {
    mask = mask | 1
  }
  if self.get_tile(x + 1, y) == match_id {
    mask = mask | 2
  }
  if self.get_tile(x, y + 1) == match_id {
    mask = mask | 4
  }
  if self.get_tile(x - 1, y) == match_id {
    mask = mask | 8
  }
  mask
}

///|
/// Return chunk coordinates `(cx, cy)` overlapping the given world-space view rect.
pub fn Tilemap::visible_chunks(
  self : Tilemap,
  view_x : Double,
  view_y : Double,
  view_w : Double,
  view_h : Double,
) -> Array[(Int32, Int32)] {
  let chunk_world = self.chunk_size.to_double() * self.tile_size
  if chunk_world <= 0.0 {
    return []
  }
  let max_cx = (self.width - 1) / self.chunk_size
  let max_cy = (self.height - 1) / self.chunk_size
  let x0 = (view_x / chunk_world).floor().to_int()
  let y0 = (view_y / chunk_world).floor().to_int()
  let x1 = ((view_x + view_w) / chunk_world).floor().to_int()
  let y1 = ((view_y + view_h) / chunk_world).floor().to_int()
  let cx0 = if x0 < 0 { 0 } else { x0 }
  let cy0 = if y0 < 0 { 0 } else { y0 }
  let cx1 = if x1 > max_cx { max_cx } else { x1 }
  let cy1 = if y1 > max_cy { max_cy } else { y1 }
  let out : Array[(Int32, Int32)] = []
  for cy = cy0; cy <= cy1; cy = cy + 1 {
    for cx = cx0; cx <= cx1; cx = cx + 1 {
      out.push((cx, cy))
    }
  }
  out
}

///|
/// Extract merged horizontal solid collision spans in world space.
pub fn Tilemap::solid_rects(self : Tilemap) -> Array[TileRect] {
  let rects : Array[TileRect] = []
  for y = 0; y < self.height; y = y + 1 {
    let mut run_start = -1
    for x = 0; x <= self.width; x = x + 1 {
      let solid = x < self.width && self.get_tile(x, y) != 0
      if solid && run_start < 0 {
        run_start = x
      } else if !solid && run_start >= 0 {
        rects.push({
          x: run_start.to_double() * self.tile_size,
          y: y.to_double() * self.tile_size,
          w: (x - run_start).to_double() * self.tile_size,
          h: self.tile_size,
        })
        run_start = -1
      }
    }
  }
  rects
}

///|
/// Load a tilemap from a Tiled/LDtk flat integer grid array in row-major order.
pub fn load_tilemap_grid(
  width : Int32,
  height : Int32,
  tile_size : Double,
  cells : Array[Int32],
) -> Tilemap {
  let map = Tilemap::new(width, height, tile_size~)
  let limit = if cells.length() < width * height {
    cells.length()
  } else {
    width * height
  }
  for i = 0; i < limit; i = i + 1 {
    map.tiles[i] = cells[i]
  }
  map
}

///|
/// Parse a comma-separated integer grid string (Tiled CSV / LDtk intGridCsv) into a tilemap.
pub fn parse_csv_tilemap(
  width : Int32,
  height : Int32,
  tile_size : Double,
  csv : String,
) -> Tilemap {
  let cells : Array[Int32] = []
  let mut acc = 0
  let mut in_num = false
  let mut neg = false
  for c in csv {
    if c == '-' && !in_num {
      neg = true
      in_num = true
    } else if c >= '0' && c <= '9' {
      acc = acc * 10 + (c.to_int() - 48)
      in_num = true
    } else if in_num {
      cells.push(if neg { -acc } else { acc })
      acc = 0
      in_num = false
      neg = false
    }
  }
  if in_num {
    cells.push(if neg { -acc } else { acc })
  }
  load_tilemap_grid(width, height, tile_size, cells)
}
