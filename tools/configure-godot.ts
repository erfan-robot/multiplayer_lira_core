const path=Deno.args[0];
if(!path||Deno.args.length!==1){
  console.error('Usage: deno task configure:godot "C:\\path\\Godot_console.exe"');
  Deno.exit(1);
}
let result: Deno.CommandOutput;
try {
  const stat=await Deno.stat(path);
  if(!stat.isFile)throw Error("Expected actual executable file");
  result=await new Deno.Command(path,{args:["--version"],stdout:"piped",stderr:"piped"}).output();
  const version=new TextDecoder().decode(result.stdout).trim();
  if(!result.success||!/^(?:Godot Engine v)?[0-9]+\.[0-9]+/i.test(version))throw Error("Not a successful Godot --version response: "+version);
  await Deno.writeTextFile("portable.local.json",JSON.stringify({godotExecutable:await Deno.realPath(path)},null,2)+"\n");
  console.log("Saved Godot executable in portable.local.json. Version: "+version);
}catch(e){console.error("Godot path invalid: "+String(e));Deno.exit(1);}
