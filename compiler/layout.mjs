// Canonical layout for both targets; configuration chooses package and area.
export const PACKAGES = Object.freeze(["mimico","regression","examples"]);
const segment = s => typeof s === "string" && /^[a-z][a-z0-9_]*$/.test(s) && !/^(con|prn|aux|nul|com[1-9]|lpt[1-9])$/i.test(s);
export function modulePaths(m) {
  if(!segment(m.name)||!PACKAGES.includes(m.package)||!segment(m.area)||!/^[A-Z][A-Za-z0-9_]*$/.test(m.class))
    throw Error("Invalid module layout: "+JSON.stringify(m));
  const relative = m.package+"/"+m.area+"/"+m.name;
  return {
    typescript:"generated/typescript/"+relative+".ts",
    gdscript:"generated/godot/"+relative+".gd",
    ir:"generated/ir/"+relative+".json",
    facts:"generated/analysis/"+relative+".facts.json",
    keywords:"generated/analysis/"+relative+".keywords.json"
  };
}
export function validateLayout(modules) {
  if(!Array.isArray(modules))throw Error("Expected module list");
  const names=new Set(), symbols=new Set(), paths=new Set();
  for(const m of modules) {
    const p=modulePaths(m);
    if(names.has(m.name)||symbols.has(m.package+"/"+m.class))throw Error("Duplicate module or exported class: "+m.name);
    names.add(m.name);symbols.add(m.package+"/"+m.class);
    for(const file of Object.values(p)){
      if(paths.has(file))throw Error("Duplicate output "+file);
      paths.add(file);
    }
  }
}
export function entrypointPaths() {
  return PACKAGES.flatMap(p=>["generated/typescript/"+p+"/index.ts","generated/godot/"+p+"/modules.gd"]);
}
export function createManifest(modules, report, buildKind, revision) {
  validateLayout(modules);
  return {version:1,buildKind,liraRevision:revision,modules:modules.map(m=>{
    const r=report.find(r=>r.module===m.name)??{};
    return {name:m.name,class:m.class,package:m.package,area:m.area,role:m.pattern,paths:modulePaths(m),
      status:{typescript:r.typescript??"not_generated",gdscript:r.gdscript??"not_generated",ir:r.lira??"not_generated",facts:r.facts??"not_generated",keywords:r.keywords??"not_generated"}};
  })};
}
// Only successful modules are exported. No missing module can poison an
// unrelated package barrel. Relative paths make generated packages relocatable.
export function makeEntrypoints(manifest) {
  /** @type {Record<string, string>} */
  const outputs={};
  for(const p of PACKAGES) {
    const rows=manifest.modules.filter(m=>m.package===p);
    const ts=rows.filter(m=>m.status.typescript==="generated").map(m=>`export { ${m.class} } from "./${m.area}/${m.name}.ts";`);
    const gd=rows.filter(m=>m.status.gdscript==="generated").map(m=>`const ${m.class} = preload("${m.area}/${m.name}.gd")`);
    outputs["generated/typescript/"+p+"/index.ts"]="// GENERATED - DO NOT EDIT\n"+(ts.length?ts.join("\n"):"export {};")+"\n";
    outputs["generated/godot/"+p+"/modules.gd"]="# GENERATED - DO NOT EDIT\nextends RefCounted\n\n"+gd.join("\n")+"\n";
  }
  return outputs;
}
export function previousOwnedPaths(manifest) {
  if(manifest.version!==1)throw Error("Unrecognized output manifest: preserve files and inspect manually");
  validateLayout(manifest.modules);
  const files=[];
  for(const m of manifest.modules) {
    const expected=modulePaths(m);
    for(const [k,path] of Object.entries(expected)){
      if(m.paths?.[k]!==path)throw Error("Manifest path mismatch: "+m.name);
      files.push(path);
    }
  }
  return files;
}
