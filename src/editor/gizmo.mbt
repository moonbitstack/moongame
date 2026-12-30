// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Transform manipulation mode active on the viewport gizmo.
#derive(Eq, Debug)
pub(all) enum GizmoMode {
  Translate
  Rotate
  Scale
}

///|
/// Axis constraint selected during a viewport gizmo drag.
#derive(Eq, Debug)
pub(all) enum GizmoAxis {
  X
  Y
  Z
  Free
}

///|
/// Debug wireframe layer visibility toggles inside the editor viewport.
#derive(Eq, Debug)
pub(all) struct DebugOverlay {
  mut physics : Bool
  mut navmesh : Bool
  mut audio_cones : Bool
  mut bounds : Bool
}

///|
/// Default overlay with all debug wireframes disabled.
pub fn DebugOverlay::off() -> DebugOverlay {
  { physics: false, navmesh: false, audio_cones: false, bounds: false, }
}

///|
/// Apply a constrained gizmo drag delta `(dx, dy, dz)` to an entity transform.
pub fn apply_gizmo_drag(
  entity : EntitySummary,
  axis : GizmoAxis,
  dx : Double,
  dy : Double,
  dz : Double,
) -> EntitySummary {
  match axis {
    X => { ..entity, x: entity.x + dx, }
    Y => { ..entity, y: entity.y + dy, }
    Z => { ..entity, z: entity.z + dz, }
    Free => { ..entity, x: entity.x + dx, y: entity.y + dy, z: entity.z + dz, }
  }
}

///|
/// Structured command sent by an external AI assistant via the `moonacp` bridge.
#derive(Eq, Debug)
pub(all) enum EditorCommand {
  Spawn(name~ : String, x~ : Double, y~ : Double, z~ : Double)
  Move(entity_id~ : Int32, dx~ : Double, dy~ : Double, dz~ : Double)
  Select(entity_id~ : Int32)
  StepFrame
  ToggleOverlay(layer~ : String)
}

///|
/// Structured acknowledgement returned after executing an `EditorCommand`.
#derive(Eq, Debug)
pub(all) struct EditorAck {
  ok : Bool
  entity_id : Int32
  message : String
}

///|
/// Execute an `EditorCommand` against `state` and `overlay`, returning a receipt.
pub fn dispatch_command(
  state : EditorState,
  overlay : DebugOverlay,
  cmd : EditorCommand,
) -> EditorAck {
  match cmd {
    Spawn(name~, x~, y~, z~) => {
      let next_id = state.entities.length() + 1
      state.upsert_entity({ id: next_id, name, parent_id: -1, x, y, z, })
      state.selected = next_id
      { ok: true, entity_id: next_id, message: "spawned " + name, }
    }
    Move(entity_id~, dx~, dy~, dz~) => {
      for i = 0; i < state.entities.length(); i = i + 1 {
        if state.entities[i].id == entity_id {
          state.entities[i] = apply_gizmo_drag(
            state.entities[i],
            GizmoAxis::Free,
            dx,
            dy,
            dz,
          )
          return { ok: true, entity_id, message: "moved entity", }
        }
      }
      { ok: false, entity_id, message: "entity not found", }
    }
    Select(entity_id~) => {
      state.selected = entity_id
      { ok: true, entity_id, message: "selected entity", }
    }
    StepFrame => {
      state.timeline.mode = PlayMode::Stepping
      let _ = state.timeline.tick()
      { ok: true, entity_id: state.selected, message: "stepped 1 frame", }
    }
    ToggleOverlay(layer~) =>
      match layer {
        "physics" => {
          overlay.physics = !overlay.physics
          { ok: true, entity_id: -1, message: "toggled physics overlay", }
        }
        "navmesh" => {
          overlay.navmesh = !overlay.navmesh
          { ok: true, entity_id: -1, message: "toggled navmesh overlay", }
        }
        "audio" => {
          overlay.audio_cones = !overlay.audio_cones
          { ok: true, entity_id: -1, message: "toggled audio overlay", }
        }
        "bounds" => {
          overlay.bounds = !overlay.bounds
          { ok: true, entity_id: -1, message: "toggled bounds overlay", }
        }
        _ => { ok: false, entity_id: -1, message: "unknown overlay: " + layer, }
      }
  }
}
