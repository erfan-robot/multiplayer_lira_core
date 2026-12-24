// Fixed-seed-style deterministic schedule; no sockets, timers or physics.
// A checksum-like test state is deliberately NOT a body/movement model.
const paths=["../adapters/typescript/input_ports.ts","../adapters/typescript/replay_session.ts"];
Deno.test("payload retention, resync and server input envelope",async()=>{
  const {ClientInputPort,ServerInputPort}=await import(paths[0]);
  const history=new ClientInputPort();
  for(let i=1;i<=241;i++)if(!history.append({sequence:i,payload:"p"+i}))throw Error("append failed");
  if(!history.needsResync(0)||history.needsResync(1))throw Error("resync coverage");
  const batch=history.batch().map((c:{sequence:number})=>c.sequence);
  if(batch.join(",")!=="2,120,234,235,236,237,238,239,240,241")throw Error("batch "+batch);
  history.acknowledge(240);
  if(history.pending()[0].payload!=="p241")throw Error("payload pruned incorrectly");
  const queue=new ServerInputPort(()=>0);
  queue.resume({sequence:7,payload:70});
  queue.submit([{sequence:8,payload:80},null,{sequence:8,payload:999}]);
  const check=(a:unknown,b:unknown)=>{if(JSON.stringify(a)!==JSON.stringify(b))throw Error(JSON.stringify(a)+" != "+JSON.stringify(b));};
  check(queue.consume(),{mode:0,sequence:7,sourceSequence:7,payload:70});
  check(queue.consume(),{mode:0,sequence:7,sourceSequence:7,payload:70});
  check(queue.consume(),{mode:1,sequence:8,sourceSequence:8,payload:80});
  check(queue.consume(),{mode:2,sequence:9,sourceSequence:8,payload:80});
  for(let i=0;i<5;i++)queue.consume();
  check(queue.consume(),{mode:3,sequence:14,sourceSequence:8,payload:0});
  check([queue.core.duplicates,queue.core.rejected],[1,1]);
});

Deno.test("network lab: loss, variable delay, reordered snapshots, final reconciliation",async()=>{
  const {ClientInputPort,ServerInputPort}=await import(paths[0]);
  const {ReplaySession}=await import(paths[1]);
  const history=new ClientInputPort(), queue=new ServerInputPort(()=>0);
  let clientState=0,serverState=0,replayed=0,corrections=0,discarded=0;
  let inputDrops=0,snapshotDrops=0,maxPending=0;
  const exact=new Set<number>();
  const session=new ReplaySession({
    restore(state:number){clientState=state;return true;},
    simulateTick(payload:number,_dt:number,replaying:boolean){clientState+=payload;if(replaying)replayed++;return true;}
  });
  const commands: {delivery:number; batch:any[]}[]=[];
  const snapshots: {delivery:number; value:{tick:number;ack:number;state:number}}[]=[];
  session.accept({tick:0,ack:0,state:0});
  for(let tick=1;tick<=90;tick++){
    if(tick<=50){
      if(history.append({sequence:tick,payload:tick%3+1})===false)throw Error("Unexpected input rejection");
    }
    if(tick%5===0)inputDrops++;
    else if(history.pending().length)commands.push({delivery:tick+(tick%4)+1,batch:history.batch()});
    // Reverse the order of simultaneously arriving packets to exercise duplicates/reordering.
    const inputReady=commands.filter(p=>p.delivery===tick).reverse();
    for(const p of inputReady)queue.submit(p.batch);
    const decision=queue.consume();
    if(decision.mode===1){
      if(exact.has(decision.sequence))throw Error("Duplicate exact server input");
      exact.add(decision.sequence);
    }
    serverState+=decision.payload;
    if(tick%7===0)snapshotDrops++;
    else snapshots.push({delivery:tick+1+(tick%5),value:{tick,ack:decision.sequence,state:serverState}});
    for(const p of snapshots.filter(p=>p.delivery===tick).reverse()){
      if(history.needsResync(p.value.ack))throw Error("Unexpected history loss");
      if(session.accept(p.value)){history.acknowledge(p.value.ack);corrections++;}
      else discarded++;
    }
    session.advance(history.pending(),1/60);
    maxPending=Math.max(maxPending,history.pending().length);
  }
  // Final authoritative delivery with network settled; do not generate more inputs.
  const final={tick:91,ack:queue.core.ack,state:serverState};
  if(!session.accept(final))throw Error("Final snapshot rejected");
  history.acknowledge(final.ack);session.advance(history.pending(),1/60);
  if(clientState!==serverState||history.pending().length!==0||queue.core.ack<50)throw Error("Did not converge");
  if(!inputDrops||!snapshotDrops||!replayed||!corrections||!discarded||!exact.size)throw Error("Network scenario failed to exercise paths");
  console.log("NETWORK_LAB",JSON.stringify({inputDrops,snapshotDrops,replayed,corrections,discarded,maxPending,exact:exact.size,serverAck:queue.core.ack,serverState,clientState}));
});
