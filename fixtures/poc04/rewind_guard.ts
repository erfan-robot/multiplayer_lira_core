// GENERATED - DO NOT EDIT
// module rewind_guard
/** Rewind availability and discontinuity guards; world history and queries remain native. */
export class RewindGuard {
  /** Check whether a historical render tick lies inside a retained time window. */
  can_sample(request_milli: number, oldest_tick: number, newest_tick: number): number {
    if ((oldest_tick < 0)) {
      return 0;
    }
    if ((newest_tick < oldest_tick)) {
      return 0;
    }
    if ((request_milli < (oldest_tick * 1000))) {
      return 0;
    }
    if ((request_milli > (newest_tick * 1000))) {
      return 0;
    }
    return 1;
  }
  /** Reject interpolation across generation or teleport changes. */
  can_interpolate(old_generation: number, old_teleport: number, next_generation: number, next_teleport: number): number {
    if ((old_generation !== next_generation)) {
      return 0;
    }
    if ((old_teleport !== next_teleport)) {
      return 0;
    }
    return 1;
  }
}
