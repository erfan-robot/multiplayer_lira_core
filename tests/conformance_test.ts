const config = JSON.parse(await Deno.readTextFile('portable.config.json'));
const manifest = JSON.parse(await Deno.readTextFile('generated/manifest.json'));
const cases = JSON.parse(await Deno.readTextFile('tests/cases.json'));
function equal(actual: unknown, expected: unknown): boolean {
  if (typeof actual === "number" && typeof expected === "number") return Math.abs(actual-expected) <= 1e-9;
  if (Array.isArray(actual) && Array.isArray(expected)) return actual.length === expected.length && actual.every((v,i)=>equal(v,expected[i]));
  return (actual === undefined ? null : actual) === expected;
}
for (const m of config.modules) {
  Deno.test(m.name, async () => {
    const row = manifest.modules.find((entry: {name:string})=>entry.name===m.name);
    if(row?.status.typescript!=="generated")throw Error("Missing fresh/preview TS output: "+m.name);
    const mod = await import(new URL("../"+row.paths.typescript, import.meta.url).href);
    const instance = new mod[m.class]();
    for (const c of cases[m.name]) {
      const actual = instance[c.method](...c.args);
      if (!equal(actual,c.expected)) throw Error(`${c.method}: ${JSON.stringify(actual)} != ${JSON.stringify(c.expected)}`);
      for (const [k,v] of Object.entries(c.properties ?? {})) {
        if (!equal(instance[k],v)) throw Error(`${c.method}: property ${k}: ${JSON.stringify(instance[k])} != ${JSON.stringify(v)}`);
      }
    }
  });
}
