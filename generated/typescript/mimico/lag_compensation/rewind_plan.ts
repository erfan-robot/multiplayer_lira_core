// GENERATED - DO NOT EDIT
// module rewind_plan
function _lira_at<T>(xs: readonly T[], i: number): T {
  if (!Number.isInteger(i) || i < 0 || i >= xs.length) throw new RangeError("list index " + i + " is out of range");
  return xs[i];
}

/** Historical tick sampling equivalent to the original floor/ceil availability check. */
export class RewindPlanner {
  /** For sorted unique retained ticks and a millitick timestamp, return the exact pair or adjacent tick pair. Missing ticks or out-of-range requests return an empty list. */
  sample_ticks(ticks: number[], request_milli: number): number[] {
    let result: number[] = [];
    if ((ticks.length === 0)) {
      return result;
    }
    if ((request_milli < 0)) {
      return result;
    }
    let i: number = 0;
    let previous: number = -1;
    while ((i < ticks.length)) {
      let tick: number = _lira_at(ticks, i);
      if (((tick * 1000) === request_milli)) {
        result.push(tick);
        result.push(tick);
        return result;
      }
      if (((tick * 1000) > request_milli)) {
        if ((previous >= 0)) {
          if ((tick === (previous + 1))) {
            result.push(previous);
            result.push(tick);
          }
        }
        return result;
      }
      previous = tick;
      i = (i + 1);
    }
    return result;
  }
}
