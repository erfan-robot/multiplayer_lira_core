// GENERATED - DO NOT EDIT
// module input_queue
/** Sequence admission rules from MimicoInputQueue; no payload storage. */
export class InputQueue {
  ack: number = 0;
  duplicates: number = 0;
  rejected: number = 0;
  /** Sequence admission rules from MimicoInputQueue; no payload storage. */
  submit_sequence(sequence: number, already_pending: number): number {
    if ((sequence <= this.ack)) {
      this.duplicates = (this.duplicates + 1);
      return 0;
    }
    if ((already_pending === 1)) {
      this.duplicates = (this.duplicates + 1);
      return 0;
    }
    if ((sequence > (this.ack + 120))) {
      this.rejected = (this.rejected + 1);
      return 0;
    }
    return 1;
  }
}
