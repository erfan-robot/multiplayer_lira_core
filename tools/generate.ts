import { emitGodot } from '../compiler/emit-ir.mjs';
import { documentTypeScript } from '../compiler/documentation.mjs';
import { createManifest, entrypointPaths, makeEntrypoints, modulePaths, previousOwnedPaths, validateLayout } from '../compiler/layout.mjs';

const config = JSON.parse(await Deno.readTextFile('portable.config.json'));
const report: Record<string, unknown>[] = [];
const roles = new Set(["Entity","Manager","Service","StateMachine","ValueObject","Repository","Factory","Strategy"]);
if(config.layoutVersion!==1)throw Error("Unsupported output layout version");
validateLayout(config.modules);
for (const m of config.modules) {
  if (!roles.has(m.pattern) ||
      !/^core\/[a-z_0-9]+\.lira$/.test(m.source) || !/^core\/[a-z_0-9.]+\.json$/.test(m.docs)) {
    throw Error("Invalid module registration: "+JSON.stringify(m));
  }
}
async function write(path: string, value: string) {
  await Deno.mkdir(path.slice(0,path.lastIndexOf("/")),{recursive:true});
  await Deno.writeTextFile(path,value);
}
async function remove(path: string) {
  try { await Deno.remove(path); } catch(e) { if (!(e instanceof Deno.errors.NotFound)) throw e; }
}
await Deno.mkdir('generated', {recursive:true});
// Previous manifest lists generator-owned outputs; never recursively delete an
// arbitrary directory, and never trust arbitrary paths from a manifest.
let previous: any;
try { previous=JSON.parse(await Deno.readTextFile('generated/manifest.json')); }
catch(e) { if(!(e instanceof Deno.errors.NotFound))throw e; }
const cleanup=new Set<string>([
  ...entrypointPaths(),
  ...config.modules.flatMap((m:any)=>Object.values(modulePaths(m))),
  ...(previous?previousOwnedPaths(previous):[])
]);
for(const path of cleanup)await remove(path);
await remove('generated/report.json');
await remove('generated/verify-report.json');
await remove('generated/dashboard.html');
await remove('generated/manifest.json');
let revision='unknown';
async function finish(buildKind:string, setup?:{setupError:string;hint:string}) {
  const manifest=createManifest(config.modules,report,buildKind,revision);
  for(const [path,code] of Object.entries(makeEntrypoints(manifest)))await write(path,code as string);
  await write('generated/manifest.json',JSON.stringify(manifest,null,2));
  await write('generated/report.json',JSON.stringify({liraRevision:revision,buildKind,...setup,modules:report},null,2));
}
const liraPath = '../vendor/Lira/api/index.mjs';
let convert: any;
try {
  ({convert} = await import(liraPath));
  if (typeof convert !== 'function') throw Error('Conversion API not found');
} catch (error) {
  const hint = 'Missing or invalid Lira checkout. Copy the working vendor/Lira from PoC05 or clone https://github.com/mmilad/Lira.git vendor/Lira.';
  await finish("failed",{setupError:String(error),hint});
  console.error(hint, String(error)); Deno.exit(1);
}
try {
  const head = (await Deno.readTextFile('vendor/Lira/.git/HEAD')).trim();
  revision = head.startsWith('ref: ') ? (await Deno.readTextFile('vendor/Lira/.git/'+head.slice(5))).trim() : head;
} catch { /* detached/packed refs or non-git copy: use git rev-parse separately */ }
for (const m of config.modules) {
  const paths=modulePaths(m);
  const entry: Record<string, unknown> = {module:m.name, role:m.pattern, package:m.package, area:m.area, paths,lira:'pending', typescript:'pending', gdscript:'pending'};
  report.push(entry);
  let source: string;
  let docs: any;
  let irDoc: any;
  let tsCode: string;
  try {
    source = await Deno.readTextFile(m.source);
    docs = JSON.parse(await Deno.readTextFile(m.docs));
    const result = await convert({from:'lira',source},{target:['ts','json']});
    if (!result.ok) throw Error(JSON.stringify(result.issues ?? result));
    const ts = result.files.find((f: {name:string})=>f.name.endsWith('.ts'));
    const ir = result.files.find((f: {name:string})=>f.name.endsWith('.json'));
    if (!ts || !ir) throw Error('Missing TS or IR');
    irDoc = JSON.parse(ir.code); tsCode = ts.code;
    await write(paths.ir,ir.code);
    entry.lira='generated'; entry.irVersion=irDoc.version;
  } catch(e) { entry.lira='failed'; entry.error=String(e); console.error(m.name,entry.error); continue; }
  try {
    await write(paths.typescript,documentTypeScript(tsCode,m,docs));
    entry.typescript='generated';
  } catch(e) { entry.typescript='failed'; entry.typescript_error=String(e); }
  try {
    await write(paths.gdscript,emitGodot(irDoc,docs,m));
    entry.gdscript='generated';
  } catch(e) { entry.gdscript='failed'; entry.gdscript_error=String(e); }
  for (const target of ['facts','keywords'] as const) {
    try {
      const result = await convert({from:'lira',source},{target:[target]});
      if(!result.ok) throw Error(JSON.stringify(result.issues ?? result));
      await write(paths[target],JSON.stringify(result.files ?? result,null,2));
      entry[target]='available';
    } catch(e) { entry[target]='unavailable'; entry[target+'_diagnostic']=String(e); }
  }
  console.log(m.name, entry.lira, entry.typescript, entry.gdscript, paths.typescript, paths.gdscript);
}
const failed=report.some(r=>r.lira!=='generated'||r.typescript!=='generated'||r.gdscript!=='generated');
await finish(failed?"partial":"fresh");
if(failed)Deno.exit(1);
