// GENERATED - DO NOT EDIT
// module client_history
function _lira_at<T>(xs: readonly T[], i: number): T {
  if (!Number.isInteger(i) || i < 0 || i >= xs.length) throw new RangeError("list index " + i + " is out of range");
  return xs[i];
}

/** Retains bounded unacknowledged IDs and records evicted history for explicit resynchronization. */
export class ClientInputHistory {
  last_ack: number = 0;
  dropped_history: number = 0;
  dropped_through: number = 0;
  highest_sampled: number = 0;
  pending: number[] = [];
  /** Accept strictly ascending IDs, above ACK, with capacity 240. */
  append_sequence(sequence: number): number {
    if ((sequence <= this.last_ack)) {
      return 0;
    }
    if ((sequence <= this.highest_sampled)) {
      return 0;
    }
    if ((sequence > 2147483647)) {
      return 0;
    }
    if ((this.pending.length >= 240)) {
      this.dropped_through = _lira_at(this.pending, 0);
      this.pending = this.pending.slice(1);
      this.dropped_history = (this.dropped_history + 1);
    }
    this.pending.push(sequence);
    this.highest_sampled = sequence;
    return 1;
  }
  /** Remove confirmed input prefix; stale ACKs have no effect. */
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
  /** Return 1 if a snapshot ACK predates the highest locally evicted input; replay cannot reconstruct the missing prefix. */
  needs_resync(ack: number): number {
    if ((ack < this.dropped_through)) {
      return 1;
    }
    return 0;
  }
  /** Preserve original oldest, optional future bridge, and newest batch selection. */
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
  /** Rebase history after an explicit authoritative session checkpoint. */
  resume_from_checkpoint(sequence: number): void {
    this.last_ack = sequence;
    this.highest_sampled = sequence;
    this.dropped_history = 0;
    this.dropped_through = sequence;
    let empty: number[] = [];
    this.pending = empty;
  }
}
