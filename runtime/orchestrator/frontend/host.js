"use strict";
// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Local native adapter. No evaluator, allocator, or authority registry in JS.
const fs = require("node:fs");
const path = require("node:path");
const {spawnSync} = require("node:child_process");
const crypto = require("node:crypto");
const http = require("node:http");
const readline = require("node:readline");
const assert = require("node:assert/strict");
const root = path.resolve(__dirname, "../../..");
const worldKernel = path.join(root, "kernel/world");
const symbolic = path.join(root, "kernel/symbolic/kernel.lisp");
const resonance = path.join(root, "runtime/orchestrator/resonance");
const sha = file => {
  const fd=fs.openSync(file,"r"), hash=crypto.createHash("sha256"), block=Buffer.alloc(65536);
  try {
    const stat=fs.fstatSync(fd);
    if(!stat.isFile()||stat.size>268435456)throw Error("Artifact exceeds native snapshot limit");
    let n,total=0;
    while((n=fs.readSync(fd,block,0,block.length,null))>0){total+=n;
      if(total>268435456)throw Error("Artifact exceeds native snapshot limit");
      hash.update(block.subarray(0,n));}
    if(total!==stat.size)throw Error("Artifact length changed");
    return hash.digest("hex");
  } finally {fs.closeSync(fd);}
};
const hashText = str => crypto.createHash("sha256").update(str).digest("hex");
const hex = /^[a-f0-9]{64}$/;
const read = p => fs.readFileSync(p, "utf8");
const write = (p, s) => fs.writeFileSync(p, s, {flag: "wx", mode: 0o600});
const sbcl = process.env.SBCL || "sbcl";
const gst = process.env.GST || "gst";
function run(exe, args, cwd = root, env = {}) {
  const r = spawnSync(exe, args, {cwd, env: {...process.env, ...env}, encoding: "utf8",
    stdio: ["ignore", "pipe", "pipe"], timeout: 180000, maxBuffer: 4 * 1024 * 1024});
  if (r.error || r.status !== 0) throw new Error("Native command failed: " +
    path.basename(exe) + " exit=" + r.status + " " + String(r.error || r.stderr || r.stdout).slice(-1500));
  return r.stdout;
}
function verify(file, expected) {
  if (!hex.test(expected) || sha(file) !== expected) throw Error("Native artifact identity mismatch");
}
// The native kernel returns one canonically printed world form. Count its
// top-level definition entries; never evaluate the returned text in JS.
function countBindings(state) {
  const prefix = "(world (definitions";
  if (!state.startsWith(prefix)) throw Error("Native state format");
  let depth = 1, count = 0;
  for (let i = prefix.length; i < state.length; i++) {
    if (state[i] === "(") { if (depth === 1) count++; depth++; }
    else if (state[i] === ")" && --depth === 0) return count;
  }
  throw Error("Incomplete native state");
}
function nativeValue(text, expression) {
  const lines = text.split(/\r?\n/).filter(l => l.startsWith(expression + "\t"));
  if (lines.length !== 1) throw Error("Missing or ambiguous native result");
  return lines[0].slice(expression.length + 1);
}
const inBounds = s => typeof s === "string" && s.length > 0 && s.length <= 512 &&
  !/[\x00-\x1f\x7f]/.test(s);
