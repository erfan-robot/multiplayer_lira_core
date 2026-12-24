import { ReplayCoordinator } from "../../generated/typescript/mimico/index.ts";

/** All operations happen synchronously at a fixed simulation boundary.
 * Engine owns collision shapes, world, movement and full restorable state.
 * False means no mutation occurred. No irreversible effects during a step.
 */
export interface PhysicsPort<Snapshot, Input> {
  restore(snapshot: Snapshot): boolean;
  simulateTick(input: Input, dtSeconds: number, replaying: boolean): boolean;
}
export interface AuthoritySnapshot<S> {
  tick: number;
  ack: number;
  state: S;
}
export interface Command<I> {
  sequence: number;
  payload: I;
}
export class ReplaySession<S,I> {
  readonly core = new ReplayCoordinator();
  constructor(private readonly physics: PhysicsPort<S,I>) {}
  /** Caller validates the schema/payload before entering this method.
   * Do not call concurrently or from network callbacks; queue snapshots for physics ticks.
   */
  accept(snapshot: AuthoritySnapshot<S>): boolean {
    if (this.core.can_accept_snapshot(snapshot.tick,snapshot.ack) !== 1) return false;
    if (!this.physics.restore(snapshot.state)) return false;
    return this.core.commit_snapshot(snapshot.tick,snapshot.ack) === 1;
  }
  /** Commands must be an ascending, validated, immutable history.
   * The input history/transport owns ACK pruning and retention.
   */
  advance(pending: readonly Command<I>[], dtSeconds: number): number {
    if (!Number.isFinite(dtSeconds) || dtSeconds <= 0) throw Error("Invalid fixed timestep");
    const payloads = new Map<number,I>();
    let previous = -1;
    for (const command of pending) {
      if (!Number.isSafeInteger(command.sequence) || command.sequence <= previous) throw Error("Expected strictly ascending unique input sequence");
      previous = command.sequence;
      payloads.set(command.sequence,command.payload);
    }
    let count = 0;
    for (const sequence of this.core.plan_steps([...payloads.keys()])) {
      if (!this.physics.simulateTick(payloads.get(sequence)!,dtSeconds,this.core.is_replay(sequence)===1)) break;
      if (this.core.complete_step(sequence)!==1) throw Error("Replay frontier changed during native simulation");
      count++;
    }
    return count;
  }
}
