// GENERATED - DO NOT EDIT
// module reconciliation
/** Sequence and replay eligibility; not a full replay driver. */
export class ReconciliationService {
  last_ack: number = 0;
  /** Sequence and replay eligibility; not a full replay driver. */
  accept_ack(sequence: number): number {
    if ((sequence <= this.last_ack)) {
      return 0;
    }
    this.last_ack = sequence;
    return 1;
  }
  /** Sequence and replay eligibility; not a full replay driver. */
  should_replay(sequence: number): number {
    if ((sequence > this.last_ack)) {
      return 1;
    }
    return 0;
  }
}
