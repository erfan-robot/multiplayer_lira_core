import { Engine, NullEngine, Color3 } from "@babylonjs/core";
import HavokPhysics from "@babylonjs/havok";
import havokWasmUrl from "@babylonjs/havok/lib/esm/HavokPhysics.wasm?url";
import manifest from "../../../generated/manifest.json";
import { createArena, marker, moveMarker, type Arena } from "./arena.ts";
import { MultiplayerLab } from "./lab.ts";
import { profiles, type NetworkProfile } from "./transport.ts";
import { input, DT } from "./contracts.ts";
import { nativeSmoke, type NativeSmokeResult } from "./native-smoke.ts";
import "./style.css";

const element = <T extends HTMLElement = HTMLElement>(id: string) => {
  const found=document.getElementById(id);
  if (!found) throw new Error("Missing UI element "+id);
  return found as T;
};
const set = (id: string, value: string|number) => { element(id).textContent=String(value); };
const canvas=element<HTMLCanvasElement>("arena");
const profileSelect=element<HTMLSelectElement>("profile");
const pauseButton=element<HTMLButtonElement>("pause");
const resetButton=element<HTMLButtonElement>("reset");
const smokeButton=element<HTMLButtonElement>("smoke");
const exportButton=element<HTMLButtonElement>("export");
const keys=new Set<string>();
const gameKeys=new Set(["KeyW","KeyA","KeyS","KeyD","ArrowUp","ArrowLeft","ArrowDown","ArrowRight","ShiftLeft","ShiftRight"]);
window.addEventListener("keydown",event=>{
  if(gameKeys.has(event.code) && !["SELECT","INPUT","BUTTON"].includes((event.target as HTMLElement)?.tagName)){
    event.preventDefault();keys.add(event.code);
  }
});
window.addEventListener("keyup",event=>keys.delete(event.code));
window.addEventListener("blur",()=>keys.clear());
canvas.addEventListener("pointerdown",()=>canvas.focus());
const pressed=(...codes:string[])=>codes.some(c=>keys.has(c));
function sampleInput(){
  return input(Number(pressed("KeyD","ArrowRight"))-Number(pressed("KeyA","ArrowLeft")),
    Number(pressed("KeyW","ArrowUp"))-Number(pressed("KeyS","ArrowDown")),
    pressed("ShiftLeft","ShiftRight"));
}
let engine: Engine | undefined;
let serverEngine: NullEngine | undefined;
let authority: Arena | undefined;
let prediction: Arena | undefined;
let lab: MultiplayerLab | undefined;
let smokeResult: NativeSmokeResult | undefined;
let paused=false;
let accumulator=0;
let fatal: string|undefined;
let profile: NetworkProfile=profiles.wifi;
let visuals: ReturnType<typeof marker>[]=[];
function profileChanged(){
  profile=profiles[profileSelect.value as keyof typeof profiles]??profiles.wifi;
  if(lab)lab.profile=profile;
  set("profile-info",`Einweg ${profile.latencyMs} ms · Jitter ±${profile.jitterMs} ms · ${Math.round(profile.loss*100)} % Verlust. In-Process-Simulation.`);
}
profileSelect.addEventListener("change",()=>{profileChanged();canvas.focus();});
function display(){
  if(!lab)return;
  const m=lab.metrics();
  set("tick","Tick "+m.tick);set("ack",m.ack);set("predicted",m.predicted);
  set("pending",m.pending);set("replays",m.replays);set("corrections",m.corrections);
  set("rollback",m.lastRollbackDistance.toFixed(2)+" m");
  set("input-drops",m.inputDrops+" / "+m.inputPackets);set("snapshot-drops",m.snapshotDrops+" / "+m.snapshotPackets);
  set("hold-skip",m.held+" / "+m.skipped);set("delay",Math.round(m.delayTicks*1000/60)+" ms");
  set("jitter",m.jitterTicks.toFixed(2));set("discarded",m.discarded);
  if(!fatal)set("status",m.stalled?"Warte auf ACK zur Resynchronisation":paused?"Pausiert":"Havok aktiv · 60 Hz");
  moveMarker(visuals[0],m.predictedPosition);
  moveMarker(visuals[1],m.authorityPosition);
  moveMarker(visuals[2],lab.ghostPosition);
  moveMarker(visuals[3],lab.rewindPosition);
}
for(const button of [pauseButton,resetButton,smokeButton,exportButton])button.disabled=true;
async function main(){
  const havok=await HavokPhysics({locateFile:()=>havokWasmUrl});
  engine=new Engine(canvas,true);
  serverEngine=new NullEngine();
  function restart(){
    authority?.dispose();prediction?.dispose();
    authority=createArena(serverEngine!,havok);prediction=createArena(engine!,havok);
    lab=new MultiplayerLab(authority.character,prediction.character);
    lab.profile=profile;
    const scene=prediction.scene;
    visuals=[
      marker(scene,"prediction",new Color3(0.35,0.93,0.70)),
      marker(scene,"authority",new Color3(0.71,0.63,0.98),0.60,1.08),
      marker(scene,"delayed",new Color3(0.98,0.67,0.34),0.48,1.16),
      marker(scene,"rewind",new Color3(0.35,0.69,1),0.42,0.78),
    ];
    accumulator=0;paused=false;fatal=undefined;pauseButton.textContent="Pause";keys.clear();display();
  }
  profileChanged();restart();
  set("revision",`Lira ${String(manifest.liraRevision).slice(0,9)} · Babylon 9.40.0 / Havok 1.3.14`);
  for(const button of [pauseButton,resetButton,smokeButton,exportButton])button.disabled=false;
  pauseButton.addEventListener("click",()=>{
    if(fatal)return;
    paused=!paused;accumulator=0;keys.clear();
    pauseButton.textContent=paused?"Fortsetzen":"Pause";display();canvas.focus();
  });
  resetButton.addEventListener("click",()=>{restart();canvas.focus();});
  smokeButton.addEventListener("click",async()=>{
    paused=true;accumulator=0;keys.clear();pauseButton.textContent="Fortsetzen";
    smokeButton.disabled=true;set("smoke-result","Native Tests laufen …");
    await new Promise(resolve=>setTimeout(resolve,30));
    try{
      smokeResult=nativeSmoke(havok);
      const failures=smokeResult.checks.filter(c=>!c.ok);
      set("smoke-result",smokeResult.ok?`${smokeResult.checks.length}/${smokeResult.checks.length} native Checks bestanden.`:failures.map(c=>c.name+": "+(c.details??"fehlgeschlagen")).join(" · "));
      element("smoke-result").className=smokeResult.ok?"help ok":"help fail";
    }catch(error){set("smoke-result",String(error));}
    finally{smokeButton.disabled=false;display();}
  });
  exportButton.addEventListener("click",()=>{
    const report={liraRevision:manifest.liraRevision,buildKind:manifest.buildKind,
      babylonVersion:"9.40.0",havokVersion:"1.3.14",transport:"in-process seeded delay/loss",
      nativeSmoke:smokeResult??null,metrics:lab?.metrics(),fatal: fatal??null};
    const url=URL.createObjectURL(new Blob([JSON.stringify(report,null,2)],{type:"application/json"}));
    const a=document.createElement("a");a.href=url;a.download="babylon-browser-report.json";a.click();
    setTimeout(()=>URL.revokeObjectURL(url),1000);
  });
  engine.runRenderLoop(()=>{
    if(!paused&&!fatal&&lab){
      accumulator+=Math.min(engine!.getDeltaTime()/1000,0.1);
      try {
        let steps=0;
        while(accumulator>=DT && steps++<6){lab.tick(sampleInput());accumulator-=DT;}
        // Don't simulate a large backlog when the tab is suspended.
        if(steps>6)accumulator=0;
      }catch(error){fatal=String(error);paused=true;set("status","Simulation gestoppt: "+fatal);}
    }
    display();prediction?.render();
  });
  window.addEventListener("resize",()=>engine?.resize());
  document.addEventListener("visibilitychange",()=>{keys.clear();accumulator=0;});
  canvas.focus();
}
main().catch(error=>{fatal=String(error);set("status","Initialisierung fehlgeschlagen: "+fatal);element("status").classList.add("fail");console.error(error);});
