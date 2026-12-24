// GENERATED - DO NOT EDIT
// module interpolation
/** Scalar interpolation weight. Engine interpolates its own vectors and rotations. */
export class InterpolationService {
  /** Compute clamped blending weight between two timestamps; degenerate interval returns zero. */
  alpha(sample_tick: number, lower_tick: number, upper_tick: number): number {
    if ((upper_tick <= lower_tick)) {
      return 0;
    }
    if ((sample_tick <= lower_tick)) {
      return 0;
    }
    if ((sample_tick >= upper_tick)) {
      return 1;
    }
    return ((sample_tick - lower_tick) / (upper_tick - lower_tick));
  }
}
