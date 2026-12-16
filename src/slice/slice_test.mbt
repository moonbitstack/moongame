// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
priv suberror SliceBoom

///|
test "Time::advance accumulator fix and AppConfig::resolve" {
  let t = @spec.Time::new(fixed_dt=1.0 / 60.0)
  let steps = t.advance(1.0 / 60.0 - 1.0e-13)
  assert_eq(steps, 1)
  assert_eq(t.accumulator, 0.0)

  let c1 = @app.AppConfig::resolve(with_audio=false)
  assert_eq(c1.with_audio, false)
  let c2 = @app.AppConfig::resolve(config=c1, with_audio=true, wins=Base)
  assert_eq(c2.with_audio, false)
}

///|
test "PaddleArena 120-frame parity, frame 30->40 rollback, and multi-end renders" {
  let a = @slice.PaddleArena::new()
  let mut snap30 : @slice.ArenaSnapshot? = None
  let mut hash40 : UInt64 = 0UL
  for f = 1; f <= 120; f = f + 1 {
    let dir = if f % 3 == 0 { 1 } else if f % 5 == 0 { -1 } else { 0 }
    a.step(dir)
    if f == 30 {
      snap30 = Some(a.snapshot())
    } else if f == 40 {
      hash40 = a.state_hash()
    }
  }
  let hash120 = a.state_hash()
  // Re-run rollback from frame 30 -> 40 and confirm bit-exact match
  a.restore(snap30.unwrap())
  for f = 31; f <= 40; f = f + 1 {
    let dir = if f % 3 == 0 { 1 } else if f % 5 == 0 { -1 } else { 0 }
    a.step(dir)
  }
  assert_eq(a.state_hash(), hash40)
  assert_true(hash120 != 0UL)

  let svg = a.render_svg()
  let rec = a.render_record()
  let tty = a.render_tty()
  let rgba = a.render_rgba()
  assert_true(svg.contains("<svg"))
  assert_true(rec.length() > 0)
  assert_true(tty.length() > 0)
  assert_eq(rgba.length(), 160 * 120 * 4)
}

///|
test "GameSession with_resource closes on normal and raised exit" {
  let s1 = @app.GameSession::open()
  let out = @moonsync.with_resource(s1, fn(s) {
    let _ = s.app.step(1.0 / 60.0)
    1
  })
  assert_eq(out, 1)
  assert_true(s1.is_closed())

  let s2 = @app.GameSession::open()
  let thrown = try {
    let _ : Unit = @moonsync.with_resource(s2, fn(_s) raise { raise SliceBoom })
    false
  } catch {
    SliceBoom => true
    _ => false
  }
  assert_true(thrown)
  assert_true(s2.is_closed())
}
