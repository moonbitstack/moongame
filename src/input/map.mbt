// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Button or action state with edge detection and configurable input buffer window.
#derive(Eq, Debug)
pub(all) struct ActionState {
  pressed : Bool
  prev_pressed : Bool
  buffer_left : Int32
  value : Double
}

///|
/// Create an idle action state.
pub fn ActionState::idle() -> ActionState {
  { pressed: false, prev_pressed: false, buffer_left: 0, value: 0.0, }
}

///|
/// Whether the action became active on this frame.
pub fn ActionState::just_pressed(self : ActionState) -> Bool {
  self.pressed && !self.prev_pressed
}

///|
/// Whether the action was released on this frame.
pub fn ActionState::just_released(self : ActionState) -> Bool {
  !self.pressed && self.prev_pressed
}

///|
/// Whether the action is active or still inside its pre-input buffer window.
pub fn ActionState::is_buffered(self : ActionState) -> Bool {
  self.pressed || self.buffer_left > 0
}

///|
/// Multi-key input chord where every listed token must be pressed simultaneously.
#derive(Eq, Debug)
pub(all) struct InputChord {
  tokens : Array[String]
}

///|
/// Create a chord matching a single input token.
pub fn InputChord::single(token : String) -> InputChord {
  { tokens: [token], }
}

///|
/// Create a chord matching all provided tokens at once.
pub fn InputChord::combo(tokens : Array[String]) -> InputChord {
  { tokens, }
}

///|
/// Return whether every token in this chord is present in `active`.
pub fn InputChord::matches(self : InputChord, active : Array[String]) -> Bool {
  if self.tokens.length() == 0 {
    return false
  }
  for req in self.tokens {
    let mut found = false
    for tok in active {
      if tok == req {
        found = true
        break
      }
    }
    if !found {
      return false
    }
  }
  true
}

///|
/// Typed action mapping supporting chords, dual-axis pairs, buffering, and bit packing.
pub struct InputMap[A] {
  bindings : Map[A, Array[InputChord]]
  states : Map[A, ActionState]
  buffer_frames : Int32
  mut axis_x : Double
  mut axis_y : Double
}

///|
/// Create an empty typed input map with the given input-buffer length in frames.
pub fn[A : Eq + Hash] InputMap::new(buffer_frames~ : Int32 = 6) -> InputMap[A] {
  {
    bindings: Map([]),
    states: Map([]),
    buffer_frames: if buffer_frames < 0 {
      0
    } else {
      buffer_frames
    },
    axis_x: 0.0,
    axis_y: 0.0,
  }
}

///|
/// Bind an action to one or more single-token keys.
pub fn[A : Eq + Hash] InputMap::bind_keys(
  self : InputMap[A],
  action : A,
  keys : Array[String],
) -> Unit {
  let chords : Array[InputChord] = []
  for k in keys {
    chords.push(InputChord::single(k))
  }
  self.bindings[action] = chords
  if !self.states.contains(action) {
    self.states[action] = ActionState::idle()
  }
}

///|
/// Bind an action to explicit input chords (such as `Shift+Space`).
pub fn[A : Eq + Hash] InputMap::bind_chords(
  self : InputMap[A],
  action : A,
  chords : Array[InputChord],
) -> Unit {
  self.bindings[action] = chords
  if !self.states.contains(action) {
    self.states[action] = ActionState::idle()
  }
}

///|
/// Update all bound actions from the currently pressed token list.
pub fn[A : Eq + Hash] InputMap::update(
  self : InputMap[A],
  active_tokens : Array[String],
) -> Unit {
  for action, chords in self.bindings {
    let mut down = false
    for chord in chords {
      if chord.matches(active_tokens) {
        down = true
        break
      }
    }
    let prev = match self.states.get(action) {
      Some(s) => s
      None => ActionState::idle()
    }
    let buf = if down {
      self.buffer_frames
    } else if prev.buffer_left > 0 {
      prev.buffer_left - 1
    } else {
      0
    }
    self.states[action] = {
      pressed: down,
      prev_pressed: prev.pressed,
      buffer_left: buf,
      value: if down {
        1.0
      } else {
        0.0
      },
    }
  }
}

///|
/// Set the current normalized virtual 2D axis pair.
pub fn[A] InputMap::set_axis_pair(
  self : InputMap[A],
  x : Double,
  y : Double,
) -> Unit {
  self.axis_x = x
  self.axis_y = y
}

///|
/// Read the current virtual 2D axis pair.
pub fn[A] InputMap::axis_pair(self : InputMap[A]) -> (Double, Double) {
  (self.axis_x, self.axis_y)
}

///|
/// Retrieve the state for `action`, or idle if unbound.
pub fn[A : Eq + Hash] InputMap::state(
  self : InputMap[A],
  action : A,
) -> ActionState {
  match self.states.get(action) {
    Some(s) => s
    None => ActionState::idle()
  }
}

///|
/// Pack up to 32 ordered actions into a compact rollback bitmask.
pub fn[A : Eq + Hash] InputMap::pack_bits(
  self : InputMap[A],
  order : Array[A],
) -> UInt32 {
  let mut mask = 0U
  let limit = if order.length() > 32 { 32 } else { order.length() }
  for i = 0; i < limit; i = i + 1 {
    if self.state(order[i]).pressed {
      mask = mask | (1U << i)
    }
  }
  mask
}

///|
/// Unpack a 32-bit rollback mask back into active action flags aligned with `order`.
pub fn[A] unpack_bits(mask : UInt32, order : Array[A]) -> Array[(A, Bool)] {
  let out : Array[(A, Bool)] = []
  let limit = if order.length() > 32 { 32 } else { order.length() }
  for i = 0; i < limit; i = i + 1 {
    let active = (mask & (1U << i)) != 0U
    out.push((order[i], active))
  }
  out
}
