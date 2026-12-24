// GENERATED - DO NOT EDIT
// module snapshot_buffer
/** Snapshot age and duplicate admission rules; no interpolation. */
export class SnapshotBuffer {
  newest: number = -1;
  max_frames: number = 90;
  /** Snapshot age and duplicate admission rules; no interpolation. */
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
