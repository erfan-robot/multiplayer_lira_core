import { ClientInputHistory, ServerInputQueue } from "../../generated/typescript/mimico/index.ts";
import type { Command } from "./replay_session.ts";

const validSequence = (n: unknown): n is number =>
  typeof n === "number" && Number.isInteger(n) && n >= 0 && n <= 2147483647;

/** The native layer owns immutable validated payloads. The Lira core owns all
 * retention, ACK and retransmission selection. Never mutate core fields. */
export class ClientInputPort<I> {
  readonly core = new ClientInputHistory();
  private readonly payloads = new Map<number,I>();
  append(command: Command<I>): boolean {
    if (!validSequence(command.sequence)) return false;
    if (this.core.append_sequence(command.sequence) !== 1) return false;
    this.payloads.set(command.sequence,command.payload);
    this.prune();
    return true;
  }
  acknowledge(ack: number): void {
    if (!validSequence(ack)) throw Error("Invalid ACK");
    this.core.acknowledge(ack);
    this.prune();
  }
  needsResync(ack: number): boolean {
    if (!validSequence(ack)) throw Error("Invalid ACK");
    return this.core.needs_resync(ack) === 1;
  }
  resume(sequence: number): void {
    if (!validSequence(sequence)) throw Error("Invalid checkpoint");
    this.core.resume_from_checkpoint(sequence);
    this.payloads.clear();
  }
  pending(): Command<I>[] {
    return this.core.pending.map(s=>this.command(s));
  }
  batch(): Command<I>[] {
    return this.core.batch_indices().map(i=>this.command(this.core.pending[i]));
  }
  private command(sequence: number): Command<I> {
    if(!this.payloads.has(sequence)) throw Error("Payload/history invariant failed");
    return {sequence,payload:this.payloads.get(sequence)!};
  }
  private prune(): void {
    const keep=new Set(this.core.pending);
    for(const s of this.payloads.keys()) if(!keep.has(s)) this.payloads.delete(s);
  }
}

/** Server decision modes: 0 warmup, 1 exact, 2 held, 3 neutral. The envelope's
 * sequence is the ACK; the payload may come from an earlier confirmed input.
 * A native gameplay driver must apply the envelope sequence, not a stale
 * sequence field inside the payload. This is a fixed-tick queue, not physics.
 */
export interface ServerDecision<I> extends Command<I> {
  mode: number;
  sourceSequence: number;
}

export class ServerInputPort<I> {
  readonly core = new ServerInputQueue();
  private readonly payloads = new Map<number,I>();
  private last: I;
  constructor(private readonly neutral: () => I) { this.last=neutral(); }
  /** Pass null for a raw frame rejected by the native schema/codec. */
  submit(batch: readonly (Command<I>|null)[]): number {
    const ids=batch.map(c=>c && validSequence(c.sequence) ? c.sequence : -1);
    const accepted=this.core.submit_batch(ids);
    for(const index of accepted) {
      const command=batch[index]!;
      this.payloads.set(command.sequence,command.payload);
    }
    return accepted.length;
  }
  resume(command: Command<I>): void {
    if(!validSequence(command.sequence))throw Error("Invalid checkpoint");
    this.core.resume_from_checkpoint(command.sequence);
    this.last=command.payload;
    this.payloads.clear();
  }
  /** Call exactly once per authoritative simulation tick. The driver must
   * successfully apply the returned command; on engine failure resync. */
  consume(): ServerDecision<I> {
    const [mode,sequence,sourceSequence]=this.core.consume();
    if(mode===1) {
      if(!this.payloads.has(sourceSequence))throw Error("Accepted payload missing");
      this.last=this.payloads.get(sourceSequence)!;
    }
    const keep=new Set(this.core.pending);
    for(const s of this.payloads.keys()) if(!keep.has(s)) this.payloads.delete(s);
    return {mode,sequence,sourceSequence,payload:mode===3?this.neutral():this.last};
  }
}
