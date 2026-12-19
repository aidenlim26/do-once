"use strict";
importScripts("sites.js");
chrome.runtime.onConnect.addListener(port => {
  const who = port.sender;
  const provider = DoOnceSites.identify(who?.url);
  if (!provider || !who.tab || who.id !== chrome.runtime.id ||
      who.origin !== new URL(who.url).origin || who.frameId !== 0 ||
      who.tab.incognito || !who.tab.active || port.name !== "doonce-chat") {
    port.disconnect();
    return;
  }
  let native;
  try {
    native = chrome.runtime.connectNative("local.doonce.preferences");
  } catch {
    port.disconnect();
    return;
  }
  let live = true;
  let last = 0;
  function close() {
    void chrome.runtime.lastError;
    if (!live) return;
    live = false;
    native.disconnect();
    port.disconnect();
  }
  port.onDisconnect.addListener(close);
  native.onDisconnect.addListener(close);
  native.onMessage.addListener(reply => {
    if (live) {
      try { port.postMessage(reply); } catch { close(); }
    }
  });
  const sizes = { plan: 600, confirm: 1632, check: 32768, cancel: 0, undo: 0 };
  port.onMessage.addListener(msg => {
    if (!live || !msg || !Number.isSafeInteger(msg.id) || msg.id <= last ||
        typeof msg.op !== "string" || !Object.hasOwn(sizes, msg.op) ||
        (sizes[msg.op] ? typeof msg.text !== "string" ||
        new TextEncoder().encode(msg.text).length > sizes[msg.op] * (msg.op === "confirm" ? 4 : 1)
        : msg.text !== undefined) ||
        (["plan", "cancel"].includes(msg.op) ? msg.token !== undefined :
        typeof msg.token !== "string" || !/^[a-fA-F0-9-]{36}$/.test(msg.token))) {
      close();
      return;
    }
    last = msg.id;
    try {
      native.postMessage({ id: last, op: msg.op, provider, text: msg.text, token: msg.token });
    } catch { close(); }
  });
});
