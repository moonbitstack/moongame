// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Hand the demo entry point to the documentation page. The JS backend turns the
/// MoonBit function into a JavaScript function, so the page drives the real
/// library through one global name instead of re-implementing any logic.
extern "js" fn expose(name : String, run : (String) -> String) -> Unit =
  #|(name, run) => { globalThis[name] = run }

///|
fn main {
  expose("mgDemo", demo_command)
}
