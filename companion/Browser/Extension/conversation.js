// Provider contracts. Only new user and assistant rows may yield text. No
// screen capture, selection harvesting, page-wide text or history imports.
const DoOncePage = (document, provider) => {
  const specs = {
    ChatGPT: {
      editor: 'form .ProseMirror[role="textbox"], form #prompt-textarea.ProseMirror',
      labels: ["ask chatgpt", "ask anything", "message chatgpt", "work with chatgpt"],
      user: '[data-message-author-role="user"]',
      assistant: '[data-message-author-role="assistant"]',
      userText: ".whitespace-pre-wrap, [data-testid=user-message]",
      body: ".markdown, [data-testid=assistant-message-content]",
      turn: '[data-testid^="conversation-turn-"], article',
      copy: 'button[data-testid="copy-turn-action-button"],button[aria-label="Copy response" i],button[aria-label="Copy message" i]',
      send: 'button[data-testid=send-button],button[type=submit][aria-label="Send" i],button[aria-label="Send prompt" i]'
    },
    Claude: {
      editor: '.ProseMirror[role="textbox"], .ProseMirror[aria-label], [data-testid=chat-input] .ProseMirror, .ProseMirror[data-testid=chat-input]',
      labels: ["message claude", "ask claude", "reply to claude", "write your prompt to claude", "how can claude help you today?", "how can i help you today?"],
      user: '[data-testid="user-message"]',
      assistant: '[data-testid="assistant-message"], .font-claude-response',
      userText: "[data-testid=user-message-content], .whitespace-pre-wrap",
      body: "[data-testid=assistant-message-content], .standard-markdown, .font-claude-response",
      turn: '[data-is-streaming],[data-testid=assistant-message],article',
      copy: 'button[aria-label="Copy" i],button[aria-label="Copy message" i],button[aria-label="Copy response" i]',
      send: 'button[aria-label="Send message" i],button[aria-label="Send" i],button[data-testid=send-button]'
    },
    Gemini: {
      editor: 'rich-textarea .ql-editor[role="textbox"]',
      labels: ["ask gemini", "message gemini", "enter a prompt for gemini"],
      user: "user-query",
      assistant: "model-response",
      userText: ".query-text, .query-content",
      body: "message-content, .model-response-text",
      turn: "model-response",
      copy: 'button[aria-label="Copy text" i],button[aria-label="Copy response" i],button[aria-label="Copy" i]',
      send: 'button[aria-label="Send message" i],button[aria-label="Send" i]'
    }
  };
  const spec = specs[provider];
  const main = 'main,[role="main"]';
  const excluded = '[hidden],[inert],[aria-hidden="true"],[role=dialog],aside,nav,pre,code,form[role=search],[role=search],.monaco-editor';
  const explicit = spec.user + "," + spec.assistant;
  const heading = '[aria-label="Conversation"] h4.sr-only';
  const row = provider === "ChatGPT" ? explicit + "," + heading : explicit;
  const busy = '[aria-busy="true"],[data-is-streaming="true"],.result-streaming,[data-testid="stop-button"],button[aria-label="Stop" i],button[aria-label="Stop generating" i],button[aria-label="Stop response" i],button[aria-label="Stop streaming" i]';
  // Gemini can enter temporary mode without any change to its URL. Test
  // active controls as well as routes before reading a draft or new reply.
  const privateMode = [
    'button[aria-label="Turn off temporary chat" i]', 'button[aria-label="Exit temporary chat" i]',
    'button[aria-label="Exit incognito chat" i]', 'button[aria-label="Turn off incognito" i]',
    '[aria-pressed=true][aria-label="Incognito" i]', '[aria-pressed=true][aria-label="Temporary chat" i]',
    '[contenteditable=true][aria-label*="temporary chat" i]', '[contenteditable=true][aria-label*="incognito" i]'
  ].join(",");
  function allowed() { return !document.querySelector(privateMode); }
  const bytes = value => new TextEncoder().encode(value).length;
  function visible(node) {
    if (!node?.isConnected || node.closest(excluded) || node.getClientRects().length === 0) return false;
    const style = document.defaultView.getComputedStyle(node);
    return style.visibility === "visible" && style.display !== "none" && style.opacity !== "0";
  }
  function eligible(node) {
    if (!node?.matches?.(spec.editor) || !allowed() || !node.matches('[contenteditable="true"]') ||
        !node.closest(main) || node.closest(row) || !visible(node) ||
        node.matches('[aria-disabled="true"],[aria-readonly="true"]')) return false;
    const labels = ["aria-label", "data-placeholder", "aria-placeholder", "title"].map(name =>
      (node.getAttribute(name) || "").toLowerCase().trim().replace(/[.…]+$/, ""));
    if (labels.some(value => /\b(?:code|codex|search|password|sign in|email|terminal|rename)\b/.test(value))) return false;
    return labels.some(value => spec.labels.includes(value)) ||
      (labels.every(value => !value) && (
        (provider === "ChatGPT" && node.id === "prompt-textarea") ||
        (provider === "Claude" && !!node.closest("[data-testid=chat-input]"))
      ));
  }
  function composer(root = document) {
    const editors = Array.from(root.querySelectorAll(spec.editor)).filter(eligible);
    return editors.length === 1 ? editors[0] : null;
  }
  // A completed reply can populate an otherwise empty editor with a Tab
  // suggestion. Never read the suggestion or mistake it for a new message.
  function suggestionOnly(node) {
    if (provider !== "ChatGPT" || node.childNodes.length !== 1) return false;
    const p = node.firstElementChild;
    if (!p?.matches("p.placeholder") || p.childNodes.length !== 3 || p.children.length !== 3) return false;
    const [hint, separator, end] = p.children;
    return hint.matches('span.ProseMirror-widget[contenteditable="false"]') &&
      !hint.querySelector('input,textarea,button,a,[contenteditable=true]') &&
      separator.matches("img.ProseMirror-separator") && end.matches("br.ProseMirror-trailingBreak");
  }
  function raw(node) {
    if (!eligible(node)) return null;
    if (suggestionOnly(node)) return "";
    if (node.querySelector('img,input,textarea,video,pre,code,a,[contenteditable=false]')) return null;
    const value = node.innerText.replace(/\r\n?/g, "\n").replace(/\u00a0/g, " ");
    if (!value.trim()) return "";
    return value.replace(/\n+$/, "");
  }
  function atEnd(editor) {
    const selection = document.getSelection();
    if (document.activeElement !== editor || !selection?.isCollapsed ||
        selection.rangeCount !== 1 || !editor.contains(selection.focusNode)) return false;
    const tail = document.createRange();
    tail.selectNodeContents(editor);
    tail.setStart(selection.focusNode, selection.focusOffset);
    return tail.toString().length === 0;
  }
  function append(editor, before, suffix) {
    if (!suffix || suffix.length > 1600 || /[\r\n]/.test(suffix) ||
        composer() !== editor || raw(editor) !== before || !atEnd(editor) ||
        !document.queryCommandSupported?.("insertText")) return false;
    // Preserve the editor's own undo stack. Never replace the user's value,
    // touch the clipboard, click Send, or generate a keyboard event.
    return document.execCommand("insertText", false, suffix) &&
      raw(editor) === before + suffix;
  }
  function isSend(target, editor) {
    const button = target?.closest?.(spec.send);
    if (!button || !visible(button) || button.disabled || button.closest(row) ||
        button.getAttribute("aria-disabled") === "true" || button.closest(main) !== editor.closest(main)) return false;
    const form = editor.closest("form");
    return (!form || button.form === form) &&
      Array.from(editor.closest(main).querySelectorAll(spec.send)).filter(x => visible(x) && !x.closest(row)).length === 1;
  }
  // Keep identities only. The first DOM query can see the old row nodes but
  // never their text. A recycled or removed boundary is an invalid sample.
  function rows(root) {
    if (!root?.isConnected || !allowed()) return null;
    const list = [];
    let fromHeadings;
    for (const node of root.querySelectorAll(row)) {
      if (node.closest(excluded)) continue;
      const labelled = provider === "ChatGPT" && node.matches(heading);
      if (labelled && node.closest(explicit)) continue; // explicit metadata takes precedence
      // ChatGPT places a navigation heading above the follow-up form.
      // Only ignore that exact non-speaker when it owns the composer.
      if (labelled && !node.childElementCount && node.textContent === "Latest response" &&
          node.parentElement.firstElementChild === node && node.parentElement.childElementCount === 2 &&
          node.nextElementSibling?.querySelector(spec.editor) && !node.nextElementSibling.querySelector(row)) continue;
      if (fromHeadings !== undefined && fromHeadings !== labelled) return null;
      fromHeadings = labelled;
      let user;
      if (labelled) {
        // Only the app's short screen-reader heading is a role. Never infer
        // a speaker from the body, normal headings or the order of turns.
        if (node.closest('[contenteditable],.turn-action-controls') ||
            node.childElementCount !== 2 || !node.firstElementChild.matches('span:first-child') ||
            !node.lastElementChild.matches('span[aria-hidden=true]') ||
            node.firstElementChild.childElementCount || node.lastElementChild.childElementCount ||
            node.textContent.length > 40 || node.parentElement?.firstElementChild !== node ||
            node.parentElement.childElementCount !== 2) return null;
        const label = node.firstElementChild.textContent.trim();
        if (label !== "You said:" && label !== "ChatGPT said:") return null;
        user = label === "You said:";
      } else {
        user = node.matches(spec.user);
        if (user === node.matches(spec.assistant)) return null;
      }
      if (list.at(-1)?.node.contains(node)) {
        if (list.at(-1).user !== user) return null;
        continue;
      }
      list.push({ node, user });
    }
    return list;
  }
  function baseline(editor) {
    const root = editor.closest("main") || editor.closest(main);
    const list = rows(root);
    if (!list) return null;
    return { root, history: list.slice(-12) };
  }
  function additions(previous) {
    const list = rows(previous.root);
    if (!list) return null;
    const last = previous.history.at(-1);
    const start = last ? list.findIndex(x => x.node === last.node && x.user === last.user) + 1 : 0;
    if (last && !start) return null;
    const count = Math.min(previous.history.length, start);
    for (let i = 1; i <= count; ++i) {
      if (previous.history.at(-i).node !== list[start - i].node ||
          previous.history.at(-i).user !== list[start - i].user) return null;
    }
    const added = list.slice(start);
    if (added.length > 2 || (added[0] && !added[0].user) || added[1]?.user ||
        added.some(x => previous.history.some(y => x.node === y.node))) return null;
    return added;
  }
  function uniqueBody(node, selector) {
    const candidates = Array.from(node.querySelectorAll(selector));
    const items = candidates.filter(item => !candidates.some(other => item !== other && other.contains(item)));
    if (items.length === 1) return items[0];
    if (items.length === 0 && node.matches(selector)) return node;
    return null;
  }
  function echo(node) {
    if (!visible(node)) return null;
    const scope = node.matches(heading) ? node.nextElementSibling : node;
    if (!scope) return null;
    const content = uniqueBody(scope, spec.userText) ||
      (!scope.querySelector('button,input,img,textarea,pre,code,a,[contenteditable],svg') ? scope : null);
    if (!content || !visible(content) || content.querySelector("button,pre,code,[contenteditable]")) return null;
    return content.innerText.replace(/\r\n?/g, "\n").replace(/\u00a0/g, " ").replace(/\n+$/, "");
  }
  function tableText(table) {
    const result = [];
    if (table.rows.length < 2 || table.rows.length > 24) return null;
    let width;
    for (const row of table.rows) {
      const data = Array.from(row.cells, cell => cell.innerText.trim());
      if (data.some(text => text.length > 64 || /[|\n\r]/.test(text)) ||
          Array.from(row.cells).some(cell => cell.colSpan !== 1 || cell.rowSpan !== 1)) return null;
      if (result.length === 0) {
        if (!/^question\|marks?(?:\|percentage)?$/i.test(data.join("|"))) return null;
        width = data.length;
      } else if (data.length !== width) return null;
      result.push("| " + data.join(" | ") + " |");
      if (result.length === 1) result.push("|" + "---|".repeat(width));
    }
    return result.join("\n");
  }
  function plain(content) {
    if (!content || !visible(content) || content.querySelector(
      "pre,code,textarea,img,canvas,iframe,object,video,a,button,blockquote,script,input,[contenteditable]")) return null;
    // Supported tables can have an empty decorative spacer. Never strip
    // actual hidden text or controls to force an otherwise unsafe check.
    for (const hidden of content.querySelectorAll("[aria-hidden=true]")) {
      if (!hidden.matches("div:empty")) return null;
    }
    if (content.querySelectorAll("table").length > 1) return null;
    // Preserve a supported table as one block, without editing provider DOM.
    function blocks(element) {
      if (element.matches("table")) return tableText(element);
      if (!element.querySelector("table")) return element.innerText.trim();
      const lines = [];
      for (const child of element.childNodes) {
        if (child.nodeType === 3 && child.textContent.trim()) lines.push(child.textContent.trim());
        if (child.nodeType !== 1) continue;
        const part = blocks(child);
        if (part === null) return null;
        if (part) lines.push(part);
      }
      return lines.join("\n");
    }
    const result = blocks(content);
    return result && bytes(result) <= 32768 ? result : null;
  }
  function finishedHeading(node, user) {
    const feed = node.closest('[aria-label="Conversation"]');
    const body = node.nextElementSibling;
    if (!feed || !body || !user || !feed.contains(user)) return null;
    // In this layout the toolbar follows the entire user/assistant pair.
    // Never use a copy control from the user, another pair, or the answer.
    for (let group = node.parentElement, depth = 0; group && group !== feed && depth < 10;
          group = group.parentElement, ++depth) {
      const buttons = group.querySelectorAll('.turn-action-controls button[aria-label="Copy" i]');
      if (!buttons.length) continue;
      const button = buttons[0];
      if (buttons.length !== 1 || !visible(button) || button.disabled ||
          button.getAttribute("aria-disabled") === "true" || body.contains(button) ||
          !(body.compareDocumentPosition(button) & 4)) return null;
      const pair = rows(group);
      if (!pair || pair.at(-1)?.node !== node || pair.length > 2 ||
          (pair.length === 2 && pair[0].node !== user)) return null;
      return plain(body);
    }
    return null;
  }
  function finished(root, node, user) {
    if (!allowed() || !visible(node) || root.querySelector(busy)) return null;
    if (provider === "ChatGPT" && node.matches(heading)) return finishedHeading(node, user);
    let turn = node.closest(spec.turn);
    if (!turn || !root.contains(turn)) return null;
    // A toolbar on a sibling, an earlier response or a code sample cannot
    // release this response. Require one matching role and one ready control.
    const peers = turn.matches(row) ? [turn] : rows(turn)?.map(x => x.node);
    if (peers?.length !== 1 || peers[0] !== node) return null;
    const copies = Array.from(turn.querySelectorAll(spec.copy)).filter(button =>
      visible(button) && !button.disabled && button.getAttribute("aria-disabled") !== "true" &&
      !button.closest("pre,code,[data-testid=code-block]"));
    if (copies.length !== 1) return null;
    const body = uniqueBody(node, spec.body);
    if (!body) return null;
    const value = plain(body);
    return value && value.trim() ? value : null;
  }
  return { allowed, eligible, composer, raw, append, isSend, baseline, additions, echo, finished, bytes };
};
