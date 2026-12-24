// GENERATED - DO NOT EDIT
/** Illustrative idle/moving state machine, not original game movement. */
// module movement_state
export class MovementStateMachine {
  state: number = 0;
  update(moving: number): number {
    if ((moving === 1)) {
      this.state = 1;
      return this.state;
    }
    this.state = 0;
    return this.state;
  }
}
