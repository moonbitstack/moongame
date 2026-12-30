// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Declarative window settings resolved via `@moonknob`.
#derive(Eq, Debug)
pub(all) struct WindowConfig {
  title : String
  width : Int32
  height : Int32
  scale : Double
  vsync : Bool
}

///|
/// Default 1280x720 window configuration with vsync enabled.
pub fn WindowConfig::default() -> WindowConfig {
  { title: "MoonGame", width: 1280, height: 720, scale: 1.0, vsync: true, }
}

///|
/// Resolve a `WindowConfig` from a base record and flat overrides using `@moonknob`.
#callsite(autofill(loc))
pub fn WindowConfig::resolve(
  config~ : WindowConfig = WindowConfig::default(),
  title? : String,
  width? : Int32,
  height? : Int32,
  scale? : Double,
  vsync? : Bool,
  wins~ : @moonknob.Wins = Extra,
  clash~ : @moonknob.OnClash[WindowConfig] = Ignore,
  loc~ : SourceLoc,
) -> WindowConfig {
  let names : Array[String] = []
  let pick_s = fn(name : String, base_v : String, over : String?) -> String {
    match over {
      Some(v) => {
        names.push(name)
        match wins {
          Extra => v
          Base => base_v
        }
      }
      None => base_v
    }
  }
  let pick_i = fn(name : String, base_v : Int32, over : Int32?) -> Int32 {
    match over {
      Some(v) => {
        names.push(name)
        match wins {
          Extra => v
          Base => base_v
        }
      }
      None => base_v
    }
  }
  let pick_d = fn(name : String, base_v : Double, over : Double?) -> Double {
    match over {
      Some(v) => {
        names.push(name)
        match wins {
          Extra => v
          Base => base_v
        }
      }
      None => base_v
    }
  }
  let pick_b = fn(name : String, base_v : Bool, over : Bool?) -> Bool {
    match over {
      Some(v) => {
        names.push(name)
        match wins {
          Extra => v
          Base => base_v
        }
      }
      None => base_v
    }
  }
  let merged : WindowConfig = {
    title: pick_s("title", config.title, title),
    width: pick_i("width", config.width, width),
    height: pick_i("height", config.height, height),
    scale: pick_d("scale", config.scale, scale),
    vsync: pick_b("vsync", config.vsync, vsync),
  }
  clash.settle(
    config,
    merged,
    names,
    "WindowConfig::resolve: config and arguments",
    loc~,
  )
}

///|
/// Register every enabled plugin produced by a `PluginGroup`.
pub fn App::add_group(self : App, group : &@spec.PluginGroup) -> Int32 {
  let plugins = group.build_group().build()
  let mut added = 0
  for p in plugins {
    if self.add_plugin(p) {
      added += 1
    }
  }
  added
}

///|
/// Return whether a plugin with `name` is registered on this app.
pub fn App::has_plugin(self : App, name : String) -> Bool {
  for existing in self.plugins {
    if existing == name {
      return true
    }
  }
  false
}

///|
/// Return the fixed-step interpolation factor in `[0.0, 1.0)`.
pub fn App::overstep_alpha(self : App) -> Double {
  self.time.overstep_alpha()
}

///|
/// Deterministic headless runner stepping an `App` without a window or GPU.
pub struct HeadlessRunner {
  app : App
  mut frames_run : Int32
  mut total_substeps : Int32
}

///|
/// Create a headless runner wrapping `app`.
pub fn HeadlessRunner::new(app : App) -> HeadlessRunner {
  { app, frames_run: 0, total_substeps: 0, }
}

///|
/// Step the wrapped application for `frames` frames of duration `dt`.
pub fn HeadlessRunner::run_frames(
  self : HeadlessRunner,
  frames : Int32,
  dt : Double,
) -> Int32 {
  let mut ran_steps = 0
  for _i = 0; _i < frames; _i = _i + 1 {
    let s = self.app.step(dt)
    self.frames_run += 1
    self.total_substeps += s
    ran_steps += s
  }
  ran_steps
}
