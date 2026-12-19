// The origin and the route both matter. No sign-in, shared links, settings,
// code, app previews, projects, extension pages, alternate ports or subframes.
const DoOnceSites = (() => {
  function host(origin) {
    switch (origin) {
      case "https://chatgpt.com": return "ChatGPT";
      case "https://claude.ai": return "Claude";
      case "https://gemini.google.com": return "Gemini";
      default: return null;
    }
  }
  function identify(href) {
    try {
      const url = new URL(href);
      if (url.username || url.password) return null;
      for (const [key, value] of url.searchParams) {
        if (/^(temporary([-_]?chat)?|incognito)$/i.test(key) && !/^(false|0)$/i.test(value)) return null;
      }
      const path = url.pathname;
      switch (host(url.origin)) {
        case "ChatGPT":
          if (path === "/" || /^\/c\/[a-zA-Z0-9_-]{1,100}\/?$/.test(path)) return "ChatGPT";
          break;
        case "Claude":
          if (/^\/(?:new|chat\/[a-zA-Z0-9_-]{1,100})\/?$/.test(path)) return "Claude";
          break;
        case "Gemini":
          if (/^\/(?:u\/[0-9]{1,2}\/)?app(?:\/[a-zA-Z0-9_-]{1,100})?\/?$/.test(path)) return "Gemini";
          break;
      }
    } catch { /* Ignore invalid and opaque URLs. */ }
    return null;
  }
  function route(href) {
    if (!identify(href)) return null;
    const url = new URL(href);
    return url.origin + url.pathname.replace(/\/$/, "");
  }
  function newChat(address) {
    return address === "https://chatgpt.com" || address === "https://claude.ai/new" ||
      /^https:\/\/gemini\.google\.com\/(?:u\/\d{1,2}\/)?app$/.test(address);
  }
  function transition(from, to) {
    if (!from || !to) return false;
    if (from === to) return true;
    if (!newChat(from) || newChat(to) || identify(from) !== identify(to)) return false;
    return identify(from) !== "Gemini" || to.startsWith(from + "/");
  }
  return Object.freeze({ host, identify, route, newChat, transition });
})();
