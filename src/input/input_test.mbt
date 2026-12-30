// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "typed InputMap handles chords, buffering, and bit packing" {
  let map : @input.InputMap[String] = @input.InputMap::new(buffer_frames=3)
  map.bind_chords("dash", [@input.InputChord::combo(["Shift", "Space"])])
  map.bind_keys("jump", ["Space", "Pad0"])
  map.update(["Space"])
  assert_true(map.state("jump").just_pressed())
  assert_true(!map.state("dash").pressed)
  map.update(["Shift", "Space"])
  assert_true(map.state("dash").just_pressed())
  assert_true(!map.state("jump").just_pressed())
  let bits = map.pack_bits(["jump", "dash"])
  assert_eq(bits, 3U)
  let unpacked = @input.unpack_bits(bits, ["jump", "dash"])
  assert_eq(unpacked[0], ("jump", true))
  assert_eq(unpacked[1], ("dash", true))
  map.update([])
  assert_true(map.state("jump").just_released())
  assert_true(map.state("jump").is_buffered())
}

///|
test "deadzone clamps drift and normalizes diagonal stick input" {
  let zero = @input.apply_deadzone(0.05, 0.05, 0.15)
  assert_eq(zero, (0.0, 0.0))
  let full = @input.apply_deadzone(1.0, 1.0, 0.2)
  let mag = (full.0 * full.0 + full.1 * full.1).sqrt()
  assert_true((mag - 1.0).abs() < 1.0e-9)
  let axial = @input.apply_deadzone(
    0.1,
    0.6,
    0.2,
    mode=@input.DeadzoneMode::Axial,
  )
  assert_eq(axial.0, 0.0)
  assert_true((axial.1 - 0.5).abs() < 1.0e-9)
}

///|
test "DeviceHub unifies keyboard, pointer, and gamepad tokens" {
  let hub = @input.DeviceHub::new()
  hub.key_down("KeyW")
  hub.set_pointer(10.0, 20.0, true)
  hub.set_gamepad({
    ..@input.GamepadState::neutral(),
    buttons: 1U,
    left_x: 0.5,
  })
  let toks = hub.collect_tokens()
  assert_true(toks.contains("KeyW"))
  assert_true(toks.contains("Pad0"))
  assert_true(toks.contains("MouseLeft"))
  hub.key_up("KeyW")
  assert_true(!hub.collect_tokens().contains("KeyW"))
}
