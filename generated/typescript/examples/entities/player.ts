// GENERATED - DO NOT EDIT
// module player
/** Example generation and teleport identity guard for rewind history. */
export class PlayerEntity {
  generation: number = 0;
  teleport_id: number = 0;
  /** Example generation and teleport identity guard for rewind history. */
  matches_identity(generation: number, teleport_id: number): number {
    if ((generation !== this.generation)) {
      return 0;
    }
    if ((teleport_id !== this.teleport_id)) {
      return 0;
    }
    return 1;
  }
}
