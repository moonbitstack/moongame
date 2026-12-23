///|
/// Step the game loop with parallel physics integration via `@par.par_for`.
pub fn App::step_parallel(
  self : App,
  dt : Double,
  schedule~ : @par.ParSchedule = WorkStealing,
) -> Int32 {
  self.run_startup()
  let substeps = self.time.advance(dt)
  for _s = 0; _s < substeps; _s = _s + 1 {
    self.physics.integrate_parallel(self.time.fixed_dt, schedule~)
    for hook in self.registry.on_fixed_update {
      hook(self.time.fixed_dt)
    }
  }
  for hook in self.registry.on_update {
    hook(dt)
  }
  self.scene.propagate_transforms()
  for hook in self.registry.on_render {
    hook()
  }
  let _ = self.scene.world.advance_tick()
  self.scene.world.flush()
  substeps
}

///|
/// Compute deterministic total physics kinetic energy across worker counts.
pub fn App::kinetic_energy_det(self : App, workers~ : Int32 = 4) -> Double {
  self.physics.kinetic_energy_det(workers~)
}

///|
/// Unified frame pipeline combining a bounded command queue, wait-free SPSC audio output,
/// zero-copy rollback `ShmTransport`, and hierarchical `CancelToken`.
pub struct FramePipeline {
  commands : @chan.Mpmc[String]
  audio_out : @out.SpscAudioOutput
  net_transport : @net.ShmTransport
  cancel : @moonsync.CancelToken
}

///|
/// Create a `FramePipeline` with the given audio and network ring capacities.
pub fn FramePipeline::new(
  audio_cap~ : Int32 = 1024,
  net_cap~ : Int32 = 64,
) -> FramePipeline raise @moonsync.SyncError {
  {
    commands: @chan.Mpmc::new(capacity=256),
    audio_out: @out.SpscAudioOutput::new(capacity=audio_cap),
    net_transport: @net.ShmTransport::new(capacity=net_cap),
    cancel: @moonsync.CancelToken::new(),
  }
}

///|
/// Enqueue a frame command if not cancelled, closed, or full.
pub fn FramePipeline::push_command(self : FramePipeline, cmd : String) -> Bool {
  if self.cancel.is_cancelled() {
    return false
  }
  self.commands.try_send(cmd)
}

///|
/// Drain up to `max` queued frame commands in FIFO order.
pub fn FramePipeline::drain_commands(
  self : FramePipeline,
  max~ : Int32 = 64,
) -> Array[String] {
  self.commands.recv_batch(max)
}

///|
/// Access the wait-free SPSC audio output ring.
pub fn FramePipeline::audio(self : FramePipeline) -> @out.SpscAudioOutput {
  self.audio_out
}

///|
/// Access the zero-copy shared-memory rollback transport.
pub fn FramePipeline::transport(self : FramePipeline) -> @net.ShmTransport {
  self.net_transport
}

///|
/// Return the root `CancelToken` for frame subtasks.
pub fn FramePipeline::token(self : FramePipeline) -> @moonsync.CancelToken {
  self.cancel
}

///|
/// Closing cancels the frame token, closes the command queue, audio ring and transport.
pub impl @moonsync.Closable for FramePipeline with fn close_sync(self) {
  self.cancel.cancel()
  self.commands.close()
  @moonsync.Closable::close_sync(self.audio_out)
  @moonsync.Closable::close_sync(self.net_transport)
}
