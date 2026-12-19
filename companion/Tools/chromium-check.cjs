// Developer-only integration test. An empty, throw-away Chrome for Testing
// profile, real native messaging and the shipping extension. Only the
// separately built test host is allowed. No real AI website or account.
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const vm = require("node:vm");
const crypto = require("node:crypto");
const {execFileSync} = require("node:child_process");
const assert = require("node:assert/strict");
const { setTimeout: wait } = require("node:timers/promises");
process.chdir(path.resolve(__dirname, ".."));
process.env.PLAYWRIGHT_BROWSERS_PATH = path.resolve(".build/browser-tools/browsers");
const { chromium } = require("../.build/browser-tools/node_modules/playwright");
const layout = require("./demo-layout.cjs");
const demo = process.argv.includes("--demo");
let frame = 0;
const samples = vm.runInNewContext(fs.readFileSync("Tools/web-fixtures.js","utf8") +
  "\n({config,wrong,last,first,task,headings})");
const source = path.resolve("Browser/Extension");
const manifest = JSON.parse(fs.readFileSync(path.join(source,"manifest.json")));
const id = crypto.createHash("sha256").update(Buffer.from(manifest.key,"base64")).digest("hex").slice(0,32)
  .replace(/./g,x => "abcdefghijklmnop"[parseInt(x,16)]);
