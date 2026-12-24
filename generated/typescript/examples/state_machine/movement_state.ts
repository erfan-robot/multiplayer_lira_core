// GENERATED - DO NOT EDIT
// module movement_state
/** Illustrative idle/moving state machine, not original game movement. */
export class MovementStateMachine {
  state: number = 0;
  /** Illustrative idle/moving state machine, not original game movement. */
  update(moving: number): number {
    if ((moving === 1)) {
      this.state = 1;
      return this.state;
    }
    this.state = 0;
    return this.state;
  }
}