class Host {
  constructor(prepared, session) {
    this.prepared = path.resolve(prepared);
    this.session = path.resolve(session);
    fs.mkdirSync(this.session, {mode: 0o700});
    this.world = path.join(this.prepared, "world");
    this.plasma = path.join(this.prepared, "plasma");
    this.userCore = path.join(this.world, "world.core");
    this.vortex = path.join(this.world, "smalltalk/symbolic-user.im");
    this.userPin = read(path.join(this.world, "world.expected.sha256")).trim();
    this.vortexPin = read(path.join(this.world, "smalltalk/symbolic-user.expected.sha256")).trim();
    verify(this.userCore, this.userPin);
    verify(this.vortex, this.vortexPin);
    const empty = path.join(this.session, "empty.sexp");
    write(empty, "");
    this.core = path.join(this.session, "symbolic.core");
    run(sbcl, ["--script", symbolic, "save", empty, this.core]);
    this.corePin = sha(this.core);
    this.serial = 0;
    this.generation = 0;
    this.authorityChain = null;
    this.vortexStatus = this.inspectVortex();
    this.checkpointCount = 0;
  }
  query(expression, domain, save = false) {
    if(this.serial>=10000)throw Error("Session query limit reached");
    const input = path.join(this.session, "query-" + (++this.serial) + ".sexp");
    write(input, expression + "\n");
    if (domain === "user") {
      verify(this.userCore, this.userPin);
      return nativeValue(run(sbcl, ["--noinform", "--core", this.userCore,
        path.join(this.world, "math"), input]), expression);
    }
    if (domain === "agent") {
      verify(this.vortex, this.vortexPin);
      return nativeValue(run(gst, ["-I", this.vortex, "-f", path.join(worldKernel, "query.st")],
        path.dirname(this.vortex), {PLUMBLINE_QUERY: input, LANG: "C.utf8", LC_ALL: "C.utf8"}), expression);
    }
    verify(this.core, this.corePin);
    const next = path.join(this.session, "next-" + this.serial + ".core");
    const args = ["--noinform", "--core", this.core, input];
    if (save) args.push(next);
    const response = nativeValue(run(sbcl, args), expression);
    if (save) {
      // A rejected or fuel-limited command cannot replace the previous image.
      if (response !== "reject" && response !== "limit") {
        const pin = sha(next);
        fs.renameSync(next, this.core);
        this.corePin = pin;
      } else fs.unlinkSync(next);
    }
    return response;
  }
  inspectVortex() {
    verify(this.vortex, this.vortexPin);
    const text = run(gst, ["-I", this.vortex, "-f", path.join(__dirname, "vortex-status.st")],
      path.dirname(this.vortex), {LANG: "C.utf8", LC_ALL: "C.utf8"});
    const match = /^VORTEX_STATUS epoch=(\d+) knowledge=(\d+) evidence=(\d+) outstanding=(\d+) chain_len=(\d+) hash=([a-f0-9]{64})$/m.exec(text);
    if (!match) throw Error("Vortex chain inspection failed");
    return {status:match[0], epoch:match[1], knowledge:match[2], evidence:match[3],
      outstanding:match[4], chain:match[5], hash:match[6]};
  }
  replayGeneration() {
    if (this.generation || fs.existsSync(path.join(this.session, "fixture"))) {
      throw Error("This fixture session has already attempted execution; create a fresh session");
    }
    // Vortex readiness is observational, not an ATS authorization.
    const agent = this.inspectVortex();
    if (agent.outstanding !== "0") throw Error("Vortex agent has outstanding goals");
    const d = path.join(this.session, "fixture");
    fs.mkdirSync(d, {mode: 0o700});
    const registryRoot = path.join(d, "registry");
    fs.mkdirSync(registryRoot, {mode: 0o700});
    const registry = hashText("PLUMBLINE-CLI-FIXTURE:" + crypto.randomBytes(32).toString("hex"));
    const policy = path.join(resonance, "deed/deed-spec.lisp");
    const policyPin = read(path.join(resonance, "deed/policy.sha256")).split(/\s/)[0];
    verify(policy, policyPin);
    const authority = path.join(this.plasma, "authority"), journal = path.join(this.plasma, "journal");
    const leaseHs = path.join(this.plasma, "lease-hs");
    const auth = args => run(authority, [journal, registryRoot, registry, ...args]);
    const empty = hashText("");
    auth(["init", "0", "1", empty, empty, "-", "-", "-"]);
    // Reuse the actual Haskell fixture provider and existing ATS journal.
    const deeds = ["worker-a", "worker-b"].map(worker => run(leaseHs,
      ["fixture", worker, "active", "compute,memory,verify", "-"])).join("");
    write(path.join(d, "issue.tsv"), deeds);
    write(path.join(d, "current.tsv"), deeds);
    write(path.join(d, "issue.time"), "100\n"); write(path.join(d, "current.time"), "101\n");
    const rows = read(path.join(this.plasma, "generation-cases.tsv")).split("\n").map(l => l.split("\t"));
    const row = rows.find(r => r[0] === "local-rule-30");
    if (!row || !/^[01]+$/.test(row[5]) || !/^[01]+$/.test(row[6]) || !/^[01]+$/.test(row[7])) throw Error("Native reference case missing");
    const attempt = path.join(d, "attempt");
    fs.mkdirSync(attempt, {mode: 0o700});
    const output = run(path.join(this.plasma, "generation"), [
      path.join(resonance, "plasma/host.sh"), attempt, "normal", row[6], row[5], row[7], "2"
    ], root, {
      PLASMA_AUTHORITY: authority, PLASMA_JOURNAL: journal,
      PLASMA_LEASE_C: path.join(this.plasma, "lease-c"), PLASMA_LEASE_HS: leaseHs,
      PLASMA_POLICY: policy, PLASMA_POLICY_PIN: policyPin, PLASMA_EPOCH: "1",
      PLASMA_SERIAL_START: "1", PLASMA_LEASE_EXPIRY: "150",
      PLASMA_REGISTRY_ROOT: registryRoot, PLASMA_REGISTRY: registry, PLASMA_DEED_SOURCE: d
    });
    write(path.join(d, "generation.log"), output);
    if (!/^GENERATION_STATUS=0$/m.test(output) || !/^GENERATION_RECORDS=1$/m.test(output) ||
      !/^GATE_CALLS=1,1,0$/m.test(output)) throw Error("Native generation did not commit");
    const receipt = path.join(attempt, "committed.tsv");
    const receiptHash = sha(receipt);
    if (!output.includes("AUTHORITY_RECEIPT_SHA256=" + receiptHash)) throw Error("Signed C99 receipt differs");
    const journalFile = path.join(registryRoot, registry, "journal");
    const status = run(journal, ["status", journalFile, registry]);
    if (status !== read(receipt) || !/^STATE\t1\t2\t0\t2\t0$/m.test(status)) throw Error("ATS journal did not conserve both leases");
    const head = /^HEAD\t(\d+)\t([a-f0-9]{64})$/m.exec(status);
    if (!head) throw Error("ATS replay head missing");
    this.generation = 1;
    this.authorityChain = {count:head[1], head:head[2], receipt:receiptHash, file:receipt, journal:journalFile, registry, objects:path.join(registryRoot,registry,"objects")};
    return agent.status + "\n" + output.trim() + "\n" +
      "ATS_LEASES=2/2 COMMITTED\nRESEARCH_FIXTURE=TRUE\nPRODUCTION_G7=UNSEALED";
  }
  stats() {
    const bindings = countBindings(this.query("(state)", "symbolic"));
    this.vortexStatus = this.inspectVortex();
    return "tick=" + this.generation + " bindings=" + bindings + " chain_len=" +
      this.vortexStatus.chain + " hash=" + this.vortexStatus.hash +
      " vortex_epoch=" + this.vortexStatus.epoch + " authority_chain_len=" +
      (this.authorityChain ? this.authorityChain.count : "0") + " scope=isolated-replay";
  }
  checkpoint() {
    verify(this.core, this.corePin);
    verify(this.vortex, this.vortexPin); verify(this.userCore, this.userPin);
    if(this.checkpointCount>=64)throw Error("Session checkpoint limit reached");
    const directory = path.join(this.session, "checkpoint-" + (++this.checkpointCount));
    fs.mkdirSync(directory, {mode: 0o700});
    const components = [["symbolic.core",this.core],["user.core",this.userCore],["vortex.im",this.vortex]];
    if (this.authorityChain) {
      components.push(["authority-status.tsv",this.authorityChain.file],["authority-registry/journal",this.authorityChain.journal]);
      fs.mkdirSync(path.join(directory,"authority-registry/objects"),{recursive:true,mode:0o700});
      for(const id of fs.readdirSync(this.authorityChain.objects).sort()){
        const object=path.join(this.authorityChain.objects,id);
        if(!hex.test(id)||!fs.lstatSync(object).isFile()||sha(object)!==id)throw Error("Invalid authority object");
        components.push(["authority-registry/objects/"+id,object]);
      }
    }
    const list = components.map(([name, file]) => {
      const dest = path.join(directory,name);
      fs.copyFileSync(file,dest,fs.constants.COPYFILE_EXCL);
      return {name,bytes:fs.statSync(dest).size,sha256:sha(dest)};
    });
    const manifest = path.join(directory,"manifest.json");
    write(manifest, JSON.stringify({domain:"PLUMBLINE-LOCAL-REPLAY-CHECKPOINT-1",generation:this.generation,
      components:list,registry:this.authorityChain ? this.authorityChain.registry : null,atomic_world_commit:false,production_authority:false},null,2)+"\n");
    if(this.authorityChain){
      const actual=run(path.join(this.plasma,"journal"),["status",path.join(directory,"authority-registry/journal"),this.authorityChain.registry]);
      if(actual!==read(path.join(directory,"authority-status.tsv")))throw Error("Checkpoint authority replay mismatch");
    }
    return "checkpoint=" + path.basename(directory) + " hash=" + sha(manifest) +
      " components=" + list.length + " status=UNSEALED (not an atomic world tick)";
  }
  invoke(command, args) {
    if (command === "lisp_stats" && args === undefined) return this.stats();
    if (command === "lisp_checkpoint" && args === undefined) return this.checkpoint();
    if (command !== "lisp_eval" || !args || Object.keys(args).join(",") !== "expr" || !inBounds(args.expr)) throw Error("Unsupported native request");
    const expr = args.expr;
    if (expr === "(orchestrator replay)") return this.replayGeneration();
    if (expr === "(agent status)") return this.inspectVortex().status;
    if (/^\(user /.test(expr)) return this.query(expr,"user");
    if (/^\(agent /.test(expr)) return this.query(expr,"agent");
    return this.query(expr,"symbolic",true);
  }
}
function server(host) {
  const assets = {"/":"index.html","/terminal.js":"terminal.js","/native-bridge.js":"native-bridge.js"};
  const s = http.createServer((req,res) => {
    const origin = "http://127.0.0.1:" + s.address().port;
    const send = (code, body, type = "application/json") => {
      res.writeHead(code,{"Content-Type":type,"Cache-Control":"no-store","X-Content-Type-Options":"nosniff"});res.end(body);
    };
    if (req.headers.host !== "127.0.0.1:" + s.address().port) return send(403,"{}");
    if (req.method === "GET" && Object.hasOwn(assets,req.url)) return send(200,read(path.join(__dirname,assets[req.url])),
      req.url === "/" ? "text/html; charset=utf-8" : "application/javascript; charset=utf-8");
    if (req.method !== "POST" || req.url !== "/invoke" || req.headers.origin !== origin ||
        req.headers["x-plumbline-command"] !== "1" || req.headers["content-type"] !== "application/json") return send(403,"{}");
    let data = "", bytes = 0;
    req.on("data",chunk=>{bytes+=chunk.length;if(bytes>8192)req.destroy();else data+=chunk;});
    req.on("end",()=>{try {
      const q=JSON.parse(data);
      if (!q || typeof q.command !== "string" || Object.keys(q).some(k=>!["command","args"].includes(k))) throw Error("Invalid request");
      send(200,JSON.stringify({result:host.invoke(q.command,q.args)}));
    } catch(error){send(400,JSON.stringify({error:String(error.message)}));}});
  });
  return s;
}
async function replay(host) {
  const s=server(host);
  await new Promise(resolve=>s.listen(0,"127.0.0.1",resolve));
  const origin="http://127.0.0.1:"+s.address().port;
  async function invoke(command,args,fail=false) {
    const response=await fetch(origin+"/invoke",{method:"POST",headers:{"Content-Type":"application/json","X-Plumbline-Command":"1","Origin":origin},body:JSON.stringify({command,args})});
    const data=await response.json();
    if(fail){assert.equal(response.status,400);return data.error;}
    assert.equal(response.status,200,data.error);
    console.log(command + (args ? " "+args.expr : "") + " => " + data.result);
    return data.result;
  }
  try {
    const html=await (await fetch(origin)).text();assert(html.includes("native-bridge.js"));
    assert((await invoke("lisp_stats")).includes("tick=0 bindings=0"));
    assert.equal(await invoke("lisp_eval",{expr:"(define x 3/4)"}),"ok");
    assert.equal(await invoke("lisp_eval",{expr:"(eval (add x 1/4))"}),"value 1");
    assert.equal(await invoke("lisp_eval",{expr:"(user sum 1/3 1/6)"}),"1/2");
    assert.equal(await invoke("lisp_eval",{expr:"(user ask LIVING SOCRATES)"}),"entailed");
    assert.equal(await invoke("lisp_eval",{expr:"(agent epoch current)"}),"1");
    assert((await invoke("lisp_eval",{expr:"(agent status)"})).includes("VORTEX_STATUS"));
    assert.equal(await invoke("lisp_eval",{expr:"(eval #.(+ 1 2))"}),"reject");
    const result=await invoke("lisp_eval",{expr:"(orchestrator replay)"});
    assert(result.includes("ATS_LEASES=2/2 COMMITTED"));
    assert((await invoke("lisp_stats")).includes("tick=1 bindings=1"));
    assert((await invoke("lisp_checkpoint")).includes("status=UNSEALED"));
    const checkpoint=path.join(host.session,"checkpoint-1");
    const manifest=JSON.parse(read(path.join(checkpoint,"manifest.json")));
    for(const component of manifest.components)verify(path.join(checkpoint,component.name),component.sha256);
    const fresh=path.join(host.session,"checkpoint-query.sexp");write(fresh,"(eval (mul x 4))\n");
    assert.equal(nativeValue(run(sbcl,["--noinform","--core",path.join(checkpoint,"symbolic.core"),fresh]),"(eval (mul x 4))"),"value 3");
    assert.equal(run(path.join(host.plasma,"journal"),["status",path.join(checkpoint,"authority-registry/journal"),manifest.registry]),read(path.join(checkpoint,"authority-status.tsv")));
    console.log("CHECKPOINT_FRESH_LISP_AND_AUTHORITY_REPLAY=PASS");
    assert((await invoke("lisp_eval",{expr:"(orchestrator replay)"},true)).includes("already attempted"));
    assert.equal(await invoke("lisp_eval",{expr:"(eval x)"}),"value 3/4");
    console.log("NATIVE_CLI_HTTP_REPLAY=PASS");
  } finally {s.close();}
}
async function main() {
  const [mode,prepared,session]=process.argv.slice(2);
  if (!["cli","serve","replay"].includes(mode)||!prepared||!session) throw Error("usage: node host.js cli|serve|replay PREPARED_DIR NEW_SESSION");
  const host=new Host(prepared,session);
  if(mode==="replay") return replay(host);
  if(mode==="serve") {const s=server(host);s.listen(0,"127.0.0.1",()=>console.log("http://127.0.0.1:"+s.address().port));return;}
  const rl=readline.createInterface({input:process.stdin,output:process.stdout,terminal:process.stdin.isTTY,prompt:"λ> "});
  rl.prompt();for await(const line of rl){try {
    if(line==="quit")break;
    if(line==="stats")console.log(host.invoke("lisp_stats"));
    else if(line==="seal!")console.log(host.invoke("lisp_checkpoint"));
    else if(line)console.log(host.invoke("lisp_eval",{expr:line}));
  } catch(e){console.error("! "+e.message);}rl.prompt();}rl.close();
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
