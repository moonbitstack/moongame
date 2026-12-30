// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "SpriteBatch merges 10000 same-texture sprites into one draw call" {
  let batch = @d2.SpriteBatch::new()
  for i = 0; i < 10000; i = i + 1 {
    batch.push({
      texture_id: 7,
      x: i.to_double(),
      y: 0.0,
      w: 16.0,
      h: 16.0,
      z_order: 1,
      u0: 0.0,
      v0: 0.0,
      u1: 1.0,
      v1: 1.0,
    })
  }
  let draws = batch.flush()
  assert_eq(draws.length(), 1)
  assert_eq(draws[0].count, 10000)
}

///|
test "TextureAtlas, AtlasPlayer, and NineSlice compute expected rects" {
  let atlas : @d2.TextureAtlas = { texture_id: 1, cols: 4, rows: 2, }
  assert_eq(atlas.uv_rect(5), (0.25, 0.5, 0.5, 1.0))
  let player = @d2.AtlasPlayer::new(2, 4, fps=10.0)
  assert_eq(player.step(0.25), 4)
  let slice : @d2.NineSlice = {
    texture_id: 1,
    left: 4.0,
    right: 6.0,
    top: 3.0,
    bottom: 5.0,
  }
  assert_eq(slice.center_rect(40.0, 30.0), (4.0, 3.0, 30.0, 22.0))
}

///|
test "Tilemap parses CSV, culls chunks, auto-tiles, and merges solid rects" {
  let map = @d2.parse_csv_tilemap(4, 2, 16.0, "1,1,0,1,0,0,0,0")
  assert_eq(map.solid_rects().length(), 2)
  assert_eq(map.autotile_mask(0, 0, 1), 2)
  let chunks = map.visible_chunks(0.0, 0.0, 32.0, 32.0)
  assert_eq(chunks.length(), 1)
  map.set_anim(1, { frames: [10, 11], fps: 2.0, })
  assert_eq(map.sample_tile(0, 0, 0.6), 11)
}

///|
test "Camera2D shake, parallax, and LightField2D shadow occlusion" {
  let cam = @d2.Camera2D::new(x=0.0, y=0.0, zoom=1.0)
  cam.snap_integer_zoom(2.4)
  assert_eq(cam.zoom, 2.0)
  cam.add_trauma(0.8)
  let off = cam.step_shake(0.1)
  assert_true(off.0.abs() > 0.0 || off.1.abs() > 0.0)
  let p = @d2.Parallax2D::new()
  p.add_layer("sky", 0.25, 0.1)
  cam.x = 100.0
  assert_eq(p.offsets(cam)[0].1, 25.0)

  let field = @d2.LightField2D::new(ambient=0.1)
  field.add_light({ x: 0.0, y: 0.0, radius: 100.0, intensity: 1.0, })
  let lit = field.sample_point(10.0, 0.0)
  assert_true(lit > 0.8)
  field.add_occluder({ ax: 5.0, ay: -5.0, bx: 5.0, by: 5.0, })
  let shadowed = field.sample_point(10.0, 0.0)
  assert_eq(shadowed, 0.1)
}
