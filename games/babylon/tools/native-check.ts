import HavokPhysics from "@babylonjs/havok";
import { nativeSmoke } from "../src/native-smoke.ts";
const output = "../../generated/babylon-native-report.json";
try {
  // Read the installed WASM rather than relying on browser fetch in Deno.
  const path = new URL("../node_modules/@babylonjs/havok/lib/esm/HavokPhysics.wasm", import.meta.url);
  const bytes = await Deno.readFile(path);
  const havok = await HavokPhysics({ wasmBinary: bytes.buffer as ArrayBuffer });
  const result = nativeSmoke(havok);
  await Deno.writeTextFile(output,JSON.stringify({runtime:Deno.version.deno,...result},null,2));
  for(const c of result.checks) console.log(c.ok?"PASS":"FAIL",c.name,c.details??"");
  console.log("MIMICO_BABYLON_NATIVE_COMPLETE failures="+result.checks.filter(c=>!c.ok).length);
  if(!result.ok) Deno.exit(1);
} catch(error) {
  await Deno.writeTextFile(output,JSON.stringify({ok:false,error:String(error)},null,2));
  console.error(error);
  Deno.exit(1);
}
