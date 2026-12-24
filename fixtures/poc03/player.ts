// GENERATED - DO NOT EDIT
/** Example generation and teleport identity guard for rewind history. */
// module player
export class PlayerEntity {
  generation: number = 0;
  teleport_id: number = 0;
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
