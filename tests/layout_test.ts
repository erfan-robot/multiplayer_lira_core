import {createManifest,makeEntrypoints,modulePaths,previousOwnedPaths,validateLayout} from "../compiler/layout.mjs";
const config=JSON.parse(await Deno.readTextFile("portable.config.json"));
const actual=JSON.parse(await Deno.readTextFile("fixtures/poc05/report.json"));
const assert=(condition:boolean,message:string)=>{if(!condition)throw Error(message);};
Deno.test("module layout separates deployable, example and regression packages",()=>{
  validateLayout(config.modules);
  const manifest=createManifest(config.modules,actual.modules,"verified-upload-preview",actual.liraRevision);
  const paths=modulePaths(config.modules.find((m:any)=>m.name==="client_history"));
  assert(paths.typescript==="generated/typescript/mimico/input/client_history.ts","TS location");
  assert(paths.gdscript==="generated/godot/mimico/input/client_history.gd","GD location");
  assert(paths.ir==="generated/ir/mimico/input/client_history.json","IR location");
  const entries=makeEntrypoints(manifest);
  const core=entries["generated/typescript/mimico/index.ts"];
  assert(core.includes("ClientInputHistory")&&!core.includes("InventoryEntity")&&!core.includes("InputHistoryManager"),"core barrel boundary");
  assert(entries["generated/godot/mimico/modules.gd"].includes('preload("input/client_history.gd")'),"relative native preload");
  assert(entries["generated/typescript/examples/index.ts"].includes("InventoryEntity"),"example export");
});
Deno.test("moving a module area updates both targets and entrypoints",()=>{
  const changed=structuredClone(config.modules);
  const input=changed.find((m:any)=>m.name==="client_history");input.area="commands";
  const manifest=createManifest(changed,actual.modules,"fresh",actual.liraRevision);
  const out=makeEntrypoints(manifest);
  assert(out["generated/typescript/mimico/index.ts"].includes("./commands/client_history.ts"),"TS barrel not updated");
  assert(out["generated/godot/mimico/modules.gd"].includes('preload("commands/client_history.gd")'),"GD registry not updated");
});
Deno.test("partial generation never exports missing target",()=>{
  const partial=structuredClone(actual.modules);partial.find((m:any)=>m.module==="client_history").typescript="failed";
  const manifest=createManifest(config.modules,partial,"partial",actual.liraRevision);
  const entries=makeEntrypoints(manifest);
  assert(!entries["generated/typescript/mimico/index.ts"].includes("ClientInputHistory"),"stale TS export");
  assert(entries["generated/godot/mimico/modules.gd"].includes("ClientInputHistory"),"unaffected GD removed");
});
Deno.test("layout rejects collisions and path traversal; cleanup validates previous manifest",()=>{
  for(const changed of [
    [...config.modules,config.modules[0]],
    config.modules.map((m:any,i:number)=>i===0?{...m,area:"../unsafe"}:m),
    config.modules.map((m:any,i:number)=>i===0?{...m,package:"../../outside"}:m),
    config.modules.map((m:any,i:number)=>i===1?{...m,class:config.modules[0].class}:m)
  ]) {
    let rejected=false;try{validateLayout(changed);}catch{rejected=true;}
    assert(rejected,"unsafe layout accepted");
  }
  const manifest=createManifest(config.modules,actual.modules,"fresh",actual.liraRevision);
  assert(previousOwnedPaths(manifest).length===75,"expected 5 assets per module");
  manifest.modules[0].paths.typescript="core/input_history.lira";
  let rejected=false;try{previousOwnedPaths(manifest);}catch{rejected=true;}
  assert(rejected,"manifest path not verified");
});
