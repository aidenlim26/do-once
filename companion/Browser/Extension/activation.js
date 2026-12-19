// Per-document state. Timing, DOM and transport are injected so the same
// controller can be exercised against disposable chats without an account.
const DoOnceActivation = ({ page, route, active, now, defer, cancelTimer, call, show, hide, close }) => {
  let state = null;
  let wake;
  let inserting = false;
  let declined = null;
  let receipt = null;
  function reset() {
    cancelTimer(wake);
    state = null;
    receipt = null;
    hide();
    close();
  }
  function stop(turn, result) {
    if (turn !== state) return;
    state = null;
    cancelTimer(wake);
    if (!result || !active() || !validRoute(turn)) {
      close();
      return;
    }
    const stamp = { route: route(), id: result.token };
    receipt = stamp;
    show(result, async () => {
      if (receipt !== stamp || !active() || stamp.route !== route() || !stamp.id) return;
      receipt = null;
      const outcome = await call({ op: "undo", token: stamp.id });
      if (!state && !receipt && active() && stamp.route === route()) {
        show(outcome.kind === "undone" ? outcome : { kind: "unavailable" });
        close();
      }
    });
    if (result.kind !== "saved") close();
  }
  function validRoute(turn) {
    const address = route();
    if (!address || !active() || !page.allowed()) return false;
    if (address === turn.address) return true;
    // The first send can assign a conversation ID exactly once.
    if (turn.sent !== undefined && turn.baseline.history.length === 0 &&
        DoOnceSites.transition(turn.address, address)) {
      turn.address = address;
      turn.assigned = true;
      return true;
    }
    return false;
  }
  function later(turn, callback, delay) {
    cancelTimer(wake);
    wake = defer(() => {
      if (turn !== state) return;
      if (!validRoute(turn)) { reset(); return; }
      return Promise.resolve(callback(turn)).catch(() => { if (state === turn) reset(); });
    }, delay);
  }
  function plan(turn) {
    if (!turn.plan) turn.plan = call({ op: "plan", text: turn.raw });
    return turn.plan;
  }
  async function prepare(turn) {
    if (page.composer() !== turn.editor || page.raw(turn.editor) !== turn.raw) {
      reset();
      return;
    }
    const result = await plan(turn);
    if (state !== turn || turn.sent !== undefined) return;
    if (!validRoute(turn)) { reset(); return; }
    if (result.kind !== "ready") {
      stop(turn, result.kind === "unavailable" ? result : null);
      return;
    }
    if (result.suffix && page.composer() === turn.editor && page.raw(turn.editor) === turn.raw) {
      inserting = true;
      try {
        const appended = page.append(turn.editor, turn.raw, result.suffix);
        if (appended) {
          turn.expected = turn.raw + result.suffix;
          declined = turn.editor;
        } else if (page.raw(turn.editor) !== turn.raw) {
          declined = turn.editor;
          stop(turn, { kind: "verifyDraft" });
          return;
        }
      } finally { inserting = false; }
    }
    later(turn, () => reset(), 175000);
  }
  function input(editor, composing) {
    if (inserting) return;
    if (!active() || !route() || page.composer() !== editor) { reset(); return; }
    const raw = page.raw(editor);
    if (state?.sent !== undefined && !raw) return; // provider clear
    if (!raw) {
      if (raw === "") declined = null;
      reset();
      return;
    }
    if (state?.editor === editor && state.expected === raw && !composing) return;
    reset();
    if (declined === editor || composing || page.bytes(raw) > 600 ||
        /preferences for this reply/i.test(raw)) return;
    const turn = { address: route(), editor, raw, expected: raw };
    state = turn;
    const delay = /[.!?]$/.test(raw) && !/\.{2,}$/.test(raw) ? 400 : 1600;
    later(turn, prepare, delay);
  }
  function send(editor) {
    const turn = state;
    if (inserting || !turn || turn.sent !== undefined || turn.editor !== editor) return;
    if (!validRoute(turn) || page.composer() !== editor ||
        page.raw(editor) !== turn.expected) { reset(); return; }
    const previous = page.baseline(editor);
    if (!previous) { reset(); return; }
    turn.baseline = previous;
    turn.sent = now();
    // Do not write or delay Send. A very fast send can still get its answer
    // checked even if the pre-send timer hasn't fired.
    plan(turn);
    later(turn, watch, 50);
  }
  function sample(turn) {
    const editor = page.composer();
    if (!editor) return null;
    if (!turn.baseline.root.contains(editor)) {
      // A blank welcome screen can unmount as the provider assigns a new
      // conversation ID. Permit only one replacement, with no previous chat
      // and no more than one user/assistant pair. Never adopt old rows.
      if (!turn.assigned || turn.bound || turn.user || turn.baseline.root.isConnected ||
          turn.baseline.history.length) return null;
      const fresh = page.baseline(editor);
      if (!fresh || fresh.history.length > 2) return null;
      turn.bound = true;
      turn.baseline.root = fresh.root;
    }
    const raw = page.raw(editor);
    if (raw === null || (raw && (turn.user || raw !== turn.expected))) return null;
    if (raw) return {};
    declined = null;
    const rows = page.additions(turn.baseline);
    if (!rows || (turn.user && turn.user !== rows[0]?.node) ||
        (turn.bot && turn.bot !== rows[1]?.node)) return null;
    const user = rows[0]?.node;
    if (!user) return {};
    const echo = page.echo(user);
    if (!echo && !turn.user) return {};
    if (echo !== turn.expected) return null;
    return { user, echo, bot: rows[1]?.node };
  }
  async function watch(turn) {
    const ready = await plan(turn);
    if (state !== turn) return;
    if (!validRoute(turn) || now() - turn.sent > 120000 ||
        (!turn.user && now() - turn.sent > 7000)) { reset(); return; }
    if (ready.kind !== "ready") {
      stop(turn, ready.kind === "unavailable" ? ready : null);
      return;
    }
    // Allow a short remount gap before an echo. Don't read any message
    // bodies while the unique editor isn't available.
    const welcoming = !turn.user && !turn.baseline.history.length && !turn.bound &&
      !turn.baseline.root.isConnected && DoOnceSites.newChat(turn.address);
    if (welcoming || (!turn.user && now()-turn.sent < 1400 && !page.composer())) {
      later(turn, watch, 150);
      return;
    }
    const current = sample(turn);
    if (!current) { reset(); return; }
    if (!current.user) { later(turn, watch, 150); return; }
    if (!turn.user) {
      turn.user = current.user;
      const outcome = await call({ op: "confirm", token: ready.token, text: current.echo });
      if (state !== turn) return;
      if (!validRoute(turn) || !sample(turn)?.user) { reset(); return; }
      if (outcome.kind !== "watch") {
        stop(turn, ["saved", "unavailable"].includes(outcome.kind) ? outcome : null);
        return;
      }
      later(turn, watch, 100);
      return;
    }
    if (!current.bot) { later(turn, watch, 250); return; }
    turn.bot = current.bot;
    const text = page.finished(turn.baseline.root, current.bot, current.user);
    const time = now();
    if (!text || text !== turn.candidate || time - turn.last > 2000) {
      turn.candidate = text;
      turn.stable = time;
    }
    turn.last = time;
    if (!text || time - turn.stable < 1200) { later(turn, watch, 300); return; }
    const answer = await call({ op: "check", token: ready.token, text });
    if (state !== turn) return;
    if (!validRoute(turn) || !sample(turn)?.bot ||
        page.finished(turn.baseline.root, current.bot, current.user) !== text) { reset(); return; }
    stop(turn, ["passed", "blocked", "repaired", "unavailable"].includes(answer.kind) ? answer : null);
  }
  function validate() {
    if (!active() || !page.allowed() || (state && !validRoute(state)) || (receipt && receipt.route !== route())) {
      reset();
    }
  }
  // Undo rejects exactly one draft. Some editors clear themselves without
  // firing input on Send, so observe the next trusted edit's blank baseline.
  function begin(editor) {
    if (declined === editor && active() && route() && page.raw(editor) === "") declined = null;
  }
  return { begin, input, send, reset, validate, editor: () => state?.editor };
};
