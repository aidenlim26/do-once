// All bridge tests run against a separately compiled binary, with a unique
// private temporary store. Never touch the logged-in user's browser profile.
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { spawn, spawnSync } = require("node:child_process");
const fs = require("node:fs");
const vm = require("node:vm");
const { createHash } = require("node:crypto");
const { tmpdir } = require("node:os");
const { join } = require("node:path");
const { once } = require("node:events");
const extension = "Browser/Extension/";
const read = file => fs.readFileSync(extension + file, "utf8");
const manifest = JSON.parse(read("manifest.json"));
const extensionID = createHash("sha256").update(Buffer.from(manifest.key, "base64")).digest("hex")
  .slice(0, 32).replace(/./g, x => "abcdefghijklmnop"[parseInt(x, 16)]);
const origin = "chrome-extension://" + extensionID + "/";
const host = ".build/test/DoOnceBridge";
const sites = vm.runInNewContext(read("sites.js") + "\nDoOnceSites", { URL });
const providers = ["ChatGPT", "Claude", "Gemini"];

function folder(t) {
  const dir = fs.mkdtempSync(join(tmpdir(), "DoOnceChat-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  return join(dir, "Local");
}
function bridge(t, storage, provider) {
  const proc = spawn(host, [origin], { env: { DOONCE_FIXTURE_FOLDER: storage } });
  let id = 0;
  let log = "";
  proc.stderr.on("data", bytes => { log += bytes; });
  t.after(async () => {
    proc.stdin.end();
    if (proc.exitCode === null) await once(proc, "exit");
    assert.equal(log, "");
    assert.equal(proc.exitCode, 0);
  });
  async function receive(size) {
    for (;;) {
      const data = proc.stdout.read(size);
      if (data) return data;
      assert.equal(proc.stdout.readableEnded, false);
      await Promise.race([once(proc.stdout, "readable"),
        new Promise((_, reject) => setTimeout(() => reject(new Error("Bridge timeout")), 3000).unref())]);
    }
  }
  return async msg => {
    const json = Buffer.from(JSON.stringify({ provider, id: ++id, ...msg }));
    const header = Buffer.alloc(4);
    header.writeUInt32LE(json.length);
    proc.stdin.write(header);
    proc.stdin.write(json);
    const size = (await receive(4)).readUInt32LE();
    assert.ok(size <= 256000);
    const reply = JSON.parse(await receive(size));
    assert.equal(reply.id, msg.id ?? id);
    return reply.result;
  };
}
const teach = "Don't put total score first when marking.";
const change = "Change: put total score first when marking";
const query = "Mark this.";
const wrong = "Total: 17.5/20\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3";
async function learn(rpc, text = teach) {
  const plan = await rpc({ op: "plan", text });
  assert.equal(plan.kind, "ready");
  assert.equal(plan.suffix, undefined);
  return rpc({ op: "confirm", token: plan.token, text });
}

test("manifest and worker deny broad origins, storage, private tabs, frames and malformed operations", () => {
  assert.deepEqual(manifest.permissions, ["nativeMessaging"]);
  assert.equal(manifest.incognito, "not_allowed");
  assert.deepEqual(manifest.content_scripts[0].matches,
    ["https://chatgpt.com/*", "https://claude.ai/*", "https://gemini.google.com/*"]);
  for (const file of [...manifest.content_scripts[0].js, manifest.background.service_worker]) {
    assert.doesNotMatch(read(file), /XMLHttpRequest|\bfetch\s*\(|\bWebSocket|sendBeacon|innerHTML|clipboard\.|preventDefault|\.submit\(|\.click\(|console\.|localStorage|sessionStorage|indexedDB|chrome\.storage/);
  }
  let accept;
  let opened = 0;
  let command;
  const event = () => ({ addListener(handler) { this.handler = handler; } });
  const chrome = { runtime: { id: extensionID, onConnect: { addListener(cb) { accept = cb; } },
    connectNative(name) {
      assert.equal(name, "local.doonce.preferences");
      opened++;
      return { onMessage: event(), onDisconnect: event(), disconnect() {}, postMessage(msg) { command = msg; } };
    } } };
  vm.runInNewContext(read("worker.js"), { chrome, importScripts() {}, DoOnceSites: sites, URL, TextEncoder });
  const good = { id: extensionID, url: "https://chatgpt.com/", origin: "https://chatgpt.com",
    frameId: 0, tab: { active: true, incognito: false } };
  function connect(fields) {
    const port = { name: "doonce-chat", sender: { ...good, ...fields }, onMessage: event(),
      onDisconnect: event(), disconnected: false, disconnect() { this.disconnected = true; } };
    accept(port);
    return port;
  }
  for (const fields of [{ id: "other" }, { frameId: 1 }, { origin: "https://claude.ai" },
    { url: "https://chatgpt.com/share/abc" }, { tab: { incognito: true, active: true } }, { tab: { active: false } }]) {
    assert.ok(connect(fields).disconnected);
  }
  assert.equal(opened, 0);
  const port = connect({});
  assert.equal(opened, 1);
  port.onMessage.handler({ id: 1, op: "plan", text: query, provider: "Claude", url: "hidden" });
  assert.equal(command.provider, "ChatGPT");
  assert.equal(command.url, undefined);
  port.onMessage.handler({ id: 2, op: "plan", text: "a".repeat(601) });
  assert.ok(port.disconnected);
  for (const op of ["eval", "read", "write", "__proto__", "upload", "send"]) {
    const other = connect({});
    other.onMessage.handler({ id: 1, op });
    assert.ok(other.disconnected);
  }
});

test("only ordinary chat URLs, with one new-chat transition", () => {
  for (const [provider, blank, chat] of [
    ["ChatGPT", "https://chatgpt.com/", "https://chatgpt.com/c/134-abc"],
    ["Claude", "https://claude.ai/new", "https://claude.ai/chat/001-a"],
    ["Gemini", "https://gemini.google.com/app", "https://gemini.google.com/app/12a"],
    ["Gemini", "https://gemini.google.com/u/0/app", "https://gemini.google.com/u/0/app/12a"]
  ]) {
    assert.equal(sites.identify(blank), provider);
    assert.equal(sites.identify(chat), provider);
    assert.ok(sites.transition(sites.route(blank), sites.route(chat)));
    assert.ok(!sites.transition(sites.route(chat), sites.route(blank)));
    assert.ok(!sites.transition(sites.route(chat), sites.route(chat + "2")));
  }
  for (const url of ["http://chatgpt.com/", "https://chatgpt.com.example.com/", "https://claude.ai/login",
    "https://chatgpt.com:444/", "https://gemini.google.com/", "https://chatgpt.com/g/g-id",
    "https://claude.ai/code", "https://gemini.google.com/share/abc", "https://chatgpt.com/auth/login",
    "https://chatgpt.com/?temporary-chat=true", "https://gemini.google.com/app?temporary=1",
    "https://chatgpt.com/?temporaryChat=1","https://gemini.google.com/app?Temporary_chat",
    "https://claude.ai/new?incognito=false&incognito=true","https://claude.ai/new?incognito",
    "https://user:pass@claude.ai/new", "about:blank", "file:///app"]) assert.equal(sites.identify(url), null);
});

test("host rejects unexpected origins, partial, malformed and oversized packets", t => {
  const storage = folder(t);
  const regular = Buffer.from(JSON.stringify({ id:1, provider:"ChatGPT", op:"plan", text:teach }));
  const header = Buffer.alloc(4);
  header.writeUInt32LE(regular.length);
  for (const [arg, input] of [["chrome-extension://other/", Buffer.concat([header,regular])],
    [origin, Buffer.from([1,0,0,0,0])], [origin, Buffer.from([255,255,255,255])], [origin, header],
    [origin, Buffer.from([5,0])]]) {
    const result = spawnSync(host, [arg], { input, env:{ DOONCE_FIXTURE_FOLDER: storage }, timeout: 3000 });
    assert.equal(result.status, 0);
    assert.equal(result.stdout.length + result.stderr.length, 0);
  }
  assert.ok(!fs.existsSync(storage));
});

test("a confirmed correction carries across all nine ordered provider pairs and quick sends", async t => {
  for (const from of providers) {
    const storage = folder(t);
    const teacher = bridge(t, storage, from);
    const saved = await learn(teacher);
    assert.equal(saved.kind, "saved");
    for (const provider of providers) {
      const rpc = bridge(t, storage, provider);
      for (const fast of [true, false]) {
        const { token, suffix } = await rpc({ op: "plan", text:query });
        assert.match(suffix, /final line/);
        assert.doesNotMatch(suffix, /[\n\r]/);
        const confirmation = await rpc({ op: "confirm", token, text: query + (fast ? "" : suffix) });
        assert.equal(confirmation.kind, "watch");
        const check = await rpc({ op: "check", token, text:wrong });
        assert.equal(check.kind, "repaired");
        assert.equal(check.prepared,!fast);
        assert.match(check.corrected, /Total: 15\.5\/20$/);
        assert.equal((await rpc({ op: "check", token, text:wrong })).kind, "cancelled");
      }
    }
    const file = join(storage, "preferences.json");
    assert.deepEqual(fs.readdirSync(storage), ["preferences.json"]);
    assert.equal(fs.statSync(file).mode & 0o777, 0o600);
    const contents = fs.readFileSync(file, "utf8");
    for (const text of [teach, query, "17.5", "Q1", "Gemini", "Claude", "ChatGPT"]) assert.ok(!contents.includes(text));
  }
});

test("no learning from a paused draft, a quoted line, a mismatched echo or an answer", async t => {
  const storage = folder(t);
  const rpc = bridge(t, storage, "Claude");
  for (const text of ['“' + teach + '”', "She said put the total first.", "Put the total first just this time.", "Look up a phone number."]) {
    assert.equal((await rpc({ op: "plan", text })).kind, "ignore");
  }
  let plan = await rpc({ op: "plan", text:teach });
  assert.equal((await rpc({ op: "check", token:plan.token, text:teach })).kind, "cancelled");
  plan = await rpc({ op: "plan", text:teach });
  assert.equal((await rpc({ op: "confirm", token:plan.token, text:change })).kind, "cancelled");
  assert.equal((await rpc({ op: "plan", text:query })).kind, "ignore");
  assert.equal(fs.existsSync(join(storage, "preferences.json")), false);
  assert.equal((await learn(rpc)).kind, "saved");
  plan = await rpc({ op: "plan", text:query });
  assert.equal((await rpc({ op: "check", token:plan.token, text:wrong })).kind, "cancelled");
  plan = await rpc({ op: "plan", text:query });
  await rpc({ op: "confirm", token:plan.token, text:query });
  const answer = await rpc({ op:"check", token:plan.token, text:change });
  assert.equal(answer.kind, "blocked");
  assert.equal(answer.corrected, undefined);
  assert.match((await rpc({ op:"plan", text:query })).suffix, /final line/);
});

test("dictionary revision, isolation, undo and explicit reversal", async t => {
  const storage = folder(t);
  const a = bridge(t, storage, "ChatGPT");
  const b = bridge(t, storage, "Gemini");
  const old = await learn(a);
  const turn = await a({ op:"plan", text:query });
  assert.equal((await a({ op:"confirm", text:query, token:turn.token })).kind, "watch");
  const update = await learn(b, change);
  assert.equal(update.kind, "saved");
  assert.equal((await a({ op:"check", text:wrong, token:turn.token })).kind, "cancelled");
  assert.equal((await a({ op:"undo", token:old.token })).kind, "unavailable");
  assert.match((await a({ op:"plan", text:query })).suffix, /first line/);
  assert.equal((await b({ op:"undo", token:update.token })).kind, "undone");
  assert.equal((await b({ op:"undo", token:update.token })).kind, "cancelled");
  assert.match((await a({ op:"plan", text:query })).suffix, /final line/);
  assert.equal((await a({ op:"plan", text:query, provider:"Claude" })).kind, "cancelled");
  assert.equal((await a({ op:"plan", text:query, id:1 })).kind, "cancelled");
});
