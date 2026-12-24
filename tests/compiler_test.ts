import {emitGodot} from "../compiler/emit-ir.mjs";
import {documentTypeScript} from "../compiler/documentation.mjs";
const config=JSON.parse(await Deno.readTextFile("portable.config.json"));
for(const m of config.modules.slice(0,15)) {
  Deno.test("uploaded IR fixture: "+m.name, async ()=>{
    const ir=JSON.parse(await Deno.readTextFile("fixtures/poc05/"+m.name+".json"));
    const docs=JSON.parse(await Deno.readTextFile(m.docs));
    const a=emitGodot(ir,docs,m),b=emitGodot(ir,docs,m);
    if(a!==b || !a.includes("extends RefCounted") || !a.includes("## "+docs.summary)) throw Error("Output not deterministic/documented");
    const expected=await Deno.readTextFile("fixtures/poc05/"+m.name+".gd");
    if(a!==expected.replaceAll("\r\n","\n"))throw Error("GDScript differs from genuine PoC05 fixture");
    const code=await Deno.readTextFile("fixtures/poc05/"+m.name+".ts");
    if(!documentTypeScript(code,m,docs).includes("/** "+docs.summary)) throw Error("No class docs");
  });
}
Deno.test("reject unrecognized IR version, operation, modifier and type",async()=>{
  const m=config.modules[0],docs=JSON.parse(await Deno.readTextFile(m.docs));
  const original=JSON.parse(await Deno.readTextFile("fixtures/poc03/input_history.json"));
  const mutations=[
    (ir:any)=>ir.version=99,
    (ir:any)=>ir.ir.body[0].members[3].body[0].op="unsupported",
    (ir:any)=>ir.ir.body[0].members[0].modifiers.private=true,
    (ir:any)=>ir.ir.body[0].members[0].type="unknown",
    (ir:any)=>ir.ir.body[0].members[0].init.value=0.25
  ];
  for(const mutate of mutations) {
    const ir=structuredClone(original);mutate(ir);
    let rejected=false;try{emitGodot(ir,docs,m);}catch{rejected=true;}
    if(!rejected)throw Error("Unsupported IR was accepted");
  }
});
Deno.test("synthetic backend probes: list parameter and float division",async()=>{
  // These are explicit AST mutations for emitter unit tests, not claims about
  // upstream compiler acceptance of the new source files.
  const listModule=config.modules[0];
  const listDoc=JSON.parse(await Deno.readTextFile(listModule.docs));
  const listIr=JSON.parse(await Deno.readTextFile("fixtures/poc03/input_history.json"));
  const method=listIr.ir.body[0].members.find((m:any)=>m.name==="batch_indices");
  method.params=[{name:"source",type:{kind:"list",element:"number"}}];
  method.body=[{id:"synthetic_return",op:"return",value:{kind:"ref",name:"source"}}];
  const listCode=emitGodot(listIr,listDoc,listModule);
  if(!listCode.includes("func batch_indices(source: Array[int]) -> Array[int]:")||!listCode.includes("return source")) throw Error("list parameter lowering");
  const floatModule={...config.modules[2],numberMode:"float"};
  const floatDoc=JSON.parse(await Deno.readTextFile(floatModule.docs));
  const floatIr=JSON.parse(await Deno.readTextFile("fixtures/poc03/reconciliation.json"));
  const floatMethod=floatIr.ir.body[0].members.find((m:any)=>m.name==="should_replay");
  floatMethod.body=[{id:"synthetic_div",op:"return",value:{kind:"binary",op:"/",left:{kind:"ref",name:"sequence"},right:{kind:"literal",type:"number",value:2}}}];
  const floatCode=emitGodot(floatIr,floatDoc,floatModule);
  if(!floatCode.includes("func should_replay(sequence: float) -> float:")||!floatCode.includes("return (sequence / 2.0)")) throw Error("float division lowering");
});
