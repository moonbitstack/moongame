// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn main {
  let arena = @slice.PaddleArena::new()
  for f = 1; f <= 120; f = f + 1 {
    let dir = if f % 3 == 0 { 1 } else if f % 5 == 0 { -1 } else { 0 }
    arena.step(dir)
  }
  let svg = arena.render_svg() catch { _ => "" }
  let tty = arena.render_tty() catch { _ => "" }
  let rgba = arena.render_rgba() catch { _ => b"" }
  println(
    "moongame 02-arcade-slice: tick=\{arena.tick} score=\{arena.score} hash=\{arena.state_hash()} svg=\{svg.length()} tty=\{tty.length()} rgba=\{rgba.length()}",
  )
}
