// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Named entry inside a `PluginGroupBuilder`, allowing disable or replacement.
pub struct PluginEntry {
  name : String
  plugin : &Plugin
  mut enabled : Bool
}

///|
/// Ordered builder that lets users enable, disable, or replace plugins in a group.
pub struct PluginGroupBuilder {
  entries : Array[PluginEntry]
}

///|
/// Create an empty plugin group builder.
pub fn PluginGroupBuilder::new() -> PluginGroupBuilder {
  { entries: [], }
}

///|
/// Append a plugin to the group builder.
pub fn PluginGroupBuilder::add(
  self : PluginGroupBuilder,
  plugin : &Plugin,
) -> PluginGroupBuilder {
  self.entries.push({ name: plugin.name(), plugin, enabled: true, })
  self
}

///|
/// Disable the plugin matching `name` without disturbing sibling plugins.
pub fn PluginGroupBuilder::disable(
  self : PluginGroupBuilder,
  name : String,
) -> PluginGroupBuilder {
  for entry in self.entries {
    if entry.name == name {
      entry.enabled = false
    }
  }
  self
}

///|
/// Replace the plugin matching `name` with a custom implementation.
pub fn PluginGroupBuilder::replace(
  self : PluginGroupBuilder,
  name : String,
  plugin : &Plugin,
) -> PluginGroupBuilder {
  let mut replaced = false
  for i = 0; i < self.entries.length(); i = i + 1 {
    if self.entries[i].name == name {
      self.entries[i] = { name: plugin.name(), plugin, enabled: true, }
      replaced = true
    }
  }
  if !replaced {
    self.entries.push({ name: plugin.name(), plugin, enabled: true, })
  }
  self
}

///|
/// Materialize the enabled plugins in registration order.
pub fn PluginGroupBuilder::build(self : PluginGroupBuilder) -> Array[&Plugin] {
  let out : Array[&Plugin] = []
  for entry in self.entries {
    if entry.enabled {
      out.push(entry.plugin)
    }
  }
  out
}

///|
/// Return the number of currently enabled plugins.
pub fn PluginGroupBuilder::enabled_count(self : PluginGroupBuilder) -> Int32 {
  let mut count = 0
  for entry in self.entries {
    if entry.enabled {
      count += 1
    }
  }
  count
}

///|
/// Extension point for assembling a cohesive set of engine or user plugins.
pub(open) trait PluginGroup {
  fn group_name(Self) -> String
  fn build_group(Self) -> PluginGroupBuilder
}

///|
/// Lightweight marker plugin used inside standard preset groups.
pub struct TagPlugin {
  id : String
}

///|
/// Create a named marker plugin.
pub fn TagPlugin::new(id : String) -> TagPlugin {
  { id, }
}

///|
/// Marker plugin exposes its configured name.
pub impl Plugin for TagPlugin with fn name(self) {
  self.id
}

///|
/// Marker plugin contributes no stage hooks of its own.
pub impl Plugin for TagPlugin with fn register(_self, _reg) {
  ()
}

///|
/// Standard preset profile for composable plugin groups.
#derive(Eq, Debug)
pub(all) enum PresetKind {
  Minimal
  Headless
  Default2d
  Default3d
}

///|
/// Build a `PluginGroupBuilder` for the selected preset profile.
pub fn preset_group(kind : PresetKind) -> PluginGroupBuilder {
  let b = PluginGroupBuilder::new()
  match kind {
    Minimal => b.add(TagPlugin::new("moongame.core"))
    Headless =>
      b
      .add(TagPlugin::new("moongame.core"))
      .add(TagPlugin::new("moongame.physics"))
      .add(TagPlugin::new("moongame.net_rollback"))
    Default2d =>
      b
      .add(TagPlugin::new("moongame.core"))
      .add(TagPlugin::new("moongame.input"))
      .add(TagPlugin::new("moongame.physics"))
      .add(TagPlugin::new("moongame.audio"))
      .add(TagPlugin::new("moongame.sprite2d"))
      .add(TagPlugin::new("moongame.tilemap"))
      .add(TagPlugin::new("moongame.light2d"))
    Default3d =>
      b
      .add(TagPlugin::new("moongame.core"))
      .add(TagPlugin::new("moongame.input"))
      .add(TagPlugin::new("moongame.physics"))
      .add(TagPlugin::new("moongame.audio"))
      .add(TagPlugin::new("moongame.render3d"))
      .add(TagPlugin::new("moongame.gltf"))
      .add(TagPlugin::new("moongame.skel"))
      .add(TagPlugin::new("moongame.nav"))
      .add(TagPlugin::new("moongame.mind"))
  }
}

///|
/// Built-in plugin group backed by a `PresetKind`.
pub struct PresetGroup {
  kind : PresetKind
}

///|
/// Create a preset plugin group.
pub fn PresetGroup::new(kind : PresetKind) -> PresetGroup {
  { kind, }
}

///|
/// Return the name of the preset group.
pub impl PluginGroup for PresetGroup with fn group_name(self) {
  match self.kind {
    Minimal => "moongame.minimal"
    Headless => "moongame.headless"
    Default2d => "moongame.default2d"
    Default3d => "moongame.default3d"
  }
}

///|
/// Construct the builder for the selected preset group.
pub impl PluginGroup for PresetGroup with fn build_group(self) {
  preset_group(self.kind)
}
