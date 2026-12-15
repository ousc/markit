(() => {
const tr = (zh, en) => document.documentElement.lang.startsWith('zh') ? zh : en;
document.addEventListener("DOMContentLoaded", () => {
  const header = document.querySelector(".top-nav"),
    side = document.querySelector("#sidebar");
  const nav = header?.querySelector(".top-nav-links"),
    toggle = header?.querySelector("#sidebar-toggle");
  if (!nav || !toggle || !side) return;
  const narrow = matchMedia("(max-width:960px)");
  const create = (tag, cls, text) => {
    const el = document.createElement(tag);
    el.className = cls;
    if (text) el.textContent = text;
    return el;
  };
  const drawer = create("dialog", "reader-drawer");
  drawer.id = "reader-drawer";
  drawer.setAttribute("aria-label", tr("文档导航", "Documentation"));
  const bar = create("div", "drawer-bar");
  const close = create("button", "drawer-close", "×");
  close.setAttribute("aria-label", tr("关闭菜单", "Close menu"));
  bar.append(create("strong", "", tr("文档导航", "Documentation")), close);
  const body = create("nav", "drawer-body");
  const sections = create("div", "drawer-sections");
  function link(a, active) {
    const item = create("a", "", a.textContent.trim());
    item.href = a.href;
    if (active) item.setAttribute("aria-current", "page");
    return item;
  }
  for (const a of nav.querySelectorAll("a")) {
    const item = link(a, a.classList.contains("active"));
    sections.append(item);
  }
  body.append(sections);
  const label = nav.querySelector(".active")?.textContent.trim();
  if (label) body.append(create("h2", "drawer-label", label));
  // Native disclosure widgets use their content height, even when the desktop tree is hidden.
  for (const row of side.querySelectorAll(".nav-list > li")) {
    const title = row.querySelector(".nav-section-title");
    const links = row.querySelectorAll("a.nav-link");
    if (!links.length) continue;
    const group = title ? create("details", "") : body;
    if (title) {
      group.append(create("summary", "", title.textContent.trim()));
      group.open = !!row.querySelector(".nav-item.active");
      body.append(group);
    }
    for (const a of links)
      group.append(link(a, !!a.closest(".nav-item.active")));
  }
  drawer.append(bar, body);
  document.body.append(drawer);
  const open = create("button", "drawer-open");
  open.setAttribute("aria-label", tr("打开文档菜单", "Open navigation"));
  open.setAttribute("aria-controls", drawer.id);
  open.setAttribute("aria-haspopup", "dialog");
  open.setAttribute("aria-expanded", "false");
  open.append(toggle.querySelector("svg").cloneNode(true));
  toggle.before(open);
  open.onclick = () => {
    drawer.showModal();
    open.setAttribute("aria-expanded", "true");
  };
  close.onclick = () => drawer.close();
  drawer.addEventListener("click", (e) => {
    if (e.target === drawer || e.target.closest("a")) drawer.close();
  });
  drawer.addEventListener("close", () =>
    open.setAttribute("aria-expanded", "false"),
  );
  function layout() {
    header.classList.remove("compact-nav");
    if (!narrow.matches) {
      const left = header.querySelector(".nav-left"),
        right = header.querySelector(".nav-right");
      header.classList.toggle(
        "compact-nav",
        nav.scrollWidth > nav.clientWidth + 1 ||
          left.scrollWidth > left.clientWidth + 1 ||
          left.getBoundingClientRect().right + 8 >
            right.getBoundingClientRect().left,
      );
    }
    if (
      !narrow.matches &&
      !header.classList.contains("compact-nav") &&
      drawer.open
    )
      drawer.close();
  }
  window.addEventListener("resize", layout);
  document.fonts?.ready.then(layout);
  layout();
});
(() => {
  function init() {
    const q = (s, el = document) => el.querySelector(s),
      all = (s, el = document) => [...el.querySelectorAll(s)];
    const toc = q("#floating-toc"),
      extra = q(".article-extra"),
      current = q("#sidebar .nav-item.active .nav-link");
    if (!extra || !toc || !q(".floating-toc-header", toc)) return;
    for (const btn of all("#sidebar .nav-section-title")) {
      const ul = btn.nextElementSibling;
      if (!ul) continue;
      const sync = () => {
        if (ul.scrollHeight)
          ul.style.setProperty("--menu-height", ul.scrollHeight + 14 + "px");
        ul.inert = btn.getAttribute("aria-expanded") === "false";
      };
      sync();
      new MutationObserver(sync).observe(btn, {
        attributes: true,
        attributeFilter: ["aria-expanded"],
      });
      window.addEventListener("resize", sync);
    }
    const group =
      current?.closest(".nav-section")?.querySelector(".nav-section-title")
        ?.title || tr("文档", "Docs");
    const crumb = document.createElement("div");
    crumb.className = "crumb";
    crumb.textContent = group;
    const sep = document.createElement("span");
    sep.textContent = "›";
    crumb.append(
      sep,
      current?.title || q(".content h1")?.textContent || document.title,
    );
    const icons = {
      top: "M5 11l7-7 7 7M12 5v15",
      copy: "M10 14l4-4M8 11l-3 3a4 4 0 0 0 6 6l3-3M16 13l3-3a4 4 0 0 0-6-6l-3 3",
    };
    function action(key, title, handler) {
      const b = document.createElement("button");
      b.innerHTML =
        '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' +
        icons[key] +
        '"/></svg>';
      b.title = title;
      b.setAttribute("aria-label", title);
      b.addEventListener("click", handler);
      b.append(title);
      return b;
    }
    async function copy(e) {
      const node = e.currentTarget;
      if (node.dataset.busy) return;
      try {
        await navigator.clipboard.writeText(location.href);
        if (node.dataset.busy) return;
        node.dataset.busy = "1";
        const label = [...node.childNodes];
        node.textContent = tr("已复制", "Copied");
        setTimeout(() => {
          node.replaceChildren(...label);
          delete node.dataset.busy;
        }, 1200);
      } catch {
        prompt(tr("复制链接", "Copy link"), location.href);
      }
    }
    const tools = document.createElement("div");
    tools.className = "doc-tools";
    const link = action("copy", tr("复制链接", "Copy link"), copy);
    tools.append(
      action("top", tr("返回顶部", "Back to top"), () =>
        window.scrollTo({
          top: 0,
          behavior: matchMedia("(prefers-reduced-motion: reduce)").matches
            ? "instant"
            : "smooth",
        }),
      ),
      link,
    );
    const marker = document.createComment("article tools");
    extra.before(marker);
    const stats = q(".article-statistic", extra);
    const wide = matchMedia("(min-width: 1201px)");
    const source = q(".git-link", extra);
    const markdown = q(".copy-markdown-btn", extra);
    for (const [node, text] of [
      [source, tr("在 Git 查看源码", "View source on Git")],
      [markdown, tr("复制 Markdown", "Copy Markdown")],
    ]) {
      if (!node) continue;
      node.setAttribute("aria-label", text);
      node.dataset.label = text;
    }
    function positionTools() {
      if (wide.matches) {
        toc.prepend(crumb);
        if (stats) crumb.after(stats);
        tools.prepend(extra);
        link.className = "";
        tools.append(link);
        toc.append(tools);
      } else {
        extra.prepend(crumb);
        if (stats) extra.append(stats);
        extra.append(link);
        link.className = "crumb-action";
        tools.remove();
        marker.after(extra);
      }
    }
    wide.addEventListener("change", positionTools);
    positionTools();
    const title = q(".floating-toc-header", toc);
    title.innerHTML = '<span>' + tr("本页目录", "On this page") + '</span><span class="percentage"></span>';
    const prog = document.createElement("div");
    prog.className = "doc-progress";
    prog.innerHTML = "<i></i>";
    title.after(prog);
    const items = all(".floating-toc-link", toc)
      .map((a) => [
        a,
        document.getElementById(decodeURIComponent(a.hash.slice(1))),
      ])
      .filter((x) => x[1]);
    let prev = null,
      frame = false;
    function update() {
      frame = false;
      const range = document.documentElement.scrollHeight - innerHeight;
      const progress =
        range > 0
          ? Math.max(0, Math.min(100, Math.round((scrollY * 100) / range)))
          : 0;
      q(".percentage", toc).textContent = progress + "%";
      q("i", prog).style.width = progress + "%";
      let active = items[0]?.[0];
      for (const [link, el] of items)
        if (el.getBoundingClientRect().top < 120 || progress === 100)
          active = link;
      if (prev !== active) {
        prev?.removeAttribute("aria-current");
        active?.setAttribute("aria-current", "location");
        prev = active;
        const box = q(".floating-toc-content", toc);
        if (active && box?.clientHeight) {
          const d =
            active.getBoundingClientRect().top -
            box.getBoundingClientRect().top;
          if (d < 0 || d > box.clientHeight - 40)
            box.scrollTop += d - box.clientHeight / 2;
        }
      }
    }
    function request() {
      if (!frame) {
        frame = true;
        requestAnimationFrame(update);
      }
    }
    window.addEventListener("scroll", request, { passive: true });
    window.addEventListener("resize", request);
    update();
  }
  if (document.readyState === "loading")
    document.addEventListener("DOMContentLoaded", init);
  else init();
})();

})();
