# GENERATED - DO NOT EDIT
extends RefCounted

const ReplayCoordinator = preload("prediction/replay_coordinator.gd")
const SnapshotTimeline = preload("snapshots/snapshot_timeline.gd")
const RewindGuard = preload("lag_compensation/rewind_guard.gd")
const InterpolationService = preload("snapshots/interpolation.gd")
const ServerInputQueue = preload("input/server_input_queue.gd")
const ClientInputHistory = preload("input/client_history.gd")
const RewindPlanner = preload("lag_compensation/rewind_plan.gd")
const AdaptiveSnapshotClock = preload("snapshots/snapshot_clock.gd")
