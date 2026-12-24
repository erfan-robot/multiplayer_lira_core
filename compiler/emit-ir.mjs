// External GDScript backend for the observed Lira JSON v1/v2 subset.
// No source text parsing; unknown semantics are errors, never guessed.
export function emitGodot(document, metadata, config) {
  const name = config.name;
  const fail = (message) => { throw new Error(`${name}: ${message}`); };
  const require = (condition, message) => { if (!condition) fail(message); };
  const ident = (s) => {
    require(typeof s === "string" && /^[A-Za-z_][A-Za-z0-9_]*$/.test(s) &&
      !new Set(["var","func","class","extends","self","super","if","else","while","for","return","break","continue","true","false","null","match","pass","const","int","float","bool","Array","Dictionary","String","signal","await","as","is","in","not","and","or","enum","static","assert","preload","load","PI","TAU","INF","NAN"]).has(s), "invalid or reserved identifier: " + s);
    return s;
  };
  const keys = (node, allowed) => {
    require(node && typeof node === "object" && !Array.isArray(node), "expected IR node");
    for (const k of Object.keys(node)) require(allowed.includes(k), "unsupported field " + k + " on " + (node.id ?? node.kind ?? node.op));
  };
  const mods = (node, allowed = []) => {
    keys(node.modifiers ?? {}, allowed);
    for (const k of Object.keys(node.modifiers ?? {})) require(node.modifiers[k] === true, "unsupported modifier value " + k);
  };
  const numberMode = config.numberMode ?? "int";
  require(["int","float"].includes(numberMode), "invalid numberMode");
  const type = (t) => {
    if (t === "number") return numberMode;
    if (t === "boolean") return "bool";
    if (t && t.kind === "list") {
      keys(t, ["kind","element"]);
      require(numberMode === "int" && t.element === "number", "only integer lists supported");
      return "Array[int]";
    }
    fail("unsupported type " + JSON.stringify(t));
  };
  keys(document, ["version","ir"]);
  require([1, 2].includes(document.version), "expected Lira JSON v1 or v2");
  keys(document.ir, ["module","body"]);
  keys(document.ir.module, ["id","op","name"]);
  require(document.ir.module.op === "module" && document.ir.module.name === name, "module mismatch");
  require(Array.isArray(document.ir.body) && document.ir.body.length === 1, "one class per module required");
  const cls = document.ir.body[0];
  keys(cls, ["id","op","kind","name","modifiers","extends","implements","members"]);
  require(cls.op === "define" && cls.kind === "class" && cls.name === config.class, "expected configured class");
  mods(cls, ["export"]);
  require(!cls.extends && Array.isArray(cls.implements) && cls.implements.length === 0, "inheritance/interfaces not supported");
  const properties = new Map(), methods = new Set();
  for (const member of cls.members) {
    require(member.op === "define", "member must be a declaration");
    ident(member.name); mods(member);
    require(!properties.has(member.name) && !methods.has(member.name), "duplicate member");
    if (member.kind === "property") properties.set(member.name, type(member.type));
    else if (member.kind === "method") methods.add(member.name);
    else fail("unsupported member kind " + member.kind);
  }
  const lines = ["# GENERATED - DO NOT EDIT", "# Lira IR v" + document.version + " | module: " + name, "extends RefCounted", ""];
  const add = (n, line) => lines.push("\t".repeat(n) + line);
  const doc = (n, content) => {
    require(typeof content === "string" && content.trim().length > 0, "missing symbol documentation");
    for (const line of content.split(/\r?\n/)) add(n, "## " + line);
  };
  const typed = (code, t) => ({code, t});
  const match = (actual, expected, context) => require(actual === expected, context + ": expected " + expected + ", got " + actual);
  const ref = (s, scope) => { ident(s); require(scope.has(s), "unknown local " + s); return typed(s, scope.get(s)); };
  const memberRef = (parts, scope) => {
    require(Array.isArray(parts) && parts.every(p => p === "this" || typeof p === "string"), "invalid member path");
    if (parts[0] === "this") {
      require(parts.length >= 2 && properties.has(parts[1]), "unknown property " + parts[1]);
      return {base: typed("self." + ident(parts[1]), properties.get(parts[1])), rest: parts.slice(2)};
    }
    return {base: ref(parts[0], scope), rest: parts.slice(1)};
  };
  function call(node, scope, statement) {
    keys(node, statement ? ["id","op","callee","args"] : ["kind","callee","args"]);
    require(Array.isArray(node.args), "invalid arguments");
    const a = node.args.map(x => expr(x, scope));
    const callee = node.callee;
    if (callee.kind === "ref" && callee.name === "append") {
      keys(callee, ["kind","name"]);
      require(statement && a.length === 2, "append must be a statement with two args");
      match(a[0].t,"Array[int]","append receiver"); match(a[1].t,"int","append value");
      return typed(a[0].code + ".append(" + a[1].code + ")", "void");
    }
    require(callee.kind === "member", "unsupported call");
    keys(callee, ["kind","parts"]);
    const {base, rest} = memberRef(callee.parts, scope);
    require(!statement && base.t === "Array[int]" && rest.length === 1 && a.length === 1, "unsupported list call");
    match(a[0].t,"int","list argument");
    if (rest[0] === "slice") return typed(base.code + ".slice(" + a[0].code + ")", "Array[int]");
    if (rest[0] === "includes") return typed(base.code + ".has(" + a[0].code + ")", "bool");
    fail("unsupported method call " + rest[0]);
  }
  function expr(node, scope, expected) {
    require(node && typeof node === "object", "missing expression");
    switch (node.kind) {
      case "literal": {
        keys(node, ["kind","type","value"]);
        const t = type(node.type);
        if (t === "bool") { require(typeof node.value === "boolean", "invalid boolean"); return typed(String(node.value),t); }
        require(t === numberMode && Number.isFinite(node.value), "invalid numeric literal");
        if (t === "int") require(Number.isSafeInteger(node.value), "unsafe integer literal");
        return typed(t === "float" && Number.isInteger(node.value) ? String(node.value)+".0" : String(node.value),t);
      }
      case "ref": keys(node, ["kind","name"]); return ref(node.name, scope);
      case "member": {
        keys(node, ["kind","parts"]);
        const {base, rest} = memberRef(node.parts, scope);
        if (!rest.length) return base;
        require(base.t === "Array[int]" && rest.length === 1 && rest[0] === "length", "unsupported member path");
        return typed(base.code + ".size()", "int");
      }
      case "list": {
        keys(node, ["kind","elements"]);
        require(expected === "Array[int]", "list literal requires integer-list context");
        const items = node.elements.map(x => expr(x,scope));
        for (const item of items) match(item.t,"int","list element");
        return typed("[" + items.map(x => x.code).join(", ") + "]",expected);
      }
      case "index": {
        keys(node, ["kind","target","index"]);
        const target = expr(node.target,scope), index = expr(node.index,scope);
        match(target.t,"Array[int]","index target"); match(index.t,"int","index");
        // Valid-domain contract: indices must be in bounds and nonnegative.
        return typed(target.code+"["+index.code+"]","int");
      }
      case "binary": {
        keys(node, ["kind","op","left","right"]);
        const l = expr(node.left,scope), r = expr(node.right,scope);
        match(l.t,r.t,"binary operands");
        const arithmetic = ["+","-","*"].includes(node.op) || (numberMode === "float" && node.op === "/");
        const compare = ["==","!=","<",">","<=",">="].includes(node.op);
        const logical = ["and","or"].includes(node.op);
        require((arithmetic && l.t === numberMode) || (compare && (l.t === numberMode || (l.t === "bool" && ["==","!="].includes(node.op)))) || (logical && l.t === "bool"), "unsupported binary operation " + node.op);
        return typed("(" + l.code + " " + node.op + " " + r.code + ")", arithmetic ? l.t : "bool");
      }
      case "unary": {
        keys(node, ["kind","op","expr"]);
        const e = expr(node.expr,scope);
        require(node.op === "not" && e.t === "bool", "unsupported unary operation");
        return typed("(not " + e.code + ")","bool");
      }
      case "call": return call(node,scope,false);
      default: fail("unsupported expression kind " + node.kind);
    }
  }
  function expression(node, scope, expected) {
    const e = expr(node, scope, expected);
    match(e.t,expected,"expression");
    return e.code;
  }
  function block(body, n, scope, returns, inLoop = false) {
    require(Array.isArray(body), "invalid block");
    if (!body.length) add(n,"pass");
    for (const s of body) {
      try {
        switch (s.op) {
          case "define": {
            keys(s, ["id","op","kind","name","modifiers","type","init"]); mods(s);
            require(s.kind === "variable" && !scope.has(s.name), "unsupported local declaration or shadowing");
            const t=type(s.type), id=ident(s.name);
            add(n,`var ${id}: ${t} = ${expression(s.init,scope,t)}`);
            scope.set(id,t); break;
          }
          case "assign": {
            keys(s, ["id","op","name","value"]); const r=ref(s.name,scope);
            add(n,r.code+" = "+expression(s.value,scope,r.t)); break;
          }
          case "set": {
            keys(s, ["id","op","target","value"]);
            require(s.target.kind === "member" && s.target.parts.length === 2 && s.target.parts[0] === "this", "only direct property assignment supported");
            const r=expr(s.target,scope);
            add(n,r.code+" = "+expression(s.value,scope,r.t)); break;
          }
          case "if":
            keys(s, ["id","op","condition","then","else"]);
            add(n,"if "+expression(s.condition,scope,"bool")+":");
            block(s.then,n+1,new Map(scope),returns,inLoop);
            if(s.else !== null && s.else !== undefined) { add(n,"else:"); block(s.else,n+1,new Map(scope),returns,inLoop); } break;
          case "while":
            keys(s, ["id","op","condition","body"]);
            add(n,"while "+expression(s.condition,scope,"bool")+":");
            block(s.body,n+1,new Map(scope),returns,true); break;
          case "break":
            keys(s, ["id","op"]); require(inLoop,"break outside loop"); add(n,"break"); break;
          case "return":
            keys(s, ["id","op","value"]);
            if (s.value === null || s.value === undefined) { match(returns,"void","return"); add(n,"return"); }
            else add(n,"return "+expression(s.value,scope,returns));
            break;
          case "call": add(n,call(s,scope,true).code); break;
          default: fail("unsupported statement " + s.op);
        }
      } catch (error) { throw new Error(`${s.id ?? "statement"}: ${error.message}`); }
    }
  }
  doc(0,metadata.summary);
  for (const m of cls.members.filter(m => m.kind === "property")) {
    keys(m, ["id","op","kind","name","modifiers","type","init"]);
    const t=properties.get(m.name);
    // Initializers may only use literal values; no initialization-order assumptions.
    require(["literal","list"].includes(m.init?.kind), "nonliteral property initializer");
    add(0,`var ${m.name}: ${t} = ${expression(m.init,new Map(),t)}`);
  }
  for(const m of cls.members.filter(m => m.kind === "method")) {
    keys(m, ["id","op","kind","name","modifiers","params","returns","body"]);
    const scope=new Map();
    const params=m.params.map(p => {
      keys(p, ["name","type"]); const id=ident(p.name), t=type(p.type);
      require(!scope.has(id), "duplicate parameter"); scope.set(id,t); return id+": "+t;
    });
    const returns=m.returns === undefined ? "void" : type(m.returns);
    lines.push(""); doc(0,metadata.methods?.[m.name]);
    add(0,`func ${m.name}(${params.join(", ")}) -> ${returns}:`);
    block(m.body,1,scope,returns);
  }
  return lines.join("\n")+"\n";
}
