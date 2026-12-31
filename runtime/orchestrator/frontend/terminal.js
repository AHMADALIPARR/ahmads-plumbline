"use strict";

// Same three-command host contract as the recovered terminal.
// No JavaScript Lisp evaluator, network fallback, or simulated state.
const el = id => document.getElementById(id);
const output = el("output");
const input = el("expr");
const submit = el("submit");
const history = [];
let position = -1;
let busy = false;

function print(value, cls = "") {
  const line = document.createElement("div");
  line.className = cls;
  line.textContent = String(value);
  output.appendChild(line);
  while (output.childElementCount > 1000) output.firstElementChild.remove();
  output.scrollTop = output.scrollHeight;
}

async function invoke(command, args) {
  const core = (window.__TAURI__ && window.__TAURI__.core) || window.__PLUMBLINE_NATIVE_HOST__;
  if (!core || typeof core.invoke !== "function") {
    throw new Error("Native Lisp host is not connected");
  }
  if (!["lisp_eval", "lisp_stats", "lisp_checkpoint"].includes(command)) {
    throw new Error("Unsupported machine command");
  }
  const result = await core.invoke(command, args);
  if (typeof result !== "string") throw new Error("Unexpected native response type");
  return result;
}

function invalidateStats() {
  el("status").textContent = "BACKEND UNVERIFIED";
  el("stat-tick").textContent = "TICK: —";
  el("stat-bindings").textContent = "BINDINGS: —";
  el("stat-chain").textContent = "CHAIN: —";
  el("stat-seal").textContent = "SEAL: UNVERIFIED";
}

async function stats() {
  try {
    const value = await invoke("lisp_stats");
    const fields = value.match(/(?:^|\s)tick=(\d+)\b[\s\S]*?\bbindings=(\d+)\b[\s\S]*?\bchain_len=(\d+)\b/);
    if (!fields) throw new Error("Native stats format not recognized");
    el("status").textContent = "LISP HOST RESPONDING";
    el("stat-tick").textContent = "TICK: " + fields[1];
    el("stat-bindings").textContent = "BINDINGS: " + fields[2];
    el("stat-chain").textContent = "CHAIN: " + fields[3];
    const hash = value.match(/\bhash=([a-f0-9]{64})\b/i);
    // A returned digest is not proof of a verified WORM seal.
    el("stat-seal").textContent = hash
      ? "REPORTED HASH: " + hash[1].slice(0, 12) + "…"
      : "SEAL: UNVERIFIED";
    return value;
  } catch (error) {
    invalidateStats();
    throw error;
  }
}

async function exclusive(action, focus = false) {
  if (busy) return;
  busy = true;
  input.disabled = true;
  submit.disabled = true;
  try { await action(); }
  catch (error) { print("! " + String(error), "error"); }
  finally {
    busy = false;
    input.disabled = false;
    submit.disabled = false;
    if (focus) input.focus();
  }
}

async function handle(line) {
  if (line === "help") {
    print("Machine: seal!  stats  help  clear", "cyan");
    print("Expressions are passed unchanged to the recovered native Lisp host.", "dim");
    print("Up/down: history. Ctrl+C: clear current input, not terminate execution.", "dim");
    return;
  }
  if (line === "clear") { output.replaceChildren(); return; }
  if (line === "stats") { print(await stats(), "cyan"); return; }
  try {
    const result = line === "seal!"
      ? await invoke("lisp_checkpoint")
      : await invoke("lisp_eval", { expr: line });
    print((line === "seal!" ? "HOST CHECKPOINT RESPONSE: " : "=> ") + result,
          line === "seal!" ? "amber" : "result");
    await stats();
  } catch (error) {
    invalidateStats();
    throw error;
  }
}

el("repl").addEventListener("submit", event => {
  event.preventDefault();
  if (busy) return;
  const line = input.value.trim();
  if (!line) return;
  input.value = "";
  history.unshift(line);
  if (history.length > 1000) history.pop();
  position = -1;
  print("λ> " + line);
  void exclusive(() => handle(line), true);
});

input.addEventListener("keydown", event => {
  if (event.key === "ArrowUp" || event.key === "ArrowDown") {
    event.preventDefault();
    if (event.key === "ArrowUp") position = Math.min(history.length - 1, position + 1);
    else position = Math.max(-1, position - 1);
    input.value = position < 0 ? "" : history[position];
  } else if (event.ctrlKey && event.key.toLowerCase() === "c") {
    if (input.selectionStart === input.selectionEnd) {
      event.preventDefault();
      input.value = "";
      position = -1;
    }
  }
});

print("  ███████╗███╗   ██╗ █████╗ ██████╗ ██╗  ██╗██╗████████╗████████╗██╗   ██╗", "banner");
print("  ██╔════╝████╗  ██║██╔══██╗██╔══██╗██║ ██╔╝██║╚══██╔══╝╚══██╔══╝╚██╗ ██╔╝", "banner");
print("  ███████╗██╔██╗ ██║███████║██████╔╝█████╔╝ ██║   ██║      ██║    ╚████╔╝", "banner");
print("  ╚════██║██║╚██╗██║██╔══██║██╔═══╝ ██╔═██╗ ██║   ██║      ██║     ╚██╔╝", "dim");
print("  ███████║██║ ╚████║██║  ██║██║     ██║  ██╗██║   ██║      ██║      ██║", "dim");
print("  ╚══════╝╚═╝  ╚═══╝╚═╝  ╚═╝╚═╝     ╚═╝  ╚═╝╚═╝   ╚═╝      ╚═╝      ╚═╝", "dim");
print("VIRTUAL LISP MACHINE v0.1 — SOVEREIGN TICK RUNTIME", "amber");
print("Local frontend. Native host must supply lisp_eval, lisp_stats and lisp_checkpoint.", "dim");
print("Type help for machine commands.", "cyan");
void exclusive(async () => { await stats(); }, true);
