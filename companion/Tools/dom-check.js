// Compiled as the body of WebKit's callAsyncJavaScript function. All labels,
// controls, old rows, sends and responses below belong to this test.
const log = [];
let connections = 0;
const expect = (value, detail) => { if (!value) throw Error(detail); };
function fixture(provider, old = false) {
  const spec = config[provider];
  const connection = String(++connections);
  document.body.innerHTML = '<style>user-query,model-response,message-content,rich-textarea { display:block } [contenteditable] { min-height:24px } .target{white-space:pre-wrap}</style><main><section id=feed></section><input type=email placeholder="Email"><textarea aria-label="Search"></textarea>' + spec.shell + '</main>';
  const page = DoOncePage(document, provider);
  const editor = page.composer();
  expect(editor, provider + " editor missing");
  expect(!page.eligible(document.querySelector("input")) && !page.eligible(document.querySelector("textarea")), "other field eligible");
  const button = document.querySelector("button");
  expect(page.isSend(button,editor),provider + " Send not recognised");
  const previous = editor.getAttribute("aria-label");
  editor.setAttribute("aria-label", "Search");
  expect(!page.eligible(editor), "search field eligible");
  editor.setAttribute("aria-label", previous);
  const feed = document.querySelector("#feed");
  const data = { time: 0, active: true, page, editor, button, feed, seen: [], operations: [], href: old ? spec.next : spec.initial };
  const timers = new Map();
  let next = 0, id = 0;
  const controller = DoOnceActivation({
    page, now: () => data.time, active: () => data.active, route: () => DoOnceSites.route(data.href),
    defer(fn, ms) { const key = ++next; timers.set(key, { fn, at: data.time + ms }); return key; },
    cancelTimer(key) { timers.delete(key); },
    show(result, undo) { data.seen.push(result); data.undo = undo; },
    hide() {}, close() {},
    async call(request) {
      data.operations.push(request.op);
      const result = await window.webkit.messageHandlers.fixture.postMessage({ provider, connection, id: ++id, ...request });
      return result;
    }
  });
  data.controller = controller;
  data.advance = async ms => {
    const until = data.time + ms;
    for (let i = 0; timers.size && i < 80; ++i) {
      const [key, job] = Array.from(timers).sort((a,b) => a[1].at - b[1].at)[0];
      if (job.at > until) break;
      timers.delete(key);
      data.time = job.at;
      await job.fn();
    }
    data.time = until;
  };
  data.type = (text, composing = false) => {
    editor.textContent = text;
    editor.focus();
    const range = document.createRange();
    range.selectNodeContents(editor); range.collapse(false);
    document.getSelection().removeAllRanges(); document.getSelection().addRange(range);
    controller.input(editor, composing);
  };
  data.row = (markup, text) => {
    feed.insertAdjacentHTML("beforeend", markup);
    const target = feed.lastElementChild.querySelector(".target");
    target.textContent = text;
    return target;
  };
  if (old) {
    const prior = [data.row(spec.user, "Unknown previous user"),data.row(spec.assistant, "Unknown previous answer")];
    for (const node of prior) {
      Object.defineProperty(node, "innerText", { get() { throw Error("Earlier turn body read"); } });
    }
  }
  data.submit = (override) => {
    const text = page.raw(editor);
    controller.send(editor);
    controller.send(editor); // keydown followed by form submit must not double bind
    editor.textContent = "";
    data.href = spec.next;
    return data.row(spec.user, override ?? text);
  };
  data.reply = (text, busy = false) => {
    const body = data.row(spec.assistant,text);
    if (busy) body.setAttribute("aria-busy","true");
    return body;
  };
  return data;
}
try {
  for (const provider of Object.keys(config)) {
    const teach = fixture(provider);
    teach.type(last);
    await teach.advance(2000);
    expect(teach.operations.join() === "plan" && !teach.seen.length, "unsent was saved");
    teach.submit();
    teach.reply(first);
    await teach.advance(200);
    expect(teach.seen.at(-1)?.kind === "saved", provider + " saved: " + JSON.stringify(teach.seen));
    expect(teach.operations.join() === "plan,confirm", "read assistant while teaching");
    for (const target of Object.keys(config)) {
      for (const fast of [false,true]) {
        const f = fixture(target,fast);
        f.type(task);
        await f.advance(fast ? 50 : 600);
        const inserted = f.page.raw(f.editor);
        expect(fast ? inserted === task : inserted.includes("final line"), target + " editor insertion: " + inserted + " " + f.operations);
        f.submit();
        const reply = f.reply(wrong,true);
        await f.advance(2000);
        expect(!f.seen.length && f.operations.join() === "plan,confirm",target + " while streaming: " + f.operations);
        reply.removeAttribute("aria-busy");
        await f.advance(500);
        expect(!f.seen.length, "unstable body used");
        await f.advance(1500);
        expect(f.seen.at(-1)?.kind === "repaired" && f.seen.at(-1).corrected.endsWith("Total: 15.5/20"),
          provider + " to " + target + " reply: " + JSON.stringify(f.seen) + " " + f.operations);
        expect(f.operations.join() === "plan,confirm,check" && reply.innerText === wrong, "unexpected side effects");
      }
    }
    const reverse = fixture(provider);
    reverse.type(first);
    reverse.submit();
    await reverse.advance(200);
    expect(reverse.seen.at(-1)?.kind === "saved", "reversal");
    const reuse = fixture(provider);
    reuse.type(task);
    await reuse.advance(500);
    expect(reuse.page.raw(reuse.editor).includes("first line"), "reversal not applied");
    const undo = document.execCommand("undo");
    expect(undo && reuse.page.raw(reuse.editor) === task, "editor undo failed");
    reuse.controller.input(reuse.editor,false);
    await reuse.advance(3000);
    expect(reuse.page.raw(reuse.editor) === task && !reuse.controller.editor(), "undone suffix returned");
    reuse.editor.textContent = "";
    reuse.controller.begin(reuse.editor);
    reuse.type(task);
    await reuse.advance(700);
    expect(reuse.page.raw(reuse.editor).includes("first line"),"Undo incorrectly carried into a fresh draft");
    await reverse.undo();
    expect(reverse.seen.at(-1)?.kind === "undone", "dictionary undo failed");
    // Restore a distinct teaching state for the next provider.
    const flip = fixture(provider);
    flip.type(first);
    flip.submit();
    await flip.advance(150);
    expect(flip.seen.at(-1)?.kind === "saved", "fixture reset failed");
    log.push("PASS · " + provider + " fixture → all three editors · pause, 50 ms send, reversal, two forms of undo");
  }
  for (const provider of Object.keys(config)) {
    for (const danger of ["blur","chat switch","wrong echo","busy","no copy","another user","new draft","selection","composition","code","newer answer","old list vanished"]) {
      const f = fixture(provider,true);
      f.type(task,danger === "composition");
      if (danger === "selection") document.getSelection().selectAllChildren(f.editor);
      if (["selection","composition"].includes(danger)) {
        await f.advance(2000);
        expect(f.page.raw(f.editor) === task, danger + " changed");
        continue;
      }
      f.submit(danger === "wrong echo" ? "Mark my other work." : undefined);
      const body = f.reply(wrong, danger === "busy");
      if (danger === "blur") f.active = false;
      if (danger === "chat switch") f.href += "2";
      if (danger === "no copy") f.feed.lastElementChild.querySelector("button").remove();
      if (danger === "another user") f.row(config[provider].user,"Mark this.");
      if (danger === "new draft") f.type("A new draft.");
      if (danger === "code") body.appendChild(document.createElement("code"));
      if (danger === "old list vanished") f.feed.children[1].remove();
      if (danger === "newer answer") {
        await f.advance(600);
        f.feed.lastElementChild.replaceWith(f.feed.lastElementChild.cloneNode(true));
      }
      await f.advance(3500);
      expect(!f.seen.length && !f.operations.includes("check"), provider + " did not stop on " + danger);
    }
    const table = fixture(provider);
    table.type(task);
    table.submit();
    const content = table.reply("");
    content.innerHTML = "<table><tr><th>Question</th><th>Marks</th></tr><tr><td>Q1</td><td>4/5</td></tr><tr><td>Q2</td><td>2/3</td></tr><tr><td>Total</td><td>7/8</td></tr></table>";
    await table.advance(2300);
    expect(table.seen.at(-1)?.kind === "repaired" && table.seen.at(-1).corrected.includes("6/8"), provider + " table failed " + JSON.stringify(table.seen));
    const replaced=fixture(provider);
    replaced.type(task);
    replaced.submit();
    replaced.reply(wrong);
    const main=document.querySelector("main");
    main.replaceWith(main.cloneNode(true));
    await replaced.advance(2300);
    expect(replaced.seen.at(-1)?.kind === "repaired",provider + " first chat remount");
    log.push("PASS · " + provider + " fixture · marking table, first chat remount, 12 cancellation and privacy cases");
  }
  // Exercise a welcome-page remount before a new chat ID exists. Existing
  // turns must never be read, even when their labels are also headings.
  for (const scenario of ["ordinary", "delayed ID", "earlier copy", "hidden content", "stop", "impostor", "nested heading", "unknown heading", "modified draft"]) {
    const f = fixture("ChatGPT");
    f.feed.setAttribute("aria-label", "Conversation");
    if (scenario !== "delayed ID") {
      f.href = config.ChatGPT.next;
      f.feed.innerHTML = "<div>" + headings.user + headings.assistant + headings.toolbar + "</div>";
      for (const target of f.feed.querySelectorAll(".target")) {
        Object.defineProperty(target, "innerText", { get() { throw Error("Earlier heading body read"); } });
      }
    }
    f.type(task);
    f.controller.send(f.editor);
    f.editor.textContent = "";
    f.feed.insertAdjacentHTML("beforeend", "<div>" + headings.user + headings.assistant +
      (scenario === "earlier copy" ? "" : headings.toolbar) + "</div>");
    const fresh = f.feed.lastElementChild;
    const [user,answer] = fresh.querySelectorAll(".target");
    user.textContent = task;
    answer.innerHTML = headings.table;
    if (scenario === "impostor") fresh.querySelectorAll("h4")[1].className = "";
    if (scenario === "hidden content") answer.querySelector("[aria-hidden]").textContent = "conflicting text";
    if (scenario === "nested heading") answer.insertAdjacentHTML("beforeend",headings.user);
    if (scenario === "unknown heading") fresh.insertAdjacentHTML("afterend", '<h4 class="sr-only">Unknown speaker</h4>');
    if (scenario === "modified draft") f.editor.innerHTML = '<p class="placeholder">My next draft<span class="ProseMirror-widget" contenteditable="false">Suggestion</span><img class="ProseMirror-separator"><br class="ProseMirror-trailingBreak"></p>';
    if (scenario === "stop") document.body.querySelector("main").insertAdjacentHTML("beforeend",'<button aria-label="Stop">Stop</button>');
    if (scenario === "delayed ID") {
      const main = document.querySelector("main");
      main.replaceWith(main.cloneNode(true));
      await f.advance(1850);
      expect(f.operations.join() === "plan", "Read a different or unassigned chat");
      f.href=config.ChatGPT.next;
    }
    await f.advance(2800);
    if (["ordinary","delayed ID"].includes(scenario)) {
      expect(f.seen.at(-1)?.kind === "repaired" && f.seen.at(-1).corrected.startsWith("Total: 12/20"),
        "heading " + scenario + " table failed " + JSON.stringify(f.seen) + f.operations);
    } else {
      expect(!f.operations.includes("check"), "Unsafe heading check " + scenario);
    }
  }
  log.push("PASS · ChatGPT heading layout · previous messages, delayed ID, table and 7 exclusions");
  {
    const f = fixture("ChatGPT");
    f.editor.setAttribute("aria-label","Work with ChatGPT");
    expect(f.page.composer() === f.editor, "Live follow-up composer rejected");
    f.editor.innerHTML = '<p class="placeholder"><span class="ProseMirror-widget" contenteditable="false">Suggestion</span><img class="ProseMirror-separator"><br class="ProseMirror-trailingBreak"></p>';
    expect(f.page.raw(f.editor) === "", "Suggestion mistaken for a real draft");
    f.editor.querySelector("p").append("Typed");
    expect(f.page.raw(f.editor) === null, "Mixed draft should be excluded");
  }
  for (const provider of Object.keys(config)) {
    const privacy = fixture(provider);
    const indicator = provider === "Claude" ? "Exit incognito chat" : "Turn off temporary chat";
    document.body.insertAdjacentHTML("beforeend",'<button aria-label="' + indicator + '">Private chat</button>');
    privacy.type(task);
    await privacy.advance(2000);
    expect(privacy.operations.length === 0 && !privacy.page.composer(), "Private chat recognised on " + provider);
  }
  log.push("PASS · private mode controls with unchanged addresses");
  log.push("PASS · WebKit fixture complete");
} catch(error) {
  log.push("FAIL · " + error.message + " " + error.stack);
}
return log;
