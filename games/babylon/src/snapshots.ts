import { AdaptiveSnapshotClock, SnapshotTimeline, InterpolationService, RewindGuard, RewindPlanner } from "../../../generated/typescript/mimico/index.ts";
import { mix, DT, TICK_RATE, type Vec3, type BodyState } from "./contracts.ts";
import type { AuthoritySnapshot } from "../../../adapters/typescript/replay_session.ts";

export type Snapshot = AuthoritySnapshot<BodyState>;
/** Generated code selects the IDs and weight; native code stores/interpolates vectors. */
export class SnapshotView {
  private readonly timeline = new SnapshotTimeline();
  private readonly clock = new AdaptiveSnapshotClock();
  private readonly interpolation = new InterpolationService();
  private readonly frames = new Map<number, Snapshot>();
  get delayTicks(): number { return this.clock.delay_ticks; }
  get jitterTicks(): number { return this.clock.jitter_ticks; }
  get renderTick(): number { return this.clock.render_tick; }
  receive(s: Snapshot, nowMs: number): void {
    if (this.timeline.insert_tick(s.tick) !== 1) return;
    this.frames.set(s.tick, s);
    const keep = new Set(this.timeline.ticks);
    for (const tick of this.frames.keys()) if (!keep.has(tick)) this.frames.delete(tick);
    this.clock.observe(s.tick, nowMs, TICK_RATE);
  }
  advance(nowMs: number): Vec3 | undefined {
    this.clock.advance(nowMs, DT, TICK_RATE, 1-Math.exp(-2*DT));
    const value = this.clock.render_tick;
    const floor = Math.floor(value);
    const pair = this.timeline.bracket(floor*1000 + (floor === value ? 0 : 500));
    if (pair.length !== 2) return undefined;
    const [a,b] = pair;
    return mix(this.frames.get(a)!.state.position, this.frames.get(b)!.state.position, this.interpolation.alpha(value,a,b));
  }
}

/** Server history is for a visual rewind probe only, not a hit-validation API. */
export class RewindHistory {
  private readonly timeline = new SnapshotTimeline();
  private readonly guard = new RewindGuard();
  private readonly planner = new RewindPlanner();
  private readonly interpolation = new InterpolationService();
  private readonly positions = new Map<number, Vec3>();
  constructor() { this.timeline.capacity = 90; }
  record(tick: number, position: Vec3): void {
    if (this.timeline.insert_tick(tick) !== 1) return;
    this.positions.set(tick, position);
    const keep = new Set(this.timeline.ticks);
    for (const old of this.positions.keys()) if (!keep.has(old)) this.positions.delete(old);
  }
  sample(tick: number): Vec3 | undefined {
    if (!Number.isFinite(tick)) return undefined;
    const ticks = this.timeline.ticks;
    if (!ticks.length) return undefined;
    const floor = Math.floor(tick);
    const milli = floor*1000 + (floor === tick ? 0 : 500);
    if (!this.guard.can_sample(milli, ticks[0], ticks[ticks.length-1])) return undefined;
    const pair = this.planner.sample_ticks(ticks, milli);
    if (pair.length !== 2) return undefined;
    const [a,b] = pair;
    return mix(this.positions.get(a)!, this.positions.get(b)!, this.interpolation.alpha(tick,a,b));
  }
}
