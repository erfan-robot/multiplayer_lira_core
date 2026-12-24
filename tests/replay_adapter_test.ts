Deno.test("ReplaySession calls native port only for planned inputs", async () => {
  const adapterPath = "../adapters/typescript/replay_session.ts";
  const {ReplaySession} = await import(adapterPath);
  // A test double records calls; it is deliberately not a physics implementation.
  const calls: string[] = [];
  let fail = false, failRestore = false;
  const port = {
    restore(s: string) { if(failRestore)return false; calls.push("restore:"+s); return true; },
    simulateTick(i: string, _dt: number, replay: boolean) {
      if(fail)return false; calls.push((replay?"replay:":"step:")+i); return true;
    }
  };
  const s = new ReplaySession(port);
  const pending = [1,2,3,4,5].map(i=>({sequence:i,payload:String(i)}));
  const assert = (condition: boolean)=>{ if(!condition)throw Error(JSON.stringify(calls)); };
  assert(s.advance(pending,1/60)===0);
  assert(s.accept({tick:10,ack:2,state:"A"}));
  assert(s.advance(pending,1/60)===3);
  assert(!s.accept({tick:9,ack:3,state:"old"}));
  failRestore=true;
  assert(!s.accept({tick:11,ack:3,state:"broken"}));
  assert(s.core.last_authority_tick===10 && s.core.last_predicted===5);
  failRestore=false;
  assert(s.accept({tick:11,ack:3,state:"B"}));
  fail=true;
  assert(s.advance(pending,1/60)===0 && s.core.last_predicted===3);
  fail=false;
  assert(s.advance([...pending,{sequence:6,payload:"6"}],1/60)===3);
  assert(s.advance(pending,1/60)===0);
  assert(calls.join(",")==="restore:A,step:3,step:4,step:5,restore:B,replay:4,replay:5,step:6");
});
