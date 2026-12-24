# GENERATED - DO NOT EDIT
# Lira IR v1 | module: interpolation
extends RefCounted

## Scalar interpolation weight. Engine interpolates its own vectors and rotations.

## Compute clamped blending weight between two timestamps; degenerate interval returns zero.
func alpha(sample_tick: float, lower_tick: float, upper_tick: float) -> float:
	if (upper_tick <= lower_tick):
		return 0.0
	if (sample_tick <= lower_tick):
		return 0.0
	if (sample_tick >= upper_tick):
		return 1.0
	return ((sample_tick - lower_tick) / (upper_tick - lower_tick))
