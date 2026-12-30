// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "EditorState manages visibility, search, inspector, timeline, and profiler" {
  let ed = @editor.EditorState::new()
  assert_true(!ed.visible)
  assert_true(ed.toggle())
  ed.upsert_entity({
    id: 1,
    name: "Hero",
    parent_id: -1,
    x: 0.0,
    y: 0.0,
    z: 0.0,
  })
  ed.upsert_entity({
    id: 2,
    name: "Crate",
    parent_id: -1,
    x: 1.0,
    y: 0.0,
    z: 0.0,
  })
  ed.set_search("He")
  assert_eq(ed.filtered_entities().length(), 1)
  ed.set_field(1, "Transform", "x", 5.0)
  assert_eq(ed.fields.length(), 1)
  ed.record_sample("physics", 1.5)
  ed.record_sample("render", 2.5)
  assert_eq(ed.total_frame_ms(), 4.0)
  assert_true(ed.timeline.tick())
  assert_eq(ed.timeline.scrub(0), 0)
  assert_eq(ed.timeline.mode, @editor.PlayMode::Paused)
}

///|
test "dispatch_command spawns, moves, steps, and toggles overlays" {
  let ed = @editor.EditorState::new(visible=true)
  let ov = @editor.DebugOverlay::off()
  let r1 = @editor.dispatch_command(
    ed,
    ov,
    @editor.EditorCommand::Spawn(name="Lamp", x=0.0, y=2.0, z=0.0),
  )
  assert_true(r1.ok)
  let r2 = @editor.dispatch_command(
    ed,
    ov,
    @editor.EditorCommand::Move(entity_id=r1.entity_id, dx=3.0, dy=0.0, dz=-1.0),
  )
  assert_true(r2.ok)
  assert_eq(ed.entities[0].x, 3.0)
  assert_eq(ed.entities[0].z, -1.0)
  let r3 = @editor.dispatch_command(
    ed,
    ov,
    @editor.EditorCommand::ToggleOverlay(layer="physics"),
  )
  assert_true(r3.ok)
  assert_true(ov.physics)
  let r4 = @editor.dispatch_command(ed, ov, @editor.EditorCommand::StepFrame)
  assert_true(r4.ok)
  assert_eq(ed.timeline.frame, 1)
  let r5 = @editor.dispatch_command(
    ed,
    ov,
    @editor.EditorCommand::Move(entity_id=99, dx=1.0, dy=0.0, dz=0.0),
  )
  assert_true(!r5.ok)
}
