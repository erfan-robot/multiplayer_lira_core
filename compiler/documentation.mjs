// Attach documentation to exact symbols in the official TS output.
export function documentTypeScript(code, config, docs) {
  function comment(value, indent="") {
    if (typeof value !== "string" || !value.trim() || value.includes("*/")) throw Error("Invalid documentation");
    return indent + "/** " + value.replace(/\r?\n/g, "\n"+indent+" * ") + " */\n";
  }
  const escaped = s => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const cls = new RegExp("^([ \\t]*)(?:export )?class "+escaped(config.class)+"\\b","m");
  if (!cls.test(code)) throw Error("Cannot locate class "+config.class+" for documentation");
  code = code.replace(cls, (line, indent) => comment(docs.summary,indent)+line);
  for(const [name,value] of Object.entries(docs.methods ?? {})) {
    const re = new RegExp("^([ \\t]+)(?:public )?"+escaped(name)+"\\(","m");
    if (!re.test(code)) throw Error("Cannot locate method "+name+" for documentation");
    code = code.replace(re, (line, indent) => comment(value,indent)+line);
  }
  return "// GENERATED - DO NOT EDIT\n"+code;
}
