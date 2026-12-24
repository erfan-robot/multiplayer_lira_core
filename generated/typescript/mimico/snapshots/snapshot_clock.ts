// GENERATED - DO NOT EDIT
// module snapshot_clock
/** Adaptive snapshot presentation clock from original MimicoSnapshotBuffer. Time and exponential blend are injected. */
export class AdaptiveSnapshotClock {
  newest: number = -1;
  arrival_ms: number = -1;
  jitter_ticks: number = 0;
  render_tick: number = -1;
  delay_ticks: number = 6;
  minimum_delay: number = 6;
  maximum_delay: number = 18;
  max_extrapolation: number = 2;
  /** Update latest snapshot tick and exponentially averaged arrival jitter; ignore stale ticks and backward arrival times. */
  observe(tick: number, now_ms: number, tick_rate: number): number {
    if ((tick <= this.newest)) {
      return 0;
    }
    if ((now_ms < this.arrival_ms)) {
      return 0;
    }
    if ((this.newest >= 0)) {
      let elapsed: number = (((now_ms - this.arrival_ms) * tick_rate) / 1000);
      let deviation: number = (elapsed - (tick - this.newest));
      if ((deviation < 0)) {
        deviation = (0 - deviation);
      }
      if ((deviation > this.maximum_delay)) {
        deviation = this.maximum_delay;
      }
      this.jitter_ticks = (this.jitter_ticks + ((deviation - this.jitter_ticks) * 0.1));
    }
    this.newest = tick;
    this.arrival_ms = now_ms;
    return 1;
  }
  /** Update adaptive delay and render clock using supplied monotonic time, delta, tick rate and blend = 1-exp(-2*delta). No direct engine clock access. */
  advance(now_ms: number, delta_seconds: number, tick_rate: number, blend: number): number {
    if ((this.newest < 0)) {
      return this.render_tick;
    }
    let desired: number = (this.minimum_delay + (this.jitter_ticks * 2));
    if ((desired > this.maximum_delay)) {
      desired = this.maximum_delay;
    }
    if ((desired < this.minimum_delay)) {
      desired = this.minimum_delay;
    }
    this.delay_ticks = (this.delay_ticks + ((desired - this.delay_ticks) * blend));
    let elapsed: number = (((now_ms - this.arrival_ms) * tick_rate) / 1000);
    if ((elapsed < 0)) {
      elapsed = 0;
    }
    if ((elapsed > (this.delay_ticks + this.max_extrapolation))) {
      elapsed = (this.delay_ticks + this.max_extrapolation);
    }
    let target: number = ((this.newest + elapsed) - this.delay_ticks);
    let error: number = (target - this.render_tick);
    let abs_error: number = error;
    if ((abs_error < 0)) {
      abs_error = (0 - abs_error);
    }
    if ((this.render_tick < 0)) {
      this.render_tick = target;
      if ((this.render_tick < 0)) {
        this.render_tick = 0;
      }
    } else {
      if ((abs_error > (this.maximum_delay * 2))) {
        this.render_tick = target;
        if ((this.render_tick < 0)) {
          this.render_tick = 0;
        }
      } else {
        let scale: number = (1 + (error * 0.08));
        if ((scale < 0.85)) {
          scale = 0.85;
        }
        if ((scale > 1.15)) {
          scale = 1.15;
        }
        this.render_tick = (this.render_tick + ((delta_seconds * tick_rate) * scale));
      }
    }
    if ((this.render_tick > (this.newest + this.max_extrapolation))) {
      this.render_tick = (this.newest + this.max_extrapolation);
    }
    return this.render_tick;
  }
}
