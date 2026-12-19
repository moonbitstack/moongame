///|
fn arena_at(
  paddle_x : Int32,
  ball_x : Int32,
  ball_y : Int32,
  ball_vx : Int32,
  ball_vy : Int32,
) -> @slice.PaddleArena {
  let arena = @slice.PaddleArena::new()
  arena.restore({
    tick: 0,
    score: 0,
    paddle_x,
    ball_x,
    ball_y,
    ball_vx,
    ball_vy,
    lives: 3,
    game_over: false,
    bricks: Array::make(12, true),
  })
  arena
}

///|
test "PaddleArena clamps paddle at both walls and follows input" {
  let arena = @slice.PaddleArena::new()
  arena.step(1)
  assert_eq(arena.paddle_x, 68)
  arena.step(-1)
  assert_eq(arena.paddle_x, 64)
  for _i = 0; _i < 40; _i = _i + 1 {
    arena.step(-1)
  }
  assert_eq(arena.paddle_x, 4)
  for _i = 0; _i < 100; _i = _i + 1 {
    arena.step(1)
  }
  assert_eq(arena.paddle_x, 124)
}

///|
test "PaddleArena free flight bounces off the top and side walls" {
  let arena = @slice.PaddleArena::new()
  arena.step(0)
  assert_eq(arena.tick, 1)
  assert_eq(arena.ball_x, 82)
  assert_eq(arena.ball_y, 86)

  let left = arena_at(64, 5, 80, -2, 0)
  left.step(0)
  assert_eq(left.ball_vx, 2)
  assert_eq(left.ball_x, 5)

  let right = arena_at(64, 154, 80, 2, 0)
  right.step(0)
  assert_eq(right.ball_vx, -2)
  assert_eq(right.ball_x, 154)

  let top = arena_at(64, 80, 5, 0, -2)
  top.step(0)
  assert_eq(top.ball_vy, 2)
  assert_eq(top.ball_y, 4)
}

///|
test "PaddleArena bounces off the paddle and resets after a miss" {
  let hit = arena_at(64, 70, 104, 0, 2)
  hit.step(0)
  assert_eq(hit.ball_vy, -2)
  assert_eq(hit.ball_y, 105)
  assert_eq(hit.score, 0)

  let miss = arena_at(64, 20, 117, 0, 2)
  miss.step(0)
  assert_eq(miss.ball_y, 60)
  assert_eq(miss.ball_vy, -2)
}

///|
test "PaddleArena breaks a brick once and scores ten points" {
  let arena = arena_at(64, 20, 14, 0, 2)
  arena.step(0)
  assert_eq(arena.score, 10)
  assert_eq(arena.ball_vy, -2)
  assert_false(arena.bricks[0])
  assert_true(arena.bricks[1])
  assert_true(arena.bricks[11])

  arena.restore({
    tick: 0,
    score: 10,
    paddle_x: 64,
    ball_x: 20,
    ball_y: 14,
    ball_vx: 0,
    ball_vy: 2,
    lives: 3,
    game_over: false,
    bricks: [
      false, true, true, true, true, true, true, true, true, true, true, true,
    ],
  })
  arena.step(0)
  assert_eq(arena.score, 10)
}

///|
test "PaddleArena snapshots are detached and restore exactly" {
  let arena = @slice.PaddleArena::new()
  for f = 1; f <= 20; f = f + 1 {
    arena.step(if f % 2 == 0 { 1 } else { -1 })
  }
  let snap = arena.snapshot()
  let hash = arena.state_hash()
  assert_eq(snap.tick, arena.tick)
  assert_eq(snap.ball_x, arena.ball_x)
  assert_eq(snap.bricks.length(), 12)

  arena.restore({
    ..snap,
    paddle_x: 4,
    score: 100,
    bricks: Array::make(12, false),
  })
  assert_true(snap.bricks[0])
  assert_eq(snap.paddle_x, 64)
  assert_eq(snap.score, 0)
  assert_true(arena.state_hash() != hash)

  arena.restore(snap)
  assert_eq(arena.state_hash(), hash)
  assert_eq(arena.snapshot(), snap)
  assert_true(arena.bricks[0])
  assert_eq(arena.paddle_x, 64)
  assert_eq(arena.score, 0)
}

