// Fictional chat markup and text used only by the two local browser tests.
const config = {
  ChatGPT: {
    initial: "https://chatgpt.com/", next: "https://chatgpt.com/c/one",
    shell: '<form><div role="textbox" contenteditable="true" class="ProseMirror" aria-label="Ask ChatGPT"></div><button type="submit" aria-label="Send">Send</button></form>',
    user: '<article><div data-message-author-role="user"><div class="whitespace-pre-wrap target"></div></div></article>',
    assistant: '<article><div data-message-author-role="assistant"><div class="markdown target"></div></div><button data-testid="copy-turn-action-button">Copy</button></article>'
  },
  Claude: {
    initial: "https://claude.ai/new", next: "https://claude.ai/chat/one",
    shell: '<div data-testid="chat-input"><div class="ProseMirror" role="textbox" contenteditable="true" aria-label="Message Claude"></div><button aria-label="Send message">Send</button></div>',
    user: '<article><div data-testid="user-message"><div class="whitespace-pre-wrap target"></div></div></article>',
    assistant: '<article><div data-testid="assistant-message"><div class="font-claude-response"><div class="standard-markdown target"></div></div><button aria-label="Copy">Copy</button></div></article>'
  },
  Gemini: {
    initial: "https://gemini.google.com/app", next: "https://gemini.google.com/app/one",
    shell: '<rich-textarea><div class="ql-editor" role="textbox" contenteditable="true" aria-label="Enter a prompt for Gemini" data-placeholder="Ask Gemini"></div></rich-textarea><button aria-label="Send message">Send</button>',
    user: '<user-query><div class="query-text target"></div></user-query>',
    assistant: '<model-response><message-content class="target"></message-content><button aria-label="Copy text">Copy</button></model-response>'
  }
};
const wrong = "Total: 17.5/20\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3";
const last = "Don't put total score first when marking.";
const first = "Change: put total score first when marking";
const task = "Mark this.";

// A separate, accessible-heading layout. The speaker marker owns only its
// immediate sibling. No generated CSS names or live account information.
const headings = {
  user: '<div><h4 class="sr-only"><span>You said:</span><span aria-hidden="true" style="display:none">You</span></h4><div><div class="target whitespace-pre-wrap"></div><div class="turn-action-controls"><button aria-label="Copy message">Copy</button></div></div></div>',
  assistant: '<div><div><h4 class="sr-only"><span>ChatGPT said:</span><span aria-hidden="true" style="display:none">ChatGPT</span></h4><div><div class="target"></div></div></div></div>',
  toolbar: '<div class="turn-action-controls"><div><button aria-label="Copy">Copy</button></div></div>',
  table: '<div><div aria-hidden="true"></div><table><tr><th>Question</th><th>Marks</th></tr><tr><td>Q1</td><td>2/5</td></tr><tr><td>Q2</td><td>6/8</td></tr><tr><td>Q3</td><td>4/7</td></tr></table></div><p>Total: 12/20</p>'
};
