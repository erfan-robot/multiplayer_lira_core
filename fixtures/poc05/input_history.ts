// GENERATED - DO NOT EDIT
// module input_history
function _lira_at<T>(xs: readonly T[], i: number): T {
  if (!Number.isInteger(i) || i < 0 || i >= xs.length) throw new RangeError("list index " + i + " is out of range");
  return xs[i];
}

/** Retains input sequence numbers until authority acknowledgement. */
export class InputHistoryManager {
  last_ack: number = 0;
  dropped_history: number = 0;
  pending: number[] = [];
  /** Append a validated sequence and evict the oldest entry at capacity. */
  append_frame(sequence: number): void {
    if ((this.pending.length >= 240)) {
      this.pending = this.pending.slice(1);
      this.dropped_history = (this.dropped_history + 1);
    }
    this.pending.push(sequence);
  }
  /** Ignore stale ACKs and remove the confirmed prefix. */
  acknowledge(sequence: number): void {
    if ((sequence <= this.last_ack)) {
      return;
    }
    this.last_ack = sequence;
    let count: number = 0;
    while ((count < this.pending.length)) {
      if ((_lira_at(this.pending, count) > sequence)) {
        break;
      }
      count = (count + 1);
    }
    this.pending = this.pending.slice(count);
  }
  /** Select oldest, optional future bridge, and newest unconfirmed entries. */
  batch_indices(): number[] {
    let indices: number[] = [];
    if ((this.pending.length === 0)) {
      return indices;
    }
    indices.push(0);
    if ((this.pending.length > 120)) {
      let i: number = 1;
      while ((i < this.pending.length)) {
        if ((_lira_at(this.pending, i) === (this.last_ack + 120))) {
          indices.push(i);
          break;
        }
        i = (i + 1);
      }
    }
    let start: number = (this.pending.length - (10 - indices.length));
    if ((start < 1)) {
      start = 1;
    }
    while ((start < this.pending.length)) {
      if (!(indices.includes(start))) {
        indices.push(start);
      }
      start = (start + 1);
    }
    return indices;
  }
  /** Clear history and counters. */
  reset_values(): void {
    this.last_ack = 0;
    this.dropped_history = 0;
    let empty: number[] = [];
    this.pending = empty;
  }
}