///|
test "PaddleArena renders every backend deterministically" {
  let arena = @slice.PaddleArena::new()
  let other = @slice.PaddleArena::new()
  for f = 1; f <= 30; f = f + 1 {
    let dir = if f % 3 == 0 { 1 } else if f % 5 == 0 { -1 } else { 0 }
    arena.step(dir)
    other.step(dir)
  }
  assert_eq(arena.state_hash(), other.state_hash())
  let svg = arena.render_svg() catch { _ => "" }
  let svg_again = other.render_svg() catch { _ => "" }
  assert_true(svg.contains("<svg"))
  assert_true(svg.contains("SCORE"))
  assert_eq(svg, svg_again)
  let record = arena.render_record() catch { _ => "" }
  assert_true(record.contains("cells 20x12"))
  assert_true(record.contains("SCORE"))
  let tty = arena.render_tty() catch { _ => "" }
  assert_true(tty.length() > 0)
  let rgba = arena.render_rgba() catch { _ => b"" }
  assert_eq(rgba.length(), 160 * 120 * 4)
  let mut varied = false
  let first = rgba[0]
  for i = 1; i < rgba.length(); i = i + 1 {
    if rgba[i] != first {
      varied = true
      break
    }
  }
  assert_true(varied)
}

///|
test "PaddleArena misses spend lives and end the round after three" {
  let arena = @slice.PaddleArena::new()
  assert_eq(arena.lives, 3)
  assert_false(arena.game_over)

  let miss = arena_at(64, 20, 117, 0, 2)
  miss.step(0)
  assert_eq(miss.lives, 2)
  assert_false(miss.game_over)
  assert_eq(miss.ball_y, 60)
  assert_eq(miss.ball_vy, -2)

  miss.restore({ ..miss.snapshot(), ball_y: 117, ball_vx: 0, ball_vy: 2, })
  miss.step(0)
  assert_eq(miss.lives, 1)
  assert_false(miss.game_over)
  assert_eq(miss.ball_y, 60)
  assert_eq(miss.ball_vy, -2)

  miss.restore({ ..miss.snapshot(), ball_y: 117, ball_vx: 0, ball_vy: 2, })
  miss.step(0)
  assert_eq(miss.lives, 0)
  assert_true(miss.game_over)
  assert_eq(miss.ball_x, 20)
  assert_eq(miss.ball_y, 60)
  assert_eq(miss.ball_vx, 0)
  assert_eq(miss.ball_vy, 0)

  let frozen = miss.snapshot()
  let hash = miss.state_hash()
  miss.step(1)
  assert_eq(miss.snapshot(), frozen)
  assert_eq(miss.state_hash(), hash)

  let svg = miss.render_svg() catch { _ => "" }
  let record = miss.render_record() catch { _ => "" }
  let tty = miss.render_tty() catch { _ => "" }
  assert_true(svg.contains("GAME OVER"))
  assert_true(record.contains("GAME OVER"))
  assert_true(tty.contains("GAME OVER"))

  let alive = arena.snapshot()
  arena.restore({ ..alive, lives: 0, game_over: true, ball_vx: 0, ball_vy: 0, })
  assert_true(arena.game_over)
  arena.restore(alive)
  assert_eq(arena.lives, 3)
  assert_false(arena.game_over)
  assert_eq(arena.snapshot(), alive)
}

///|
test "PaddleArena restart deals a fresh round after game over" {
  let arena = arena_at(64, 70, 104, 0, 2)
  arena.step(0)
  arena.restore({
    ..arena.snapshot(),
    score: 40,
    paddle_x: 4,
    lives: 0,
    game_over: true,
    ball_vx: 0,
    ball_vy: 0,
    bricks: Array::make(12, false),
  })
  let dead_bricks = arena.snapshot().bricks
    .iter()
    .fold(init=0, fn(acc, alive) { if alive { acc + 1 } else { acc } })
  assert_eq(dead_bricks, 0)

  arena.restart()
  assert_eq(arena.tick, 0)
  assert_eq(arena.score, 0)
  assert_eq(arena.paddle_x, 64)
  assert_eq(arena.lives, 3)
  assert_false(arena.game_over)
  assert_eq(arena.ball_x, 80)
  assert_eq(arena.ball_y, 88)
  assert_eq(arena.ball_vx, 2)
  assert_eq(arena.ball_vy, -2)
  let live_bricks = arena.snapshot().bricks
    .iter()
    .fold(init=0, fn(acc, alive) { if alive { acc + 1 } else { acc } })
  assert_eq(live_bricks, 12)

  let fresh = @slice.PaddleArena::new()
  for f = 1; f <= 45; f = f + 1 {
    let dir = if f % 3 == 0 { 1 } else if f % 5 == 0 { -1 } else { 0 }
    arena.step(dir)
    fresh.step(dir)
  }
  assert_eq(arena.snapshot(), fresh.snapshot())
  assert_eq(arena.state_hash(), fresh.state_hash())
}
