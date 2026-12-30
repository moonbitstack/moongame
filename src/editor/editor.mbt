// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Playback transport mode for the embedded runtime editor timeline.
#derive(Eq, Debug)
pub(all) enum PlayMode {
  Playing
  Paused
  Stepping
}

///|
/// Editable scalar property exposed inside the runtime component inspector.
#derive(Eq, Debug)
pub(all) struct InspectorField {
  entity_id : Int32
  component : String
  field : String
  value : Double
}

///|
/// Lightweight entity row shown inside the editor hierarchy tree.
#derive(Eq, Debug)
pub(all) struct EntitySummary {
  id : Int32
  name : String
  parent_id : Int32
  x : Double
  y : Double
  z : Double
}

///|
/// Frame timing sample recorded for the editor profiler strip.
#derive(Eq, Debug)
pub(all) struct ProfilerSample {
  system_name : String
  duration_ms : Double
}

///|
/// Timeline state supporting pause, single-step, and rollback scrubbing.
#derive(Eq, Debug)
pub(all) struct TimelineState {
  mut mode : PlayMode
  mut frame : Int32
  mut max_frame : Int32
}

///|
/// Create a timeline initialized in playing mode at frame zero.
pub fn TimelineState::new() -> TimelineState {
  { mode: PlayMode::Playing, frame: 0, max_frame: 0, }
}

///|
/// Advance the recorded frame counter while playing or stepping.
pub fn TimelineState::tick(self : TimelineState) -> Bool {
  match self.mode {
    Playing => {
      self.frame += 1
      if self.frame > self.max_frame {
        self.max_frame = self.frame
      }
      true
    }
    Stepping => {
      self.frame += 1
      if self.frame > self.max_frame {
        self.max_frame = self.frame
      }
      self.mode = PlayMode::Paused
      true
    }
    Paused => false
  }
}

///|
/// Scrub the timeline to a clamped frame inside `[0, max_frame]`.
pub fn TimelineState::scrub(self : TimelineState, target : Int32) -> Int32 {
  let clamped = if target < 0 {
    0
  } else if target > self.max_frame {
    self.max_frame
  } else {
    target
  }
  self.frame = clamped
  self.mode = PlayMode::Paused
  clamped
}

///|
/// Toggleable embedded runtime editor state (entity tree, inspector, timeline, profiler).
pub struct EditorState {
  mut visible : Bool
  mut selected : Int32
  mut search : String
  entities : Array[EntitySummary]
  fields : Array[InspectorField]
  profiler : Array[ProfilerSample]
  timeline : TimelineState
}

///|
/// Create a new hidden editor state with no selected entity.
pub fn EditorState::new(visible~ : Bool = false) -> EditorState {
  {
    visible,
    selected: -1,
    search: "",
    entities: [],
    fields: [],
    profiler: [],
    timeline: TimelineState::new(),
  }
}

///|
/// Toggle editor overlay visibility (for example on a hotkey press).
pub fn EditorState::toggle(self : EditorState) -> Bool {
  self.visible = !self.visible
  self.visible
}

///|
/// Register or update an entity summary row in the hierarchy tree.
pub fn EditorState::upsert_entity(
  self : EditorState,
  entity : EntitySummary,
) -> Unit {
  for i = 0; i < self.entities.length(); i = i + 1 {
    if self.entities[i].id == entity.id {
      self.entities[i] = entity
      return
    }
  }
  self.entities.push(entity)
}

///|
/// Update the hierarchy tree search filter string.
pub fn EditorState::set_search(self : EditorState, query : String) -> Unit {
  self.search = query
}

///|
/// Filter entity rows matching the current case-sensitive search query.
pub fn EditorState::filtered_entities(
  self : EditorState,
) -> Array[EntitySummary] {
  if self.search.length() == 0 {
    return self.entities.copy()
  }
  let out : Array[EntitySummary] = []
  for e in self.entities {
    if e.name.contains(self.search) {
      out.push(e)
    }
  }
  out
}

///|
/// Set or insert an inspector numeric field value for an entity component.
pub fn EditorState::set_field(
  self : EditorState,
  entity_id : Int32,
  component : String,
  field : String,
  value : Double,
) -> Unit {
  for i = 0; i < self.fields.length(); i = i + 1 {
    let f = self.fields[i]
    if f.entity_id == entity_id && f.component == component && f.field == field {
      self.fields[i] = { entity_id, component, field, value, }
      return
    }
  }
  self.fields.push({ entity_id, component, field, value, })
}

///|
/// Record a system timing sample for the current frame profiler.
pub fn EditorState::record_sample(
  self : EditorState,
  system_name : String,
  duration_ms : Double,
) -> Unit {
  self.profiler.push({ system_name, duration_ms, })
}

///|
/// Return total recorded frame duration in milliseconds.
pub fn EditorState::total_frame_ms(self : EditorState) -> Double {
  let mut sum = 0.0
  for sample in self.profiler {
    sum += sample.duration_ms
  }
  sum
}
