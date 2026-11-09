(() => {
    const playIcon = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M7 4.5v15L19 12z"/></svg>';
    const pauseIcon = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M7 5h4v14H7zm6 0h4v14h-4z"/></svg>';

    function codeRows(code, lines) {
        return lines.map((line, index) => {
            const row = document.createElement("div");
            row.className = "stream-lab-line";
            row.dataset.line = index + 1;
            const number = document.createElement("span");
            number.className = "stream-lab-line-number";
            number.textContent = row.dataset.line;
            number.setAttribute("aria-hidden", "true");
            const text = document.createElement("span");
            const tokens = line.split(/(\/\/.*|"(?:\\.|[^"\\])*"|\b(?:package|import|let|for|in|if|else|while|break|spawn|true)\b)/g);
            for (const [i, token] of tokens.entries()) {
                if (i % 2 === 0) {
                    text.append(token);
                } else {
                    const span = document.createElement("span");
                    span.className = token.startsWith("//") ? "lab-comment" : token.startsWith('"') ? "lab-string" : "lab-keyword";
                    span.textContent = token;
                    text.append(span);
                }
            }
            row.append(number, text);
            code.append(row);
            return row;
        });
    }

    function mount(root, demoId, variables, createSteps, sourceText) {
        if (!root) return;
        root.innerHTML = `
<div class="stream-lab-head">
    <span data-view="progress" role="status">正在加载仓颉示例…</span>
    <div class="stream-lab-controls">
        <button type="button" data-action="back" title="上一步" aria-label="上一步" disabled><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M20 12H5m7-7-7 7 7 7"/></svg></button>
        <button type="button" data-action="step" title="下一步" aria-label="下一步" disabled><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 12h15m-7-7 7 7-7 7"/></svg></button>
        <button type="button" data-action="play" title="自动播放" aria-label="自动播放" disabled>${playIcon}</button>
        <button type="button" data-action="reset" title="重置" aria-label="重置" disabled><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 11a8 8 0 1 1 2.5 6M4 5v6h6"/></svg></button>
    </div>
</div>
<div class="stream-lab-columns">
    <section class="stream-lab-pane" aria-label="仓颉执行步骤">
        <div class="stream-lab-label"><span>main.cj · 完整源码</span><span data-view="line"></span><button class="stream-lab-link" type="button" data-action="copy" disabled>复制源码</button></div>
        <div class="stream-lab-code" data-view="code" tabindex="0" aria-label="仓颉代码"></div>
    </section>
    <div class="stream-lab-pane">
        <div class="stream-lab-label">调试</div>
        <div class="stream-lab-data" data-view="data" tabindex="0" aria-label="调试变量值"></div>
        <div class="stream-lab-label">
            <span>AST 节点树</span>
            <span class="stream-lab-ast-legend"><span>新增</span><span>修改</span></span>
        </div>
        <div class="stream-lab-output" data-view="output" aria-label="AST 节点树"></div>
        <div class="stream-lab-label">渲染结果</div>
        <div class="stream-lab-rendered" data-view="rendered" aria-label="渲染结果"></div>
    </div>
</div>`;
        const view = name => root.querySelector(`[data-view="${name}"]`);
        const play = root.querySelector('[data-action="play"]');
        const step = root.querySelector('[data-action="step"]');
        const back = root.querySelector('[data-action="back"]');
        const reset = root.querySelector('[data-action="reset"]');
        const copy = root.querySelector('[data-action="copy"]');
        const code = view("code");
        let steps, resetDemo, activeRow, source, timer;
        let position = 0;
        const debuggerRows = new Map();
        for (const key of variables) {
            const item = document.createElement("div");
            item.dataset.variable = key;
            const label = document.createElement("span");
            label.className = "stream-lab-key";
            label.textContent = key;
            label.title = key;
            const value = document.createElement("span");
            value.className = "stream-lab-value";
            item.append(label, value);
            view("data").append(item);
            debuggerRows.set(key, value);
        }

        function showData(fields) {
            for (const [key, value] of fields) {
                const cell = debuggerRows.get(key);
                if (cell.textContent !== value) {
                    cell.textContent = value;
                    cell.title = value;
                }
            }
        }

        function pause() {
            clearTimeout(timer);
            timer = undefined;
            play.innerHTML = playIcon;
            play.title = "自动播放";
            play.setAttribute("aria-label", play.title);
            step.disabled = position === steps.length;
            back.disabled = position === 0;
        }

        function startOver() {
            position = 0;
            pause();
            activeRow?.removeAttribute("aria-current");
            activeRow = undefined;
            view("line").textContent = "";
            view("progress").textContent = `就绪 · 0 / ${steps.length}`;
            showData(variables.map(key => [key, "—"]));
            resetDemo();
            play.disabled = false;
        }

        function advance() {
            const { row, run } = steps[position++];
            try {
                activeRow?.removeAttribute("aria-current");
                activeRow = row;
                row.setAttribute("aria-current", "step");
                view("line").textContent = `第 ${row.dataset.line} 行`;
                view("progress").textContent = `${position === steps.length ? "完成" : "执行"} · ${position} / ${steps.length}`;
                run?.();
                back.disabled = false;
                if (position === steps.length) pause();
                return true;
            } catch (error) {
                pause();
                view("progress").textContent = `演示中止 · ${error.message}`;
                play.disabled = true;
                step.disabled = true;
                return false;
            }
        }

        function tick() {
            advance();
            if (timer !== undefined) timer = setTimeout(tick, 720);
        }

        play.addEventListener("click", () => {
            if (timer !== undefined) return pause();
            if (position === steps.length) startOver();
            play.innerHTML = pauseIcon;
            play.title = "暂停";
            play.setAttribute("aria-label", play.title);
            step.disabled = true;
            timer = setTimeout(tick, 0);
        });
        step.addEventListener("click", advance);
        back.addEventListener("click", () => {
            const target = position - 1;
            startOver();
            while (position < target && advance()) { /* Replay to the requested step. */ }
        });
        reset.addEventListener("click", startOver);
        copy.addEventListener("click", async () => {
            try {
                await navigator.clipboard.writeText(source);
                copy.textContent = "已复制";
            } catch {
                copy.textContent = "复制失败";
            }
        });

        try {
            source = sourceText ?? document.getElementById(`${demoId}-source`).textContent;
            const lines = source.replace(/\n$/, "").split("\n");
            const rows = codeRows(code, lines);
            const line = prefix => {
                const index = lines.findIndex(text => text.trimStart().startsWith(prefix));
                if (index < 0) throw new Error(`找不到示例代码 ${prefix}`);
                return rows[index];
            };
            ({ steps, resetDemo } = createSteps(line, showData, view));
            startOver();
            reset.disabled = false;
            copy.disabled = false;
        } catch (error) {
            view("progress").textContent = `无法加载仓颉示例 · ${error.message}`;
        }
    }

    function createTreePreview(output) {
        let previous = new Map();

        function reset() {
            previous.clear();
            const empty = document.createElement("span");
            empty.className = "stream-lab-ast-empty";
            empty.textContent = "等待读取 AST";
            output.replaceChildren(empty);
        }

        function list(nodes, index, reuse = false) {
            const children = document.createElement("ul");
            children.className = "stream-lab-ast";
            for (const node of nodes) {
                const { id, kind, detail, children: descendants } = node;
                const prior = previous.get(id);
                const oldSignature = prior?.signature;
                let entry = reuse ? prior : undefined;
                if (!entry) {
                    const item = document.createElement("li");
                    const row = document.createElement("div");
                    row.className = "stream-lab-ast-row";
                    row.dataset.nodeId = id;
                    const type = document.createElement("span");
                    type.className = "stream-lab-ast-kind";
                    const identifier = document.createElement("span");
                    identifier.className = "stream-lab-ast-meta";
                    identifier.textContent = `#${id}`;
                    const value = document.createElement("span");
                    row.append(type, identifier, value);
                    item.append(row);
                    entry = { item, row, type, value };
                }
                const { item, row, type, value } = entry;
                type.textContent = kind;
                value.textContent = detail;
                entry.node = node;
                entry.signature = JSON.stringify([kind, detail]);
                index.set(id, entry);
                if (!prior) {
                    row.dataset.change = "added";
                } else if (oldSignature !== entry.signature) {
                    row.dataset.change = "updated";
                }
                const oldChildren = item.querySelector(":scope > ul");
                if (descendants.length) {
                    const branch = list(descendants, index, reuse);
                    if (oldChildren) oldChildren.replaceWith(branch);
                    else item.append(branch);
                } else {
                    oldChildren?.remove();
                }
                children.append(item);
            }
            return children;
        }

        function show(tree) {
            const current = new Map();
            output.replaceChildren(list([tree], current));
            previous = current;
        }

        function clearHighlights() {
            for (const { row } of previous.values()) delete row.dataset.change;
        }

        function replaceItems(children, start, deleteCount, inserted) {
            const old = [...children.children];
            const removed = old.slice(start, start + deleteCount);
            const removedIds = removed.flatMap(item =>
                [...item.querySelectorAll("[data-node-id]")].map(row => Number(row.dataset.nodeId)));
            const anchor = old[start + deleteCount] ?? null;
            const added = new Map();
            const replacement = list(inserted, added, true);
            for (const item of removed) {
                if (item.parentElement === children) item.remove();
            }
            for (const item of [...replacement.children]) children.insertBefore(item, anchor);
            for (const id of removedIds) previous.delete(id);
            for (const [id, entry] of added) previous.set(id, entry);
        }

        function spliceChildren({ parentId, start, deleteCount, inserted }) {
            const parent = previous.get(parentId);
            let children = parent.item.querySelector(":scope > ul");
            if (!children) {
                children = list([], previous);
                parent.item.append(children);
            }
            replaceItems(children, start, deleteCount, inserted);
            parent.row.dataset.change = "updated";
        }

        function replace({ replacedId, replacement }) {
            const { item } = previous.get(replacedId);
            const siblings = item.parentElement;
            replaceItems(siblings, [...siblings.children].indexOf(item), 1, [replacement]);
        }

        function renderHtml(target) {
            function render(item) {
                const id = Number(item.firstElementChild.dataset.nodeId);
                const { kind, literal, level, checked } = previous.get(id).node;
                switch (kind) {
                    case "Text": return document.createTextNode(literal);
                    case "SoftBreak": return document.createTextNode("\n");
                    case "InlineCode": {
                        const code = document.createElement("code");
                        code.textContent = literal;
                        return code;
                    }
                    case "FencedCodeBlock": {
                        const pre = document.createElement("pre");
                        const code = document.createElement("code");
                        code.textContent = literal;
                        pre.append(code);
                        return pre;
                    }
                }
                const tags = { Paragraph: "p", TaskList: "ul", TaskListItem: "li" };
                const element = kind === "Document" ? document.createDocumentFragment() :
                    document.createElement(kind === "Heading" ? `h${level}` : tags[kind]);
                if (kind === "TaskList") element.className = "task-list";
                if (kind === "TaskListItem") {
                    element.className = "task-list-item";
                    const checkbox = document.createElement("input");
                    checkbox.type = "checkbox";
                    checkbox.disabled = true;
                    checkbox.checked = checked;
                    element.append(checkbox, " ");
                }
                const children = item.querySelector(":scope > ul")?.children ?? [];
                element.append(...Array.from(children, render));
                return element;
            }

            target.replaceChildren(render(output.firstElementChild.firstElementChild));
        }

        return { reset, show, clearHighlights, spliceChildren, replace, renderHtml };
    }

    const node = (id, kind, children = [], detail = "") => ({ id, kind, children, detail });
    const literalNode = (id, kind, literal, detail = JSON.stringify(literal)) =>
        ({ ...node(id, kind, [], detail), literal });
    const text = (id, value) => literalNode(id, "Text", value);
    const fencedCode = (id, value, language = "") => literalNode(id, "FencedCodeBlock", value,
        language ? `${language} · ${JSON.stringify(value)}` : JSON.stringify(value));
    const editingTree = node(0, "Document", [
        { ...node(1, "Heading", [text(2, "出行清单")], "level = 1"), level: 1 },
        node(4, "Paragraph", [text(6, "天气：晴天。"), node(5, "SoftBreak")]),
        fencedCode(7, "- [ ] 买票\n- [x] 查天气", "md"),
        node(8, "Paragraph", [text(10, "车票已经保存。"), node(9, "SoftBreak")])
    ]);

    function streamingSteps(line, data, view) {
        const preview = createTreePreview(view("output"));
        const rendered = view("rendered");
        const steps = [];
        const add = (prefix, run) => steps.push({ row: line(prefix), run });
        const firstLine = "let a = 2";
        const secondLine = "let sum = a + 3";
        const code = firstLine + "\n" + secondLine;
        const quote = "这是一个引用块";
        const formula = "a^2 + b^2 = c^2";
        const chunks = [
            { input: "# 小示例\n", block: node(1, "Heading", [text(2, "小示例")], "level = 1"), html: "<h1>小示例</h1>" },
            { input: "```cj\n" },
            { input: firstLine + "\n" },
            { input: secondLine + "\n" },
            { input: "```\n", block: node(3, "FencedCodeBlock", [], `cj · ${JSON.stringify(code)}`),
                html: `<pre><code>${code}</code></pre>` },
            { input: `> ${quote}\n\n`, block: node(4, "Blockquote", [node(5, "Paragraph", [text(6, quote)])]),
                html: `<blockquote><p>${quote}</p></blockquote>` },
            { input: `$$\n${formula}\n` },
            { input: "$$\n", block: node(7, "MathBlock", [], JSON.stringify(formula)),
                html: '<math display="block"><mrow><msup><mi>a</mi><mn>2</mn></msup><mo>+</mo><msup><mi>b</mi><mn>2</mn></msup><mo>=</mo><msup><mi>c</mi><mn>2</mn></msup></mrow></math>' }
        ];
        const blocks = [];
        add("let chunks =");
        add("let session =");
        add("let html =");
        for (const { input, block, html } of chunks) {
            if (block) blocks.push(block);
            const tree = node(0, "Document", [...blocks]);
            add("for (chunk in chunks)", () => data([["chunk", JSON.stringify(input)]]));
            add("let update = session.feed(chunk)");
            add("let ast =", () => preview.show(tree));
            add("for (fragment in update.emittedHtmlFragments)");
            if (html) {
                add("html.append(fragment.html)", () => rendered.insertAdjacentHTML("beforeend", html));
            }
        }
        add("let finalUpdate = session.finalize()", () => data([["chunk", "—"]]));
        add("for (fragment in finalUpdate.emittedHtmlFragments)");
        return { steps, resetDemo() {
            preview.reset();
            rendered.replaceChildren();
        } };
    }

    function paragraphPatches(splice) {
        const { parentId, start, deleteCount, inserted } = splice;
        const parent = editingTree.children.find(({ id }) => id === parentId);
        const children = [...parent.children];
        children.splice(start, deleteCount, ...inserted);
        return [splice, { replacedId: parentId, replacement: { ...parent, children } }];
    }

    function describePatch(patch) {
        const label = ({ id, kind }) => `${kind} #${id}`;
        if (patch.replacement) {
            return { op: "replace", replacedId: patch.replacedId, replacement: label(patch.replacement) };
        }
        const { parentId, start, deleteCount, inserted, textSplices } = patch;
        const details = { op: "spliceChildren", parentId, start, deleteCount, inserted: inserted.map(label) };
        if (textSplices) details.textSplices = textSplices;
        return details;
    }

    function editingSteps(line, data, view, { start, end, replacement, patches }) {
        const preview = createTreePreview(view("output"));
        const rendered = view("rendered");
        const renderHtml = () => preview.renderHtml(rendered);
        const steps = [];
        const add = (prefix, run) => steps.push({ row: line(prefix), run });
        add("let source =");
        add("let codec =");
        add("registerHeadingEditingCodecs(codec)");
        add("registerParagraphEditingCodecs(codec)");
        add("registerFencedCodeBlockEditingCodecs(codec)");
        add("registerTaskListEditingCodecs(codec)");
        add("let session =");
        add("let before =");
        add("let preview =", () => preview.show(editingTree));
        add("var html =", renderHtml);
        add("session.applyEdits(", () => data([["edit", `[${start}, ${end}) → ${JSON.stringify(replacement)}`]]));
        add("session.flush()");
        add("let after =");
        add("let transaction =", preview.clearHighlights);
        for (const patch of patches) {
            add("for (patch in after.patches)", () => data([["patch", JSON.stringify(describePatch(patch), null, 2)]]));
            add("if (let Some(replacement)");
            if (patch.replacement) {
                add("transaction.replace(", () => preview.replace(patch));
            } else {
                add("transaction.spliceChildren(", () => preview.spliceChildren(patch));
            }
        }
        add("transaction.commit(");
        add("html = preview.snapshot", renderHtml);
        add("after.release()");
        add("before.release()");
        add("session.close()");
        return { steps, resetDemo() {
            preview.reset();
            rendered.replaceChildren();
        } };
    }

    mount(document.querySelector("[data-stream-lab]"), "streaming", ["chunk"], streamingSteps);
    const editingSource = document.getElementById("editing-source")?.textContent;
    if (editingSource) {
        const edits = [
            { id: "editing", start: 11, end: 13, replacement: "小雨", patches: paragraphPatches({
                parentId: 4, start: 0, deleteCount: 1, inserted: [text(6, "天气：小雨。")],
                textSplices: [{ nodeId: 6, startByte: 9, endByte: 15, inserted: "小雨" }]
            }) },
            { id: "structure", start: 11, end: 13, replacement: "`雨天`", patches: paragraphPatches({
                parentId: 4, start: 0, deleteCount: 2,
                inserted: [
                    text(6, "天气："), literalNode(11, "InlineCode", "雨天"),
                    text(13, "。"), node(12, "SoftBreak")
                ]
            }) },
            { id: "deletion", start: 16, end: 17, replacement: "", patches: [{
                parentId: 0, start: 2, deleteCount: 2,
                inserted: [
                    node(11, "Paragraph", [text(12, "``md")]),
                    node(13, "TaskList", [
                        { ...node(14, "TaskListItem", [text(16, "买票")], "[ ]"), checked: false },
                        { ...node(17, "TaskListItem", [text(19, "查天气")], "[x]"), checked: true }
                    ]),
                    fencedCode(20, "\n车票已经保存。")
                ]
            }] }
        ];
        for (const edit of edits) {
            const { id, start, end, replacement } = edit;
            const input = `EditingTextEdit(EditingRange(${start}, ${end}, coordinate: EditingCoordinate.Utf16), ${JSON.stringify(replacement)})`;
            mount(document.querySelector(`[data-${id}-lab]`), id, ["edit", "patch"],
                (line, data, view) => editingSteps(line, data, view, edit),
                editingSource.replace("{{edit}}", input));
        }
    }
})();
