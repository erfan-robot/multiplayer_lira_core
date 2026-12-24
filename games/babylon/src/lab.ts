import { ClientInputPort, ServerInputPort } from "../../../adapters/typescript/input_ports.ts";
import { ReplaySession, type Command } from "../../../adapters/typescript/replay_session.ts";
import { type BodyPort, type PlayerInput, type BodyState, type Vec3, DT, TICK_RATE, neutral, distance } from "./contracts.ts";
import { SimulatedLink, profiles, type NetworkProfile } from "./transport.ts";
import { SnapshotView, RewindHistory, type Snapshot } from "./snapshots.ts";

/** One fixed-tick laboratory: independent native authority and prediction worlds.
 * Called from the main simulation loop; no replay is run from packet callbacks. */
export class MultiplayerLab {
  readonly history = new ClientInputPort<PlayerInput>();
  readonly queue = new ServerInputPort<PlayerInput>(neutral);
  readonly session: ReplaySession<BodyState, PlayerInput>;
  readonly view = new SnapshotView();
  readonly rewind = new RewindHistory();
  readonly uplink = new SimulatedLink<Command<PlayerInput>[]>(0x7ab5);
  readonly downlink = new SimulatedLink<Snapshot>(0x2f19);
  profile: NetworkProfile = profiles.wifi;
  tickNumber = 0;
  sequence = 0;
  correctionCount = 0;
  replayed = 0;
  discarded = 0;
  maxPending = 0;
  correctionDistance = 0;
  maxCorrection = 0;
  exact = 0;
  held = 0;
  neutralTicks = 0;
  stalled = false;
  ghostPosition?: Vec3;
  rewindPosition?: Vec3;

  constructor(readonly authority: BodyPort, readonly prediction: BodyPort) {
    this.session = new ReplaySession({
      restore: state => prediction.restore(state),
      simulateTick: (command, dt, replaying) => {
        const ok = prediction.simulateTick(command, dt, replaying);
        if (!ok) throw new Error("Native prediction step failed.");
        if (replaying) this.replayed++;
        return ok;
      },
    });
    const seed: Snapshot = { tick: 0, ack: 0, state: authority.capture() };
    if (!this.session.accept(seed)) throw new Error("Initial checkpoint failed.");
    this.view.receive(seed, 0);
    this.rewind.record(0, seed.state.position);
  }

  private accept(s: Snapshot): void {
    if (this.session.core.can_accept_snapshot(s.tick,s.ack) !== 1) { this.discarded++; return; }
    if (this.history.needsResync(s.ack)) { this.stalled = true; return; }
    const before = this.prediction.capture().position;
    if (!this.session.accept(s)) throw new Error("Native snapshot restore failed.");
    this.history.acknowledge(s.ack);
    this.stalled = false;
    this.correctionCount++;
    this.correctionDistance = distance(before,s.state.position); // raw rollback, not visual error
    this.maxCorrection = Math.max(this.maxCorrection,this.correctionDistance);
  }

  /** Undefined input stops sampling (useful when draining the network for tests). */
  tick(command?: PlayerInput): void {
    const tick = ++this.tickNumber;
    const now = tick * 1000 / TICK_RATE;
    if (command && this.history.core.pending.length < 240) {
      this.sequence = Math.max(this.sequence + 1, this.history.core.last_ack + 1);
      if (!this.history.append({ sequence: this.sequence, payload: command })) throw new Error("Local input rejected.");
    }
    if (tick % 2 === 0 && this.history.core.pending.length) this.uplink.send(tick,this.history.batch(),this.profile);
    for (const batch of this.uplink.receive(tick)) this.queue.submit(batch);
    const decision = this.queue.consume();
    if (decision.mode === 1) this.exact++;
    if (decision.mode === 2) this.held++;
    if (decision.mode === 3) this.neutralTicks++;
    if (!this.authority.simulateTick(decision.payload, DT, false)) throw new Error("Native authority step failed.");
    const state = this.authority.capture();
    this.rewind.record(tick,state.position);
    if (tick % 3 === 0) this.downlink.send(tick,{tick,ack:decision.sequence,state},this.profile);
    for (const snapshot of this.downlink.receive(tick)) {
      this.view.receive(snapshot,now);
      this.accept(snapshot);
    }
    if (!this.stalled) this.session.advance(this.history.pending(),DT);
    this.maxPending = Math.max(this.maxPending,this.history.core.pending.length);
    this.ghostPosition = this.view.advance(now);
    // Approximate perceived server history: RTT + interpolation delay, limited
    // to half a second. Only a diagnostic marker, not a validated hit request.
    const rewindTicks = Math.min(30,2*this.profile.latencyMs*TICK_RATE/1000 + this.view.delayTicks);
    this.rewindPosition = this.rewind.sample(tick-rewindTicks);
  }

  metrics() {
    return {
      tick: this.tickNumber, ack: this.queue.core.ack, clientAck: this.history.core.last_ack,
      predicted: this.session.core.last_predicted, pending: this.history.core.pending.length,
      maxPending: this.maxPending, inputDrops: this.uplink.dropped, snapshotDrops: this.downlink.dropped,
      inputPackets: this.uplink.sent, snapshotPackets: this.downlink.sent, corrections: this.correctionCount,
      replays: this.replayed, discarded: this.discarded, exact: this.exact, held: this.held,
      neutral: this.neutralTicks, skipped: this.queue.core.skipped, missing: this.queue.core.missing,
      droppedHistory: this.history.core.dropped_history, stalled: this.stalled,
      delayTicks: this.view.delayTicks, jitterTicks: this.view.jitterTicks,
      lastRollbackDistance: this.correctionDistance, maxRollbackDistance: this.maxCorrection,
      currentDistance: distance(this.authority.capture().position,this.prediction.capture().position),
      authorityPosition: this.authority.capture().position, predictedPosition: this.prediction.capture().position,
    };
  }
}
