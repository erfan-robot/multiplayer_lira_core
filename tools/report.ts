// Self-contained local static capability dashboard. No server, npm or CDN.
const read = async (path:string) => {
  try { return JSON.parse(await Deno.readTextFile(path)); } catch { return null; }
};
const esc = (x:unknown) => String(x ?? "").replaceAll("&","&amp;").replaceAll("<","&lt;").replaceAll(">","&gt;").replaceAll('"',"&quot;").replaceAll("'","&#39;");
const config=await read("portable.config.json");
const generation=await read("generated/report.json");
const verification=await read("generated/verify-report.json");
const manifest=await read("generated/manifest.json");
const status=(s:unknown)=>`<span class="${s===true||s==="generated"||s==="available"?"pass":s===false||s==="failed"?"fail":"muted"}">${esc(s===true?"Passed":s===false?"Failed":s??"Not run")}</span>`;
async function analysis(path:string,target:string) {
  try {
    const data=await read(path);
    const file=Array.isArray(data)?data.find(f=>f.target===target):null;
    return file && typeof file.code==="string" ? JSON.parse(file.code) : null;
  } catch { return null; }
}
const modules=[];
for(const m of config.modules) {
  const report=generation?.modules?.find((r:{module:string})=>r.module===m.name);
  const entry=manifest?.modules?.find((r:{name:string})=>r.name===m.name);
  const ir=entry?.paths?.ir?await read(entry.paths.ir):null;
  const cls=ir?.ir?.body?.find((d:{kind:string})=>d.kind==="class");
  const docs=await read(m.docs);
  const facts=entry?.paths?.facts?await analysis(entry.paths.facts,"facts"):null;
  const keywords=entry?.paths?.keywords?await analysis(entry.paths.keywords,"keywords"):null;
  const operations=Array.isArray(facts?.operations)?facts.operations:[];
  const methods=(cls?.members??[]).filter((d:{kind:string})=>d.kind==="method");
  const diagnostics=[report?.error,report?.typescript_error,report?.gdscript_error,report?.facts_diagnostic,report?.keywords_diagnostic].filter(Boolean).join("\n");
  const methodList=methods.map((v:{name:string})=>`<li><code>${esc(v.name)}</code> — ${esc(docs?.methods?.[v.name]??"")}</li>`).join("");
  modules.push(`<tr><td><strong>${esc(m.name)}</strong><small>${esc(m.package)} / ${esc(m.area)} · ${esc(m.pattern)}</small></td><td>${status(report?.lira)}</td><td>${status(report?.typescript)}</td><td>${status(report?.gdscript)}</td><td>${esc(report?.irVersion??"—")}</td><td><details><summary>${methods.length} methods · ${operations.length} facts</summary><p>${esc(docs?.summary)}</p><small>${esc(entry?.paths?.typescript??"")} · ${esc(entry?.paths?.gdscript??"")}</small><ul>${methodList}</ul><p>${esc((keywords?.keywords??[]).join(" · "))}</p>${diagnostics?`<pre>${esc(diagnostics)}</pre>`:""}</details></td></tr>`);
}
const runs=Array.isArray(verification)?verification:[];
const total=modules.length, generated=generation?.modules?.filter((m:{lira:string;typescript:string;gdscript:string})=>m.lira==="generated"&&m.typescript==="generated"&&m.gdscript==="generated").length??0;
const tests=runs.map((r:{label:string;ok:boolean;stdout?:string;stderr?:string;error?:string})=>`<section class="run"><header><b>${esc(r.label)}</b>${status(r.ok)}</header><details><summary>Output</summary><pre>${esc([r.stdout,r.stderr,r.error].filter(Boolean).join("\n"))}</pre></details></section>`).join("");
const html=`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Mimico Portable · Build report</title><style>
:root{color-scheme:dark;--bg:#111820;--panel:#1a2531;--line:#314152;--text:#e9f1f8;--muted:#a9bacb;--green:#73e0b0;--red:#ffa4a4}*{box-sizing:border-box}body{font:15px/1.5 system-ui,sans-serif;background:var(--bg);color:var(--text);margin:0}main{max-width:1180px;padding:40px 24px;margin:auto}h1{font-size:30px;margin:0 0 7px}h2{font-size:19px;margin:28px 0 12px}p,small{color:var(--muted)}small{display:block;font-size:12px} .cards{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;margin:24px 0}.card,.run{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:16px}.metric{font-size:29px;font-weight:650}.pass{color:var(--green)}.fail{color:var(--red)}.muted{color:var(--muted)}.scroll{overflow:auto;border:1px solid var(--line);border-radius:8px}table{width:100%;border-collapse:collapse;min-width:780px;background:var(--panel)}td,th{padding:12px;text-align:left;vertical-align:top;border-bottom:1px solid var(--line)}th{font-size:13px;color:var(--muted)}td:last-child{width:36%}summary{cursor:pointer;color:#a8d7ff}pre{white-space:pre-wrap;overflow-wrap:anywhere;max-height:300px;overflow:auto;background:var(--bg);padding:10px;border-radius:4px}header{display:flex;justify-content:space-between;gap:12px}.run{margin-bottom:8px}code{color:#b4d8ff}ul{padding-left:22px}@media(max-width:600px){main{padding:24px 12px}.cards{grid-template-columns:1fr}}
</style><main><h1>Mimico Portable · Build report</h1><p>Lira revision <code>${esc(generation?.liraRevision??manifest?.liraRevision??"not recorded")}</code> · ${esc(manifest?.buildKind??"no manifest")}</p>${generation?.setupError?`<p class="fail">${esc(generation.hint??generation.setupError)}</p>`:""}<div class="cards"><div class="card"><small>Modules</small><div class="metric">${total}</div></div><div class="card"><small>Fresh generation</small><div class="metric">${generated}/${total}</div></div><div class="card"><small>Verification steps passed</small><div class="metric">${runs.filter(r=>r.ok).length}/${runs.length}</div></div></div><h2>Modules &amp; compiler facts</h2><p>Architecture roles are configured labels, not inferred design patterns. Details may include archived/previous IR when no fresh report exists.</p><div class="scroll"><table><thead><tr><th>Module</th><th>Lira</th><th>TypeScript</th><th>GDScript</th><th>IR</th><th>API &amp; analysis</th></tr></thead><tbody>${modules.join("")}</tbody></table></div><h2>Verification</h2>${tests||"<p>No verification report yet.</p>"}</main></html>`;
await Deno.mkdir("generated",{recursive:true});
await Deno.writeTextFile("generated/dashboard.html",html);
console.log("Open generated/dashboard.html");
