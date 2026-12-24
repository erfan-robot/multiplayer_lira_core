import type { PhysicsPort } from "../../../adapters/typescript/replay_session.ts";

export type Vec3 = readonly [number, number, number];
export type PlayerInput = Readonly<{ x: number; z: number; sprint: boolean }>;
export type BodyState = Readonly<{ position: Vec3; velocity: Vec3 }>;
export interface BodyPort extends PhysicsPort<BodyState, PlayerInput> {
  capture(): BodyState;
}
export const TICK_RATE = 60;
export const DT = 1 / TICK_RATE;
export const neutral = (): PlayerInput => Object.freeze({ x: 0, z: 0, sprint: false });
export function input(x: number, z: number, sprint = false): PlayerInput {
  if (!Number.isFinite(x) || !Number.isFinite(z)) throw new Error("Nonfinite input");
  const scale = Math.max(1, Math.hypot(x, z));
  return Object.freeze({ x: x / scale, z: z / scale, sprint });
}
export function validBody(s: BodyState): boolean {
  return !!s && Array.isArray(s.position) && s.position.length === 3 &&
    Array.isArray(s.velocity) && s.velocity.length === 3 &&
    [...s.position, ...s.velocity].every(Number.isFinite);
}
export function distance(a: Vec3, b: Vec3): number {
  return Math.hypot(a[0]-b[0], a[1]-b[1], a[2]-b[2]);
}
export function mix(a: Vec3, b: Vec3, alpha: number): Vec3 {
  return [a[0]+(b[0]-a[0])*alpha, a[1]+(b[1]-a[1])*alpha, a[2]+(b[2]-a[2])*alpha];
}
