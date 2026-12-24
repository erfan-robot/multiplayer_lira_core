import { NullEngine, type HavokPlugin } from "@babylonjs/core";
import { createArena } from "./arena.ts";
import { DT, input, distance } from "./contracts.ts";
import { MultiplayerLab } from "./lab.ts";
import { profiles } from "./transport.ts";

export interface NativeSmokeResult {
  ok: boolean;
  checks: { name: string; ok: boolean; details?: string }[];
  metrics?: ReturnType<MultiplayerLab["metrics"]>;
}

/** Runs against actual Havok with NullEngine: rendering is not required.
 * Shared by the browser and the Deno CLI. No substitute physics implementation. */
export function nativeSmoke(havok: ConstructorParameters<typeof HavokPlugin>[1]): NativeSmokeResult {
  const checks: NativeSmokeResult["checks"] = [];
  const check = (name: string, ok: boolean, details?: string) => checks.push({name,ok,details});
  const engine = new NullEngine();
  let first: ReturnType<typeof createArena> | undefined;
  let second: ReturnType<typeof createArena> | undefined;
  let metrics: NativeSmokeResult["metrics"];
  try {
    first = createArena(engine,havok);
    second = createArena(engine,havok);
    const body = first.character;
    const start = body.capture();
    for(let i=0;i<180;i++) body.simulateTick(input(1,0), DT, false);
    const end=body.capture();
    check("Native Havok floor stops gravity",end.position[1]>0.3 && end.position[1]<1.4,JSON.stringify(end.position));
    check("Native Havok obstacle blocks horizontal movement",end.position[0]>0 && end.position[0]<2.5,JSON.stringify(end.position));
    check("Native checkpoint restore",body.restore(start) && distance(start.position,body.capture().position)<0.001);
    const lab = new MultiplayerLab(first.character,second.character);
    lab.profile=profiles.rough;
    for(let t=0;t<240;t++) {
      lab.tick(t<80?input(1,0):t<160?input(0,1):input(-1,0,true));
    }
    // Stop creating new input; retransmit pending commands and let the native
    // peers settle. No forced final snapshot, so this tests actual packet flow.
    for(let t=0;t<240;t++) lab.tick();
    metrics=lab.metrics();
    check("Input loss and snapshot loss exercised",metrics.inputDrops>0 && metrics.snapshotDrops>0);
    check("Native prediction and replay exercised",metrics.replays>0 && metrics.corrections>0 && metrics.exact>0);
    check("All sampled input acknowledged",metrics.pending===0 && metrics.clientAck>=240);
    check("Bounded history",metrics.maxPending<=240 && metrics.droppedHistory===0);
    check("Predicted body converges after drain",metrics.currentDistance<0.25,JSON.stringify(metrics.currentDistance));
    check("Snapshot interpolation and rewind active",!!lab.ghostPosition && !!lab.rewindPosition);
  } catch(error) {
    check("Native smoke completed",false,String(error));
  } finally {
    first?.dispose();second?.dispose();engine.dispose();
  }
  return {ok:checks.length>0 && checks.every(c=>c.ok), checks, metrics};
}
