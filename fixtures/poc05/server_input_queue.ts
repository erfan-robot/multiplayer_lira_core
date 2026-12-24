// GENERATED - DO NOT EDIT
// module server_input_queue
function _lira_at<T>(xs: readonly T[], i: number): T {
  if (!Number.isInteger(i) || i < 0 || i >= xs.length) throw new RangeError("list index " + i + " is out of range");
  return xs[i];
}

/** Server jitter buffer over validated sequence IDs; payloads are owned by the native adapter. */
export class ServerInputQueue {
  ack: number = 0;
  pending: number[] = [];
  missing: number = 0;
  rejected: number = 0;
  duplicates: number = 0;
  skipped: number = 0;
  startup_ticks: number = 2;
  hold_ticks: number = 6;
  max_backlog: number = 12;
  latest: number = 0;
  started: number = 0;
  warmup: number = 0;
  starved: number = 0;
  last_sequence: number = 0;
  /** Accept at most ten commands, using -1 as the adapter invalid-frame marker. Returns accepted indices in the submitted batch. */
  submit_batch(sequences: number[]): number[] {
    let accepted: number[] = [];
    if ((sequences.length > 10)) {
      this.rejected = (this.rejected + 1);
      return accepted;
    }
    let i: number = 0;
    while ((i < sequences.length)) {
      let sequence: number = _lira_at(sequences, i);
      if ((sequence < 0)) {
        this.rejected = (this.rejected + 1);
      } else {
        if ((sequence > 2147483647)) {
          this.rejected = (this.rejected + 1);
        } else {
          if ((sequence <= this.ack)) {
            this.duplicates = (this.duplicates + 1);
          } else {
            if (this.pending.includes(sequence)) {
              this.duplicates = (this.duplicates + 1);
            } else {
              if ((sequence > (this.ack + 120))) {
                this.rejected = (this.rejected + 1);
              } else {
                this.pending.push(sequence);
                accepted.push(i);
                if ((sequence > this.latest)) {
                  this.latest = sequence;
                }
              }
            }
          }
        }
      }
      i = (i + 1);
    }
    return accepted;
  }
  /** Return [mode, ack, last_sequence]: 0 warmup, 1 exact, 2 held, 3 neutral. One decision per server tick. Updates counters and pending IDs. */
  consume(): number[] {
    let decision: number[] = [];
    if ((this.started === 0)) {
      if ((this.pending.length === 0)) {
        decision.push(0);
        decision.push(this.ack);
        decision.push(this.last_sequence);
        return decision;
      }
      if ((this.warmup < this.startup_ticks)) {
        this.warmup = (this.warmup + 1);
        decision.push(0);
        decision.push(this.ack);
        decision.push(this.last_sequence);
        return decision;
      }
      this.started = 1;
    }
    if (((this.latest - this.ack) > this.max_backlog)) {
      if ((this.pending.length > 0)) {
        let threshold: number = this.startup_ticks;
        if ((threshold < 1)) {
          threshold = 1;
        }
        let cutoff: number = (this.latest - threshold);
        let selected: number = this.latest;
        let i: number = 0;
        while ((i < this.pending.length)) {
          let candidate: number = _lira_at(this.pending, i);
          if ((candidate >= cutoff)) {
            if ((candidate < selected)) {
              selected = candidate;
            }
          }
          i = (i + 1);
        }
        this.skipped = (((this.skipped + selected) - this.ack) - 1);
        this.ack = (selected - 1);
      }
    }
    let next_sequence: number = (this.ack + 1);
    let exact: number = 0;
    if (this.pending.includes(next_sequence)) {
      this.last_sequence = next_sequence;
      this.ack = next_sequence;
      this.starved = 0;
      exact = 1;
    } else {
      this.missing = (this.missing + 1);
      this.starved = (this.starved + 1);
      if ((this.pending.length > 0)) {
        this.ack = next_sequence;
      } else {
        if ((this.starved <= this.hold_ticks)) {
          this.ack = next_sequence;
        }
      }
    }
    let retained: number[] = [];
    let j: number = 0;
    while ((j < this.pending.length)) {
      if ((_lira_at(this.pending, j) > this.ack)) {
        retained.push(_lira_at(this.pending, j));
      }
      j = (j + 1);
    }
    this.pending = retained;
    if ((exact === 1)) {
      decision.push(1);
    } else {
      if ((this.starved <= this.hold_ticks)) {
        decision.push(2);
      } else {
        decision.push(3);
      }
    }
    decision.push(this.ack);
    decision.push(this.last_sequence);
    return decision;
  }
  /** Reset the queue and hold the checkpoint input until normal consumption begins. */
  resume_from_checkpoint(sequence: number): void {
    this.ack = sequence;
    this.last_sequence = sequence;
    this.latest = sequence;
    this.started = 0;
    this.warmup = 0;
    this.starved = 0;
    this.missing = 0;
    this.rejected = 0;
    this.duplicates = 0;
    this.skipped = 0;
    let empty: number[] = [];
    this.pending = empty;
  }
}