const images = path.resolve(".build/ui");
fs.mkdirSync(images,{recursive:true});
const executable = path.resolve(".build/test/DoOnceBridge");
assert.ok(fs.readFileSync(executable).includes("DOONCE_FIXTURE_FOLDER"), "Build the test bridge first.");
const area = fs.mkdtempSync(path.join(os.tmpdir(),"DoOnceBrowser-"));
// Exercise the actual installation layout. A developer binary in a protected
// Desktop checkout is not a reliable native messaging installation.
const home = path.join(area,"Test Home");
const support = path.join(home,"Library/Application Support");
const user = path.join(support,"Google/Chrome");
const extension = path.join(support,"DoOnce Browser/Extension");
const storage = path.join(area,"TestDictionary");
const settings = path.join(storage,"preferences.json");
const host = "local.doonce.preferences";
function install() {
  const kit=path.join(area,"Local kit");
  fs.mkdirSync(home,{mode:0o700});
  fs.mkdirSync(kit,{mode:0o700});
  fs.cpSync(source,path.join(kit,"Extension"),{recursive:true});
  fs.copyFileSync(executable,path.join(kit,"DoOnceBridge"));
  const tool=path.join(kit,"Install for Chrome.command");
  fs.copyFileSync("Browser/Install for Chrome.command",tool);
  execFileSync("/bin/bash",[tool],{cwd:kit,env:{HOME:home},stdio:"pipe"});
  const saved=JSON.parse(fs.readFileSync(path.join(user,"NativeMessagingHosts",host+".json")));
  assert.deepEqual(saved.allowed_origins,["chrome-extension://"+id+"/"]);
  assert.equal(saved.path,path.join(support,"DoOnce Browser/DoOnceBridge"));
}
function fixture(spec, modern) {
  const provider=Object.keys(samples.config).find(name=>samples.config[name]===spec);
  const body=demo ? layout(provider,frame,spec.shell) : `<meta charset="utf-8"><style>body{font:16px system-ui;background:#f8f9fb;color:#14191c;margin:28px}
    main{max-width:685px;margin:auto}user-query,model-response,message-content,rich-textarea{display:block}
    header{font-weight:600;font-size:13px;color:#536474;margin-bottom:28px}
    section{min-height:330px}.target{white-space:pre-wrap;line-height:1.6;margin:14px 0}
    [contenteditable]{background:white;border-radius:14px;min-height:45px;padding:16px}
    button{margin-top:8px;font-size:14px;padding:6px 12px}
    </style><main><header>DoOnce · Local browser test · Fictional messages</header>
    <section></section>${spec.shell}<input type=email aria-label="Login"></main>`;
  return `<!doctype html>${body}
    <script>
    const fixture=${JSON.stringify(spec)};
    const feed=document.querySelector("section");
    const editor=document.querySelector("[contenteditable]");
    const send=document.querySelector("button");
    let count=0;
    function post(e) {
      e.preventDefault();
      if(!editor.innerText) return;
      count++;
      const text=editor.innerText;
      editor.textContent="";
      if (${modern ? "true" : "false"}) {
        const layout=${JSON.stringify(samples.headings)};
        const chat=document.createElement("main");
        chat.innerHTML='<section aria-label="Conversation"><div>'+layout.user+layout.assistant+layout.toolbar+
          '</div><div><h4 class="sr-only">Latest response</h4><div>'+fixture.shell+'</div></div></section>';
        const nextEditor=chat.querySelector('[contenteditable]');
        nextEditor.setAttribute('aria-label','Work with ChatGPT');
        nextEditor.innerHTML='<p class="placeholder"><span class="ProseMirror-widget" contenteditable="false">Try another question</span><img class="ProseMirror-separator"><br class="ProseMirror-trailingBreak"></p>';
        const [mine,reply]=chat.querySelectorAll('.target');
        mine.textContent=text;
        reply.innerHTML=layout.table.replace('<th>Marks</th>', '<th>Mark</th>');
        document.querySelector("main").replaceWith(chat);
        chat.querySelector("[contenteditable]").focus();
        setTimeout(()=>history.pushState({}, "", fixture.next),1650);
        return;
      }
      if(count===1)history.pushState({}, "", fixture.next);
      feed.insertAdjacentHTML("beforeend",fixture.user);
      feed.lastElementChild.querySelector(".target").textContent=text;
      feed.insertAdjacentHTML("beforeend",fixture.assistant);
      const last=feed.lastElementChild;
      last.setAttribute("aria-busy","true");
      last.querySelector(".target").textContent="Writing";
      setTimeout(()=>{
        last.querySelector(".target").textContent=text.startsWith("Mark this.")?${JSON.stringify(samples.wrong)}:${JSON.stringify(demo ? "Got it." : samples.first)};
        last.removeAttribute("aria-busy");
      },350);
      editor.focus();
    }
    editor.addEventListener("keydown", e=>{if(e.key==="Enter"&&!e.shiftKey)post(e)});
    send.addEventListener("click",post);
    </script>`;
}
async function eventually(predicate,message,ms=5500) {
  const stop = Date.now()+ms;
  while (Date.now()<stop) {
    const value = await predicate();
    if(value) return value;
    await wait(80);
  }
  throw new Error(message);
}
async function run() {
  let context;
  let page;
  let net = 0;
  let served = 0;
  let modern = false;
  const errors = [];
  try {
    install();
    context = await chromium.launchPersistentContext(user,{
      channel:"chromium",headless:true,viewport:{width:1240,height:780},
      recordVideo:demo ? {dir:area,size:{width:1240,height:780}} : undefined,
      args:["--disable-extensions-except="+extension,"--load-extension="+extension,
        "--host-resolver-rules=MAP * ~NOTFOUND","--disable-background-networking","--disable-sync"],
      env:{...process.env,DOONCE_FIXTURE_FOLDER:storage}
    });
    console.log("Chrome for Testing",context.browser().version());
    await context.route("**/*",async route=>{
      const req=route.request();
      const item=Object.values(samples.config).find(variant=>variant.initial===req.url());
      if(item && req.resourceType()==="document") {
        served++;
        return route.fulfill({contentType:"text/html",body:fixture(item,modern)});
      }
      net++;
      await route.abort();
    });
    page=demo ? await context.newPage() : context.pages()[0] || await context.newPage();
    page.on("pageerror",e=>errors.push(e.message));
    page.on("console",m=>{if (m.type()==="error")errors.push(m.text().slice(0,150))});
    const accessibility=await context.newCDPSession(page);
    const visible=async()=> (await accessibility.send("Accessibility.getFullAXTree")).nodes
      .filter(n=>!n.ignored && n.role.value==="StaticText").map(n=>n.name.value).join("\n");
    const saved=()=>fs.existsSync(settings) && JSON.parse(fs.readFileSync(settings)).entries[0]?.choice;
    const open=async name=>{
      await page.goto(samples.config[name].initial);
      await page.bringToFront();
      await page.locator("[contenteditable=true]").focus();
      await page.waitForFunction(()=>document.hasFocus());
      return page.locator("[contenteditable=true]");
    };
    let editor=await open("ChatGPT");
    if (demo) {
      const video=page.video();
      for (const [name, text] of [["ChatGPT",samples.last],["Claude",samples.task],
          ["Gemini",samples.first],["ChatGPT",samples.task]]) {
        if (frame) editor=await open(name);
        await wait(780);
        await editor.pressSequentially(text,{delay:frame%2 ? 85:45});
        if (frame===1) {
          await eventually(async()=> (await editor.innerText()).includes("final line"),"instruction");
          await page.screenshot({path:path.join(images,"automatic-draft.png")});
          await wait(1850);
          await page.getByRole("button",{name:/^Send/}).click();
        } else {
          if (frame!==3) await wait(600);
          await editor.press("Enter");
        }
        if (frame%2) {
          await eventually(async()=> (await visible()).includes("Corrected on this Mac"),"no correction");
          assert.ok((await visible()).includes("15.5/20"));
          assert.equal((await page.locator("section .target").allInnerTexts())[0].includes("final line"),frame===1);
        } else {
          await eventually(async()=> (await visible()).includes("Saved on this Mac"),"no receipt");
          assert.equal(saved(),frame===0 ? "scoreLast":"scoreFirst");
        }
        await wait(680);
        await page.screenshot({path:path.join(images,"automatic-"+frame+".png")});
        await wait(frame%2 ? 2400:1250);
        frame++;
      }
      await page.close();
      await video.saveAs(path.join(images,"DoOnce demo.webm"));
      assert.equal(served,4);
      assert.deepEqual(errors,[]);
      console.log("PASS · four scenes recorded on isolated local pages");
      return;
    }
    await editor.fill(samples.task);
    await wait(820);
    assert.equal(await editor.innerText(),samples.task);
    await editor.press("Enter");
    await wait(2200);
    assert.deepEqual(await page.locator("section .target").allInnerTexts(),[samples.task,samples.wrong]);
    assert.equal((await visible()).includes("on this Mac"),false);
    assert.equal(saved(),false);
    console.log("PASS · same request, same wrong answer and empty dictionary produced no intervention");
    editor=await open("ChatGPT");
    await editor.pressSequentially(samples.last,{delay:6});
    await wait(650);
    assert.equal(saved(),false,"Unsent text reached storage");
    await editor.press("Enter");
    await eventually(()=>saved()==="scoreLast","No confirmed rule in browser test store");
    await eventually(async()=> (await visible()).includes("Saved on this Mac"),"No learning receipt");
    await page.screenshot({path:path.join(images,"chrome-learn.png")});
    console.log("PASS · confirmed teaching on Enter, actual pipe and user-visible receipt");
    for (const name of ["Claude","Gemini","ChatGPT"]) {
      for (const fast of [false,true]) {
        editor=await open(name);
        await editor.pressSequentially(samples.task,{delay:7});
        const t=Date.now();
        if (!fast) {
          await eventually(async()=> (await editor.innerText()).includes("final line"),name+" no insertion");
          assert.equal((await editor.innerText()).split("Preferences for this reply").length,2);
          assert.equal(await page.locator("section .target").count(),0,"Extension submitted the draft");
          console.log("  visible after",Date.now()-t,"ms");
          await page.getByRole("button",{name:/^Send/}).click();
        } else {
          await editor.press("Enter");
        }
        await eventually(async()=> (await visible()).includes("Corrected on this Mac"),name+" no correction, fast="+fast);
        const messages=await page.locator("section .target").allInnerTexts();
        assert.equal(messages.length,2);
        assert.equal(messages[0].includes("final line"),!fast);
        assert.equal(messages[1],samples.wrong);
        assert.ok((await visible()).includes("15.5/20"));
        assert.ok((await visible()).includes(fast ? "Reply check only" : "Instruction sent"));
        assert.equal(await editor.innerText(),"");
        assert.ok(await editor.evaluate(node=>document.activeElement===node));
        if (name==="Gemini" && !fast) await page.screenshot({path:path.join(images,"chrome-reply.png")});
        console.log("PASS ·",name,fast ? "immediate Enter" : "ordinary click","· visible local correction and intact original");
      }
    }
    editor=await open("Claude");
    await editor.fill(samples.first);
    await page.getByRole("button",{name:/^Send/}).click();
    await eventually(()=>saved()==="scoreFirst","reversal failed");
    editor=await open("Gemini");
    await editor.fill(samples.task);
    await eventually(async()=> (await editor.innerText()).includes("first line"),"new choice missing");
    await editor.press("Meta+z");
    await wait(2100);
    assert.equal(await editor.innerText(),samples.task,"Undo reinserted instructions");
    await editor.fill("Mark this as unread.");
    await wait(750);
    assert.equal(await editor.innerText(),"Mark this as unread.");
    await page.locator("[type=email]").fill("Mark this.");
    await wait(550);
    assert.equal(await page.locator("[type=email]").inputValue(),"Mark this.");
    assert.equal((await visible()).includes("Corrected on this Mac"),false);
    console.log("PASS · reversal, real Undo, excluded prompt, unrelated field");
    await editor.fill(samples.task);
    await editor.press("Enter");
    await wait(430);
    await page.locator("[type=email]").focus();
    await wait(1800);
    assert.equal((await visible()).includes("Corrected on this Mac"),false,"check continued in login");
    console.log("PASS · focus leaving the chat for a login field cancelled the pending check");
    editor=await open("Gemini");
    await page.evaluate(()=>{
      const toggle=document.createElement("button");
      toggle.setAttribute("aria-label","Turn off temporary chat");
      document.body.appendChild(toggle);
    });
    await editor.fill(samples.last);
    await editor.press("Enter");
    await wait(850);
    assert.equal(saved(),"scoreFirst","Temporary Gemini chat changed a rule");
    assert.equal((await visible()).includes("Saved on this Mac"),false);
    await editor.fill(samples.task);
    await wait(850);
    assert.equal(await editor.innerText(),samples.task,"Temporary chat modified");
    console.log("PASS · Gemini temporary mode without any private URL parameter");
    modern = true;
    editor = await open("ChatGPT");
    await editor.fill(samples.task);
    await eventually(async()=> (await editor.innerText()).includes("first line"),"modern heading insertion");
    await editor.press("Enter");
    await eventually(async()=> (await visible()).includes("Corrected on this Mac"),"heading layout response",8000);
    assert.ok((await visible()).includes("Total: 12/20"));
    assert.equal(await page.locator("table tr").count(),4);
    assert.equal(await page.locator("section .target p").innerText(),"Total: 12/20");
    await editor.fill(samples.task);
    await eventually(async()=> (await editor.innerText()).includes("first line"),"follow-up insertion");
    console.log("PASS · ChatGPT heading layout, delayed ID, Mark table, placeholder and follow-up");
    assert.deepEqual(errors,[]);
    assert.ok(context.serviceWorkers().some(worker=>worker.url()==="chrome-extension://"+id+"/worker.js"));
    console.log("PASS · "+served+" local fixture documents · "+net+" other requests refused · no provider connections");
  } catch(err) {
    if(page) {
      try { await page.screenshot({path:path.join(images,"chrome-failure.png")}); } catch {}
      console.error("worker", context.serviceWorkers().map(w=>w.url()), "page failures", errors);
      const worker = context.serviceWorkers().find(w=>w.url()==="chrome-extension://"+id+"/worker.js");
      if (worker) {
        const health=await worker.evaluate(() => new Promise(resolve=>{
          const p=chrome.runtime.connectNative("local.doonce.preferences");
          p.onDisconnect.addListener(()=>resolve(chrome.runtime.lastError?.message || "Closed"));
          p.onMessage.addListener(r=>{ resolve(r.result?.kind); p.disconnect(); });
          p.postMessage({provider:"ChatGPT",id:1,op:"plan",text:"Hello."});
          setTimeout(()=>resolve("Timeout"),2500);
        }));
        console.error("Disposable profile pipe",health,"reference store exists",fs.existsSync(storage));
      }
    }
    throw err;
  } finally {
    if(context) await context.close();
    fs.rmSync(area,{recursive:true,force:true});
  }
}
run().catch(error=>{console.error(error);process.exitCode=1;});
