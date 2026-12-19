(() => {
  "use strict";
  // A sign-in or settings page can become an ordinary chat without a reload.
  // The host chooses an adapter only. Every operation rechecks the full route.
  const provider = DoOnceSites.host(location.origin);
  if (!provider || top !== window || chrome.extension.inIncognitoContext) return;
  const page = DoOncePage(document, provider);
  const active = () => document.visibilityState === "visible" && document.hasFocus();
  const route = () => DoOnceSites.identify(location.href) === provider && page.allowed() && DoOnceSites.route(location.href);

  // The only transport is an internal port to the extension's service worker.
  // The ordinary page receives no handles, DOM events, URLs or credentials.
  let connection;
  let sequence = 0;
  const awaiting = new Map();
  function close() {
    const old = connection;
    connection = null;
    if (old) { try { old.disconnect(); } catch { /* Already disconnected. */ } }
    for (const finish of awaiting.values()) finish({ kind: "unavailable" });
    awaiting.clear();
  }
  function call(message) {
    return new Promise(resolve => {
      if (!active() || !route()) { resolve({ kind: "cancelled" }); return; }
      const id = ++sequence;
      const timeout = setTimeout(close, 3500);
      awaiting.set(id, answer => {
        clearTimeout(timeout);
        awaiting.delete(id);
        resolve(answer);
      });
      try {
        if (!connection) {
          const port = chrome.runtime.connect({ name: "doonce-chat" });
          connection = port;
          port.onMessage.addListener(packet => {
            if (port === connection) awaiting.get(packet.id)?.(packet.result);
          });
          port.onDisconnect.addListener(() => {
            void chrome.runtime.lastError;
            if (port === connection) close();
          });
        }
        connection.postMessage({ ...message, id });
      } catch { close(); }
    });
  }

  let overlay;
  let expiry;
  let unavailableSeen = false;
  function hide() {
    clearTimeout(expiry);
    overlay?.remove();
    overlay = null;
  }
  function show(answer, undo) {
    hide();
    if (!document.body || !active()) return;
    if (answer.kind === "unavailable") {
      if (unavailableSeen) return;
      unavailableSeen = true;
    }
    const titles = {
      saved: "Saved on this Mac",
      undone: "Change undone",
      passed: "Checked on this Mac",
      repaired: "Corrected on this Mac",
      blocked: "Couldn’t verify this reply",
      verifyDraft: "Check your draft before sending",
      unavailable: "Local helper unavailable"
    };
    if (!titles[answer.kind]) return;
    const box = document.createElement("div");
    const root = box.attachShadow({ mode: "closed" });
    function append(parent, tag, value) {
      const item = document.createElement(tag);
      if (value) item.textContent = value;
      parent.appendChild(item);
      return item;
    }
    const warning = ["blocked", "unavailable", "verifyDraft"].includes(answer.kind);
    append(root, "style", `
      :host { all:initial !important; position:fixed !important; inset:64px 18px auto auto !important;
        z-index:2147483600 !important; width:max-content !important; max-width:min(360px,85vw) !important;
        color-scheme:light dark !important; font:13px/1.4 -apple-system,system-ui,sans-serif !important; }
      aside { border:1px solid #7a8b942e; background:light-dark(#fff,#212526); color:light-dark(#182427,#f3f7f6);
        padding:12px 14px; border-radius:15px; box-shadow:0 6px 28px #0002; overflow-wrap:anywhere; }
      header { display:flex; gap:9px; align-items:center; justify-content:space-between; }
      strong { font-weight:600 }
      b { font-size:12px; color:light-dark(#006c60,#76dfce) }
      aside.warn b { color:light-dark(#914407,#ffc989) }
      p { margin:6px 0 0; opacity:.83; }
      section { white-space:pre-wrap; user-select:text; overflow:auto; max-height:min(46vh,360px);
          font-size:14px; margin:10px 0 0; padding-top:10px; border-top:1px solid #80808040; }
      button { cursor:pointer; border:none; border-radius:6px; color:inherit; background:transparent;
          padding:4px 7px; font:inherit; }
      button:hover, button:focus-visible { background:#80808028 }
      button.undo { margin-top:6px; background:#378a8522; font-weight:550 }
    `);
    const card = append(root, "aside");
    card.setAttribute("role", "status");
    card.setAttribute("aria-live", "polite");
    if (warning) card.className = "warn";
    const topRow = append(card, "header");
    append(topRow, "b", "DoOnce");
    append(topRow, "strong", titles[answer.kind]);
    const dismiss = append(topRow, "button", "×");
    dismiss.setAttribute("aria-label", "Dismiss");
    dismiss.addEventListener("click", event => { if (event.isTrusted) controller.reset(); });
    const trace = answer.prepared === true ? "Instruction sent" : answer.prepared === false ? "Reply check only" : "";
    if (trace || answer.label) append(card, "p", [trace, answer.label].filter(Boolean).join(" · "));
    if (answer.kind === "unavailable") append(card, "p", "Check that the DoOnce browser helper is installed.");
    if (answer.kind === "blocked") append(card, "p", "The original is unchanged. Check the source before relying on it.");
    if (answer.kind === "repaired") {
      append(card, "p", "Your original reply stays in the chat.");
      append(card, "section", answer.corrected);
    }
    if (answer.kind === "saved" && undo) {
      const button = append(card, "button", "Undo");
      button.className = "undo";
      button.addEventListener("click", event => {
        if (!event.isTrusted || button.disabled) return;
        button.disabled = true;
        void undo();
      });
    }
    overlay = box;
    document.body.appendChild(box);
    expiry = setTimeout(() => controller.reset(),
      answer.kind === "repaired" ? 40000 : answer.kind === "saved" ? 12000 : warning ? 8500 : 3000);
  }
  const controller = DoOnceActivation({
    page, route, active, now: () => performance.now(),
    defer: setTimeout, cancelTimer: clearTimeout, call, show, hide, close
  });
  const bound = new WeakSet();
  function bind(editor) {
    if (bound.has(editor)) return;
    bound.add(editor);
    editor.addEventListener("beforeinput", event => {
      if (event.isTrusted) controller.begin(editor);
    }, true);
    // Enter is only used as a submit hint inside the identified editor.
    // Don't cancel it, reconstruct keystrokes or read other inputs.
    editor.addEventListener("keydown", event => {
      if (event.isTrusted && controller.editor() === editor && !event.isComposing &&
          !event.shiftKey && !event.altKey && !event.repeat && event.key === "Enter") controller.send(editor);
    }, true);
  }
  function typed(event) {
    if (!event.isTrusted || !active() || !route()) return;
    const editor = event.target?.closest?.('[contenteditable="true"]');
    if (!page.eligible(editor) || editor !== document.activeElement) return;
    bind(editor);
    controller.input(editor, event.isComposing);
  }
  document.addEventListener("input", typed, true);
  document.addEventListener("compositionend", typed, true);
  document.addEventListener("focusin", event => {
    if (!event.isTrusted || event.target === overlay || !(overlay || controller.editor())) return;
    if (!route() || (event.target?.matches?.('input,textarea,[contenteditable=true],[role="textbox"],[role="searchbox"]') &&
        !page.eligible(event.target))) controller.reset();
  }, true);
  document.addEventListener("click", event => {
    const editor = controller.editor();
    if (event.isTrusted && editor && page.isSend(event.target, editor)) controller.send(editor);
  }, true);
  document.addEventListener("submit", event => {
    const editor = controller.editor();
    if (event.isTrusted && editor && editor.closest("form") === event.target) controller.send(editor);
  }, true);
  window.addEventListener("pagehide", controller.reset);
  window.addEventListener("blur", controller.reset);
  document.addEventListener("visibilitychange", controller.validate);
  window.addEventListener("popstate", controller.validate);
  // SPA route changes can occur without popstate. Clear a superseded local
  // preview even if the user didn't touch the composer in the next chat.
  setInterval(() => { if (overlay || controller.editor()) controller.validate(); }, 400);
})();
