document.addEventListener("DOMContentLoaded", () => {
  const side = document.querySelector("#sidebar"),
    box = document.querySelector(".website-container"),
    toggle = document.querySelector("#sidebar-toggle");
  if (!box || !side || !toggle || !side.querySelector("a")) return;
  const narrow = matchMedia("(max-width:960px)");
  function resize() {
    side.classList.toggle("collapsed", narrow.matches);
    box.classList.toggle("sidebar-collapsed", narrow.matches);
  }
  narrow.addEventListener("change", resize);
  resize();
  document.addEventListener("keydown", (e) => {
    if (narrow.matches && e.key === "Escape") resize();
  });
  document.addEventListener("click", (e) => {
    if (
      narrow.matches &&
      !side.contains(e.target) &&
      !toggle.contains(e.target)
    )
      resize();
  });
});
(() => {
  function init() {
    const q = (s, el = document) => el.querySelector(s),
      all = (s, el = document) => [...el.querySelectorAll(s)];
    const home = q(".site-title-link");
    const first = q(".top-nav-link");
    if (home && first?.textContent.trim() === "首页") first.href = home.href;
    const toc = q("#floating-toc"),
      extra = q(".article-extra"),
      current = q("#sidebar .nav-item.active .nav-link");
    if (!extra || !toc || !q(".floating-toc-header", toc)) return;
    for (const btn of all("#sidebar .nav-section-title")) {
      const ul = btn.nextElementSibling;
      if (!ul) continue;
      const sync = () => {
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
        ?.title || "文档";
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
        node.textContent = "已复制";
        setTimeout(() => {
          node.replaceChildren(...label);
          delete node.dataset.busy;
        }, 1200);
      } catch {
        prompt("复制链接", location.href);
      }
    }
    const tools = document.createElement("div");
    tools.className = "doc-tools";
    const link = action("copy", "复制链接", copy);
    tools.append(
      action("top", "返回顶部", () =>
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
      [source, "在 Git 查看源码"],
      [markdown, "复制 Markdown"],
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
    title.innerHTML = '<span>本页目录</span><span class="percentage"></span>';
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
