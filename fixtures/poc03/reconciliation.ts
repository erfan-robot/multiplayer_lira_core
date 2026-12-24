// GENERATED - DO NOT EDIT
/** Sequence and replay eligibility; not a full replay driver. */
// module reconciliation
export class ReconciliationService {
  last_ack: number = 0;
  accept_ack(sequence: number): number {
    if ((sequence <= this.last_ack)) {
      return 0;
    }
    this.last_ack = sequence;
    return 1;
  }
  should_replay(sequence: number): number {
    if ((sequence > this.last_ack)) {
      return 1;
    }
    return 0;
  }
}
