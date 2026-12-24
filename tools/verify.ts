// The Godot executable must be an actual path/command, not a PowerShell alias.
const config = JSON.parse(await Deno.readTextFile("portable.config.json"));
let localConfig: {godotExecutable?:string} = {};
try { localConfig=JSON.parse(await Deno.readTextFile("portable.local.json")); } catch(e) { if(!(e instanceof Deno.errors.NotFound))throw e; }
const godot = Deno.env.get("GODOT_EXE") || localConfig.godotExecutable || config.godotExecutable || "godot";
const results = [];
const cases = JSON.parse(await Deno.readTextFile("tests/cases.json"));
const expectedCases = config.modules.reduce((n: number,m: {name:string})=>n+cases[m.name].length,0);
const gameOnly = Deno.args.includes("--game-only");
async function run(label: string, command: string, args: string[], timeoutMs: number, marker?: RegExp, rejectScriptErrors = Boolean(marker)) {
  let timer: ReturnType<typeof setTimeout> | undefined;
  let timedOut = false;
  try {
    console.log("\n=== "+label+" ===");
    const child = new Deno.Command(command,{args,stdout:"piped",stderr:"piped"}).spawn();
    timer = setTimeout(()=>{ timedOut=true; try { child.kill("SIGKILL"); } catch { /* already stopped */ } }, timeoutMs);
    const out = await child.output();
    const stdout=new TextDecoder().decode(out.stdout), stderr=new TextDecoder().decode(out.stderr);
    console.log(stdout); if(stderr) console.error(stderr);
    const ok=out.success && !timedOut && (!marker || marker.test(stdout)) && !(rejectScriptErrors && /SCRIPT ERROR|Parse Error|ERROR:/i.test(stdout+"\n"+stderr));
    results.push({label,ok,exitCode:out.code,timedOut,stdout,stderr});
  } catch(e) { console.error(String(e)); results.push({label,ok:false,error:String(e)}); }
  finally { if(timer!==undefined) clearTimeout(timer); }
}
await Deno.mkdir("generated",{recursive:true});
if (!gameOnly) {
  await run("Generation",Deno.execPath(),["task","generate"],120000);
  await run("Compiler regression tests",Deno.execPath(),["task","test:compiler"],60000);
  await run("TypeScript runtime tests",Deno.execPath(),["task","test"],60000);
}
if (gameOnly || results[0]?.ok) {
  await run("Deploy Mimico to Kristallrennen",Deno.execPath(),["task","deploy:godot"],30000,/MIMICO_DEPLOY_COMPLETE files=9/);
} else {
  results.push({label:"Deploy Mimico to Kristallrennen",ok:false,skipped:true,error:"Generation failed; keeping existing game package"});
}
await run("Godot executable",godot,["--version"],10000,/^(?:Godot Engine v)?\d+\.\d+/im);
const godotAvailable = results.at(-1)?.ok;
if(godotAvailable && !gameOnly) {
await run("Godot runtime tests",godot,["--headless","--path",".","--script","tests/conformance.gd"],30000,new RegExp("MIMICO_TEST_COMPLETE cases="+expectedCases+" failures=0\\s*$","m"));
await run("Godot native adapter contract",godot,["--headless","--path",".","--script","tests/replay_adapter_test.gd"],30000,/MIMICO_ADAPTER_COMPLETE failures=0\s*$/m);
await run("Godot native input ports",godot,["--headless","--path",".","--script","tests/input_ports_test.gd"],30000,/MIMICO_INPUT_PORT_COMPLETE failures=0\s*$/m);
} else if (!godotAvailable && !gameOnly) {
  const hint = 'Godot executable not available. Run deno task configure:godot "C:\\path\\Godot_console.exe" once (or pass the PowerShell alias target).';
  console.error(hint);
  for(const label of ["Godot runtime tests","Godot native adapter contract","Godot native input ports"])results.push({label,ok:false,skipped:true,error:hint});
}
const deployed = results.find(r => r.label === "Deploy Mimico to Kristallrennen")?.ok;
const gamePath = "games/kristallrennen";
if (godotAvailable && deployed) {
  // A fresh extracted checkout has no .godot global script class cache.
  await run("Kristallrennen editor import",godot,["--headless","--editor","--path",gamePath,"--import"],120000,undefined,true);
  if (results.at(-1)?.ok) {
    await run("Kristallrennen integration",godot,["--headless","--path",gamePath,"--script","tests/portable_integration.gd"],45000,/MIMICO_GAME_INTEGRATION_COMPLETE failures=0\s*$/m);
  } else {
    results.push({label:"Kristallrennen integration",ok:false,skipped:true,error:"Game import failed"});
  }
} else {
  for (const label of ["Kristallrennen editor import","Kristallrennen integration"]) {
    results.push({label,ok:false,skipped:true,error:"Deployment or Godot preflight did not pass"});
  }
}
await Deno.writeTextFile(gameOnly ? "generated/game-verify-report.json" : "generated/verify-report.json",JSON.stringify(results,null,2));
console.table(results.map(({label,ok})=>({label,ok})));
try { if (!gameOnly) await import("./report.ts"); } catch (error) { console.error("Dashboard generation failed:",String(error)); }
if(results.some(r=>!r.ok)) Deno.exit(1);
