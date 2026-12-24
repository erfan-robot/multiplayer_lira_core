// GENERATED - DO NOT EDIT
// module snapshot_timeline
function _lira_at<T>(xs: readonly T[], i: number): T {
  if (!Number.isInteger(i) || i < 0 || i >= xs.length) throw new RangeError("list index " + i + " is out of range");
  return xs[i];
}

/** Sorted bounded snapshot tick index; native payload stores prune to the retained ticks. */
export class SnapshotTimeline {
  ticks: number[] = [];
  capacity: number = 90;
  /** Insert a unique nonnegative tick in sorted order and retain at most capacity entries (minimum two). */
  insert_tick(tick: number): number {
    if ((tick < 0)) {
      return 0;
    }
    if (this.ticks.includes(tick)) {
      return 0;
    }
    let next_ticks: number[] = [];
    let inserted: number = 0;
    let i: number = 0;
    while ((i < this.ticks.length)) {
      if ((inserted === 0)) {
        if ((tick < _lira_at(this.ticks, i))) {
          next_ticks.push(tick);
          inserted = 1;
        }
      }
      next_ticks.push(_lira_at(this.ticks, i));
      i = (i + 1);
    }
    if ((inserted === 0)) {
      next_ticks.push(tick);
    }
    let limit: number = this.capacity;
    if ((limit < 2)) {
      limit = 2;
    }
    if ((next_ticks.length > limit)) {
      next_ticks = next_ticks.slice((next_ticks.length - limit));
    }
    this.ticks = next_ticks;
    return 1;
  }
  /** Find the lower/upper ticks around a render time in thousandths of one tick. Clamp to available endpoints. */
  bracket(render_tick_milli: number): number[] {
    let result: number[] = [];
    if ((this.ticks.length === 0)) {
      return result;
    }
    let lower: number = _lira_at(this.ticks, 0);
    let i: number = 0;
    while ((i < this.ticks.length)) {
      let tick: number = _lira_at(this.ticks, i);
      if (((tick * 1000) >= render_tick_milli)) {
        if (((tick * 1000) === render_tick_milli)) {
          lower = tick;
        }
        result.push(lower);
        result.push(tick);
        return result;
      }
      lower = tick;
      i = (i + 1);
    }
    result.push(lower);
    result.push(lower);
    return result;
  }
}
