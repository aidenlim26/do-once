// Owned fictional pages. All actual DoOnce UI is injected by the shipping
// extension. None of the card text or computed results are in this template.
const captions = [
  ["Tell the AI once", "Send a preference in an ordinary message."],
  ["Switch to another chat", "Pause after typing. The saved instruction appears in your draft."],
  ["Change your mind", "A new correction replaces the earlier preference on this Mac."],
  ["Press Enter straight away", "There’s no time to change the draft. Watch what happens to the reply."]
];

module.exports = function layout(provider, step, controls) {
  const [heading, explanation] = captions[step];
  return `<meta charset="utf-8"><style>
  * { box-sizing:border-box }
  body { margin:0; background:#f2f6f5; font:17px/1.48 -apple-system,system-ui,sans-serif; color:#163336 }
  main { width:772px; margin:36px 0 0 56px }
  header { display:flex; gap:18px;align-items:center; margin-bottom:26px; font-size:14px; font-weight:600; color:#53706d }
  header b {font-size:19px; letter-spacing:-.3px; color:#0c695d}
  header span {margin-left:auto; letter-spacing:.6px}
  h1 { margin:0; font-size:34px; letter-spacing:-1px; font-weight:650 }
  p {margin:2px 0 23px; color:#4f6566}
  .chat {background:white;padding:20px 26px 22px;border-radius:24px;box-shadow:0 2px 5px #1d51470b; border:1px solid #dce8e5}
  .topic {display:flex; align-items:center;gap:10px; font-size:14px; font-weight:600; color:#395859;
     border-bottom:1px solid #ebefee; padding-bottom:15px}
  .topic::before {content:'';border-radius:50%;width:9px;height:9px;background:#147869}
  section { height:302px; padding:16px 0;overflow:auto }
  section > :nth-child(odd) {background:#e7f2ef;border-radius:17px 17px 3px 17px;
      width:fit-content;max-width:86%;padding:12px 17px;margin:0 0 16px auto}
  section > :nth-child(even)::before { display:block; content:"Fictional reply"; font-size:13px;
      color:#617576;font-weight:550; margin-bottom:5px}
  section button {padding:3px 10px;border-radius:8px; margin-top:8px;color:#647c7a;
      background:#f3f6f6; border:none; font:13px system-ui}
  user-query,model-response,message-content,rich-textarea {display:block}
  .target{white-space:pre-wrap;line-height:1.45;font-variant-numeric:tabular-nums}
  .compose {min-height:100px; padding:14px; border-radius:16px; border:1px solid #d0dfdb;position:relative}
  .compose:focus-within {border-color:#6ba597; box-shadow:0 0 0 3px #3c8d7918}
  [contenteditable] {min-height:68px; width:calc(100% - 90px); padding:4px; outline:0; font:16px/1.5 system-ui}
  [contenteditable]:empty::before {content:"Message";color:#8a9f9a;pointer-events:none}
  .compose button {position:absolute; right:15px;bottom:15px;color:white;background:#16665d;
      border-radius:23px;padding:11px 20px;font-size:15px;border:0}
  footer {color:#4f6566; margin-top:18px;font-size:14px}
  </style>
  <main><header><b>DoOnce</b> Local demo · Simulated chats <span>0${step+1} / 04</span></header>
  <h1>${heading}</h1><p>${explanation}</p>
  <div class="chat"><div class="topic">${provider} layout</div><section></section>
  <div class="compose">${controls}</div></div>
  <footer>Recorded with the Chrome extension and an isolated dictionary. No provider was contacted.</footer></main>`;
};
