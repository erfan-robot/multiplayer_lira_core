// GENERATED - DO NOT EDIT
/** Snapshot age and duplicate admission rules; no interpolation. */
// module snapshot_buffer
export class SnapshotBuffer {
  newest: number = -1;
  max_frames: number = 90;
  insert_tick(tick: number, duplicate: number): number {
    if ((duplicate === 1)) {
      return 0;
    }
    if ((this.newest >= 0)) {
      if ((tick < (this.newest - (this.max_frames * 4)))) {
        return 0;
      }
    }
    if ((tick > this.newest)) {
      this.newest = tick;
    }
    return 1;
  }
}
