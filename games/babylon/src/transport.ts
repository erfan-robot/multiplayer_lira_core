/** Deterministic in-process transport impairment; deliberately not sockets. */
export interface NetworkProfile {
  readonly latencyMs: number; // one-way
  readonly jitterMs: number;
  readonly loss: number; // 0..1
}
export const profiles = {
  local: { latencyMs: 16, jitterMs: 0, loss: 0 },
  wifi: { latencyMs: 85, jitterMs: 45, loss: 0.1 },
  rough: { latencyMs: 150, jitterMs: 90, loss: 0.22 },
} satisfies Record<string, NetworkProfile>;
type Packet<T> = { delivery: number; order: number; payload: T };
export class SimulatedLink<T> {
  private state: number;
  private order = 0;
  private packets: Packet<T>[] = [];
  sent = 0;
  dropped = 0;
  delivered = 0;
  constructor(seed: number) { this.state = seed >>> 0 || 1; }
  private random(): number {
    let n = this.state;
    n ^= n << 13; n ^= n >>> 17; n ^= n << 5;
    this.state = n >>> 0;
    return this.state / 4294967296;
  }
  send(tick: number, payload: T, p: NetworkProfile): void {
    this.sent++;
    if (this.random() < p.loss) { this.dropped++; return; }
    const delay = Math.max(1, Math.round((p.latencyMs + (2*this.random()-1)*p.jitterMs) * 60/1000));
    this.packets.push({ delivery: tick + delay, order: this.order++, payload });
  }
  receive(tick: number): T[] {
    const ready = this.packets.filter(p => p.delivery <= tick);
    this.packets = this.packets.filter(p => p.delivery > tick);
    // Newer packets arriving in the same tick may be delivered first.
    ready.sort((a,b) => a.delivery-b.delivery || b.order-a.order);
    this.delivered += ready.length;
    return ready.map(p => p.payload);
  }
  get inFlight(): number { return this.packets.length; }
}
