import { MultiplayerLab } from "../games/babylon/src/lab.ts";
import { type BodyPort, type BodyState, input } from "../games/babylon/src/contracts.ts";
import { SimulatedLink, profiles } from "../games/babylon/src/transport.ts";
import { RewindHistory, SnapshotView } from "../games/babylon/src/snapshots.ts";

const check = (v: boolean, message: string) => { if (!v) throw new Error(message); };
const equal = (a: unknown,b: unknown) => check(JSON.stringify(a)===JSON.stringify(b),JSON.stringify({a,b}));
const state: BodyState={position:[0,1,0],velocity:[0,0,0]};

/** Call recorder ONLY: intentionally never calculates movement or collisions. */
function recorder() {
  let restores=0,steps=0,replaySteps=0;
  const port: BodyPort={
    capture:()=>state,
    restore:()=>{restores++;return true;},
    simulateTick:(_input,_dt,replay)=>{steps++;if(replay)replaySteps++;return true;},
  };
  return {port,counts:()=>({restores,steps,replaySteps})};
}

Deno.test("Babylon network lab: actual generated core schedules native port calls",()=>{
  const authority=recorder(),prediction=recorder();
  const lab=new MultiplayerLab(authority.port,prediction.port);
  lab.profile=profiles.rough;
  for(let i=0;i<240;i++)lab.tick(input(i%2,0));
  for(let i=0;i<240;i++)lab.tick();
  const m=lab.metrics(),a=authority.counts(),p=prediction.counts();
  check(a.steps===480,"authority must advance once per tick");
  check(p.replaySteps===m.replays && p.replaySteps>0,"real generated replay plans");
  check(p.restores===m.corrections+1,"accepted checkpoints including seed");
  check(m.pending===0 && m.clientAck>=240,"all input acknowledged");
  check(m.inputDrops>0&&m.snapshotDrops>0&&m.discarded>0,"loss and reordering exercised");
  check(m.maxPending<=240 && m.droppedHistory===0,"bounded history");
  check(!!lab.ghostPosition&&!!lab.rewindPosition,"presentation and rewind");
  console.log("BABYLON_PORT_LAB",JSON.stringify(m));
});

Deno.test("Babylon transport: reproducible seed; no duplicate delivery",()=>{
  function run(){
    const link=new SimulatedLink<number>(7), received:number[]=[];
    for(let i=0;i<200;i++){link.send(i,i,profiles.rough);received.push(...link.receive(i));}
    received.push(...link.receive(500));
    check(link.inFlight===0&&link.dropped+received.length===200,"packet accounting");
    check(new Set(received).size===received.length,"no duplicate deliveries");
    return received;
  }
  equal(run(),run());
});

Deno.test("Babylon timeline and rewind: payload interpolation, holes and exact boundaries",()=>{
  const rewind=new RewindHistory();
  rewind.record(10,[1,2,3]);rewind.record(11,[3,4,5]);rewind.record(13,[7,8,9]);
  equal(rewind.sample(10.5),[2,3,4]);equal(rewind.sample(11),[3,4,5]);
  equal(rewind.sample(12.1),undefined);equal(rewind.sample(9.9),undefined);
  const view=new SnapshotView();
  view.receive({tick:10,ack:0,state},0);
  view.receive({tick:12,ack:1,state},50);
  view.receive({tick:11,ack:1,state},60);
  check(!!view.advance(70),"delayed snapshot exists");
  check(view.delayTicks>=6&&Number.isFinite(view.renderTick),"finite adaptive clock");
});
