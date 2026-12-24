// GENERATED - DO NOT EDIT
// module replay_coordinator
function _lira_at<T>(xs: readonly T[], i: number): T {
  if (!Number.isInteger(i) || i < 0 || i >= xs.length) throw new RangeError("list index " + i + " is out of range");
  return xs[i];
}

/** Owns the authoritative tick and prediction frontier. Call only at the simulation boundary. */
export class ReplayCoordinator {
  last_authority_tick: number = -1;
  last_ack: number = 0;
  last_predicted: number = 0;
  initialized: number = 0;
  replay_frontier: number = 0;
  /** Check monotonic server tick and non-regressing ACK before restoring a validated native snapshot. */
  can_accept_snapshot(tick: number, ack: number): number {
    if ((tick <= this.last_authority_tick)) {
      return 0;
    }
    if ((ack < this.last_ack)) {
      return 0;
    }
    return 1;
  }
  /** Commit metadata only after the native restore succeeds. Reset the prediction frontier to the acknowledged sequence. */
  commit_snapshot(tick: number, ack: number): number {
    if ((tick <= this.last_authority_tick)) {
      return 0;
    }
    if ((ack < this.last_ack)) {
      return 0;
    }
    this.replay_frontier = this.last_predicted;
    this.last_authority_tick = tick;
    this.last_ack = ack;
    this.last_predicted = ack;
    this.initialized = 1;
    return 1;
  }
  /** Select outstanding sequences in ascending input order. Do not advance the frontier until a native simulation step succeeds. */
  plan_steps(pending: number[]): number[] {
    let result: number[] = [];
    if ((this.initialized === 0)) {
      return result;
    }
    let frontier: number = this.last_predicted;
    let i: number = 0;
    while ((i < pending.length)) {
      if ((_lira_at(pending, i) > frontier)) {
        result.push(_lira_at(pending, i));
        frontier = _lira_at(pending, i);
      }
      i = (i + 1);
    }
    return result;
  }
  /** Identify previously predicted commands after a correction, for diagnostics; simulation must not emit irreversible effects. */
  is_replay(sequence: number): number {
    if ((sequence <= this.replay_frontier)) {
      return 1;
    }
    return 0;
  }
  /** Advance the frontier after one successfully applied input. */
  complete_step(sequence: number): number {
    if ((this.initialized === 0)) {
      return 0;
    }
    if ((sequence <= this.last_predicted)) {
      return 0;
    }
    this.last_predicted = sequence;
    return 1;
  }
  /** Reset the metadata for a new session. */
  reset_values(): void {
    this.last_authority_tick = -1;
    this.last_ack = 0;
    this.last_predicted = 0;
    this.initialized = 0;
    this.replay_frontier = 0;
  }
}
