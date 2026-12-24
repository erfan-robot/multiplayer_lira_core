// Deploy only the generated Mimico package, never handwritten game scripts.
const source = "generated/godot/mimico";
const destination = "games/kristallrennen/mimico/portable/generated";
const manifest = JSON.parse(await Deno.readTextFile("generated/manifest.json"));
if (!["fresh", "verified-upload-preview"].includes(manifest.buildKind)) {
  throw new Error("No successful generation or verified preview to deploy.");
}
const expected = new Set(["replay_coordinator", "snapshot_timeline", "rewind_guard",
  "interpolation", "server_input_queue", "client_history", "rewind_plan", "snapshot_clock"]);
const files = new Map<string, Uint8Array>();
for (const module of manifest.modules) {
  if (module.package !== "mimico") continue;
  const path = module.paths.gdscript;
  if (module.status.gdscript !== "generated" || !path.startsWith(source + "/")) {
    throw new Error("Missing generated Mimico module: " + module.name);
  }
  const rel = path.slice(source.length + 1);
  if (!/^[a-z_][a-z0-9_]*\/[a-z_][a-z0-9_]*\.gd$/.test(rel) || files.has(rel)) {
    throw new Error("Unexpected module path: " + path);
  }
  if (!expected.delete(module.name)) throw new Error("Unexpected or duplicate module " + module.name);
  files.set(rel, await Deno.readFile(path));
}
if (expected.size) throw new Error("Missing modules: " + [...expected].join(", "));
files.set("modules.gd", await Deno.readFile(source + "/modules.gd"));
// Validate the package registry before writing anything.
const registry = new TextDecoder().decode(files.get("modules.gd"));
const paths = [...registry.matchAll(/preload\("([^"]+)"\)/g)].map(m => m[1]);
if (paths.length !== 8 || new Set(paths).size !== 8 || paths.some(p => !files.has(p))) {
  throw new Error("Package registry does not match the manifest.");
}
const previousPath = destination + "/deployment.json";
let previous: string[] = [];
try {
  previous = JSON.parse(await Deno.readTextFile(previousPath)).files;
  if (!Array.isArray(previous) || previous.some(p =>
    p !== "modules.gd" && !/^[a-z_][a-z0-9_]*\/[a-z_][a-z0-9_]*\.gd$/.test(p))) {
    throw new Error("Invalid previous deployment manifest.");
  }
} catch (error) {
  if (!(error instanceof Deno.errors.NotFound)) throw error;
}
for (const [rel, bytes] of files) {
  const full = destination + "/" + rel;
  await Deno.mkdir(full.slice(0, full.lastIndexOf("/")), { recursive: true });
  await Deno.writeFile(full, bytes);
}
for (const rel of previous) {
  if (!files.has(rel)) {
    try { await Deno.remove(destination + "/" + rel); }
    catch (error) { if (!(error instanceof Deno.errors.NotFound)) throw error; }
  }
}
await Deno.writeTextFile(previousPath, JSON.stringify({
  liraRevision: manifest.liraRevision, buildKind: manifest.buildKind, files: [...files.keys()].sort()
}, null, 2));
console.log("MIMICO_DEPLOY_COMPLETE files=" + files.size);
