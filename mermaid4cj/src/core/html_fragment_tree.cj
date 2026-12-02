package mermaid4cj.core

import std.collection.ArrayList
import std.regex.Regex

private class FragmentNode {
    let name: String
    let text: String
    let attributes: Array<FragmentAttribute>
    let namespace: Int64
    let children = ArrayList<FragmentNode>()
    var parent: ?FragmentNode = None<FragmentNode>
    var stackPosition: Int64 = -1
    FragmentNode(name: String, text!: String = "", attributes!: Array<FragmentAttribute> = [], namespace!: Int64 = 0) {
        this.name = name
        this.text = text
        this.attributes = attributes
        this.namespace = namespace
    }
}

private func fragmentContains(values: Array<String>, value: String): Bool {
    for (candidate in values) {
        if (candidate == value) {
            return true
        }
    }
    return false
}

private func fragmentEscape(value: String, attribute!: Bool = false): String {
    let amp = value.replace("&", "&amp;").replace("\u{a0}", "&nbsp;")
    return if (attribute) {
        amp.replace("\"", "&quot;")
    } else {
        amp.replace("<", "&lt;").replace(">", "&gt;")
    }
}

private func fragmentAttributeName(name: String): Bool {
    if (fragmentContains(fragmentAllowedAttributes, name)) {
        return true
    }
    let data = name.startsWith("data-");
    let aria = name.startsWith("aria-")
    if (!data && !aria) {
        return false
    }
    let rest = name[5..]
    if (rest.isEmpty()) {
        return false
    }
    for (rune in rest.runes()) {
        let code = UInt32(rune)
        if ((code >= 0x30 && code <= 0x39) || (code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A) ||
            code == 0x5F || code == 0x2D) {
            continue
        }
        // The fixed non-u JS data-name range includes both surrogate halves;
        // a valid astral UTF8 scalar therefore belongs to it as a whole too.
        if (data && (code == 0x2E || code >= 0xB7)) {
            continue
        }
        return false
    }
    return true
}

private let fragmentAllowedUri = Regex(
    "^(?:(?:(?:f|ht)tps?|mailto|tel|callto|sms|cid|xmpp|matrix):|[^a-z]|[a-z+.\\-]+(?:[^a-z+.\\-:]|\u{24}))", [])

private func fragmentAttributeAllowed(attribute: FragmentAttribute, tag: String): Bool {
    if (!fragmentAttributeName(attribute.name)) {
        return false
    }
    if (attribute.name.startsWith("data-") || attribute.name.startsWith("aria-")) {
        return true
    }
    if (fragmentContains(fragmentUriSafeAttributes, attribute.name)) {
        return true
    }
    let output = StringBuilder()
    for (rune in attribute.value.runes()) {
        let code = UInt32(rune)
        if (code <= 0x20 || code == 0xA0 || code == 0x1680 || code == 0x180E || (code >= 0x2000 && code <= 0x2029) ||
            code == 0x205F || code == 0x3000) {
            continue
        }
        output.append(rune.toString())
    }
    let uri = output.toString().toAsciiLower()
    if (uri.isEmpty() || fragmentAllowedUri.find(uri).isSome()) {
        return true
    }
    return (attribute.name == "src" || attribute.name == "href" || attribute.name == "xlink:href") && fragmentContains(
        fragmentDataUriTags, tag) && uri.startsWith("data:")
}

private class FragmentTree {
    let preserveLinkTarget: Bool
    let forbidStyle: Bool
    let root = FragmentNode("body")
    let documentHead = FragmentNode("head")
    var bodyStarted = false
    let stack = ArrayList<FragmentNode>()
    let active = ArrayList<FragmentNode>()
    FragmentTree(preserveLinkTarget: Bool, leadingWhitespace: String, forbidStyle: Bool) {
        this.preserveLinkTarget = preserveLinkTarget
        this.forbidStyle = forbidStyle
        root.stackPosition = 0
        stack.add(root)
        if (!leadingWhitespace.isEmpty()) {
            let prefix = FragmentNode("", text: leadingWhitespace);
            prefix.parent = Some(root)
            root.children.add(prefix)
        }
    }
    func beginBody(): Unit {
        bodyStarted = true
        truncate(1)
        while (!active.isEmpty()) {
            active.remove(at: active.size - 1)
        }
    }
    func headContainer(): Bool {
        if (bodyStarted) {
            return false
        }
        for (node in stack) {
            if (node.name == "template") {
                return true
            }
        }
        return fragmentContains(["title", "script", "style"], stack[stack.size - 1].name)
    }
    func headStart(token: FragmentToken): Bool {
        if (bodyStarted || headContainer()) {
            return false
        }
        if (token.name == "html" || token.name == "head") {
            return true
        }
        if (token.name == "body") {
            beginBody();
            return true
        }
        if (fragmentContains(
            ["base", "basefont", "bgsound", "link", "meta", "title", "noscript", "noframes", "script", "style",
                "template"], token.name)) {
            if (stack.size == 1) {
                push(documentHead)
            }
            open(token.name, attributes: token.attributes)
            return true
        }
        beginBody();
        return false
    }
    func push(node: FragmentNode): Unit {
        node.stackPosition = stack.size
        stack.add(node)
    }
    func stackIndex(node: FragmentNode): Int64 {
        let index = node.stackPosition
        return if (index >= 0 && index < stack.size && refEq(stack[index], node)) {
            index
        } else {
            -1
        }
    }
    func truncate(index: Int64): Unit {
        while (stack.size > index) {
            stack[stack.size - 1].stackPosition = -1
            stack.remove(at: stack.size - 1)
        }
    }
    func closeName(name: String): Unit {
        var index = stack.size
        while (index > 1) {
            index--;
            if (stack[index].name == name) {
                truncate(index);
                return
            }
        }
    }
    func inScope(names: Array<String>, boundaries: Array<String>): Int64 {
        var index = stack.size
        while (index > 1) {
            index--
            if (fragmentContains(names, stack[index].name)) {
                return index
            }
            if (fragmentContains(boundaries, stack[index].name)) {
                break
            }
        }
        return -1
    }
    func removeChild(parent: FragmentNode, node: FragmentNode): Unit {
        for (index in 0..parent.children.size) {
            if (refEq(parent.children[index], node)) {
                parent.children.remove(at: index);
                return
            }
        }
    }
    func insertBefore(parent: FragmentNode, node: FragmentNode, before: FragmentNode): Unit {
        let tail = ArrayList<FragmentNode>()
        while (!parent.children.isEmpty() && !refEq(parent.children[parent.children.size - 1], before)) {
            tail.add(parent.children.remove(at: parent.children.size - 1))
        }
        if (!parent.children.isEmpty()) {
            tail.add(parent.children.remove(at: parent.children.size - 1))
        }
        node.parent = Some(parent)
        parent.children.add(node)
        while (!tail.isEmpty()) {
            parent.children.add(tail.remove(at: tail.size - 1))
        }
    }
    func namespaceFor(name: String): Int64 {
        let current = stack[stack.size - 1]
        if (current.namespace == 2 && current.name == "annotation-xml" && name == "svg") {
            return 1
        }
        if (current.namespace == 0 || htmlIntegration(current) || (mathTextIntegration(current) && name != "mglyph" &&
            name != "malignmark")) {
            return if (name == "svg") {
                1
            } else if (name == "math") {
                2
            } else {
                0
            }
        }
        return current.namespace
    }
    func mathTextIntegration(node: FragmentNode): Bool {
        return node.namespace == 2 && fragmentContains(["mi", "mo", "mn", "ms", "mtext"], node.name)
    }
    func htmlIntegration(node: FragmentNode): Bool {
        if (node.namespace == 1) {
            return fragmentContains(["foreignobject", "desc", "title"], node.name)
        }
        if (node.namespace == 2 && node.name == "annotation-xml") {
            for (attribute in node.attributes) {
                if (attribute.name == "encoding") {
                    let value = attribute.value.toAsciiLower()
                    return value == "text/html" || value == "application/xhtml+xml"
                }
            }
        }
        return false
    }
    func foreignContent(): Bool {
        let current = stack[stack.size - 1]
        return current.namespace != 0 && !htmlIntegration(current) && !mathTextIntegration(current)
    }
    func attach(node: FragmentNode): Unit {
        var parent = stack[stack.size - 1]
        // Actual frozen Chrome121 constructs over-deep elements as siblings of
        // their parent. The implicit html node adds one level above this body.
        if (stack.size > 511) {
            if (let Some(above) <- parent.parent) {
                parent = above
            }
        }
        node.parent = Some(parent)
        parent.children.add(node)
    }
    func reconstruct(): Unit {
        var first = active.size
        while (first > 0 && stackIndex(active[first - 1]) < 0) {
            first--
        }
        while (first < active.size) {
            let previous = active[first]
            let node = FragmentNode(previous.name, attributes: previous.attributes)
            attach(node);
            push(node);
            active[first] = node
            first++
        }
    }
    func closeFormatting(name: String): Unit {
        var index = active.size
        while (index > 0) {
            index--
            if (active[index].name == name) {
                let at = stackIndex(active[index])
                // Adoption-agency furthest-block case. The temporary tree is
                // repaired before sanitization/serialization; no family AST.
                if (at >= 0) {
                    var blockAt = at + 1
                    while (blockAt < stack.size && !fragmentContains(fragmentBlocks, stack[blockAt].name)) {
                        blockAt++
                    }
                    if (blockAt < stack.size) {
                        let formatting = active[index];
                        let block = stack[blockAt]
                        if (let Some(parent) <- formatting.parent) {
                            if (let Some(previous) <- block.parent) {
                                removeChild(previous, block)
                            }
                            let sibling = ArrayList<FragmentNode>()
                            while (!parent.children.isEmpty() &&
                                    !refEq(parent.children[parent.children.size - 1], formatting)) {
                                sibling.add(parent.children.remove(at: parent.children.size - 1))
                            }
                            block.parent = Some(parent)
                            parent.children.add(block)
                            while (!sibling.isEmpty()) {
                                parent.children.add(sibling.remove(at: sibling.size - 1))
                            }
                            let clone = FragmentNode(formatting.name, attributes: formatting.attributes,
                                namespace: formatting.namespace)
                            for (child in block.children) {
                                child.parent = Some(clone)
                                clone.children.add(child)
                            }
                            while (!block.children.isEmpty()) {
                                block.children.remove(at: block.children.size - 1)
                            }
                            clone.parent = Some(block)
                            block.children.add(clone)
                            truncate(at);
                            push(block);
                            active.remove(at: index);
                            return
                        }
                    }
                }
                if (at >= 0) {
                    truncate(at)
                }
                active.remove(at: index);
                return
            }
        }
        closeName(name)
    }
    func hasActive(name: String): Bool {
        for (node in active) {
            if (node.name == name) {
                return true
            }
        };
        return false
    }
    func open(name: String, attributes!: Array<FragmentAttribute> = []): Unit {
        let node = FragmentNode(name, attributes: attributes, namespace: namespaceFor(name));
        attach(node)
        if (node.namespace != 0 || !fragmentContains(fragmentVoidTags, name)) {
            push(node)
        }
        if (node.namespace == 0 && fragmentContains(fragmentFormattingTags, name)) {
            active.add(node)
        }
    }
    func start(token: FragmentToken): Unit {
        let name = token.name
        // DOMPurify _initDocument uses DOMParser's full Document and returns
        // body, not a body-context innerHTML fragment. Initial head content is
        // parsed in a separate temporary head; later body title remains valid.
        if (!bodyStarted && headStart(token)) {
            return
        }
        let current = stack[stack.size - 1]
        let specialMath = mathTextIntegration(current) && (name == "mglyph" || name == "malignmark")
        let svgInAnnotation = current.namespace == 2 && current.name == "annotation-xml" && name == "svg"
        if ((foreignContent() || specialMath) && !svgInAnnotation) {
            var breakout = fragmentContains(fragmentForeignBreakout, name)
            if (name == "font") {
                for (attribute in token.attributes) {
                    if (fragmentContains(["color", "face", "size"], attribute.name)) {
                        breakout = true
                        break
                    }
                }
            }
            // Blink's foreign-content insertion never runs HTML wrapper,
            // active-formatting/list/table or HTML-void rules for this branch.
            if (!breakout) {
                open(name, attributes: token.attributes);
                return
            }
            while (stack.size > 1 && foreignContent()) {
                truncate(stack.size - 1)
            }
        }
        // HTML processing, including reprocessed foreign breakout tokens.
        if (name == "html" || name == "body" || name == "head") {
            return
        }
        if (name == "a" && hasActive("a")) {
            closeFormatting("a")
        }
        if (fragmentContains(fragmentBlocks, name)) {
            closeName("p")
        }
        if (name == "li") {
            let at = inScope(["li"], ["ul", "ol", "html", "table", "template"])
            if (at >= 0) {
                truncate(at)
            }
        }
        if (name == "option" && stack[stack.size - 1].name == "option") {
            truncate(stack.size - 1)
        }
        if (name == "dd" || name == "dt") {
            var index = stack.size
            while (index > 1) {
                index--;
                if (stack[index].name == "dd" || stack[index].name == "dt") {
                    truncate(index);
                    break
                }
            }
        }
        if (fragmentContains(["td", "th", "tr", "tbody", "thead", "tfoot"], name)) {
            let cell = inScope(["td", "th"], ["table", "html", "template"])
            if (cell >= 0) {
                truncate(cell)
            }
            if (name != "td" && name != "th") {
                let row = inScope(["tr"], ["table", "html", "template"])
                if (row >= 0) {
                    truncate(row)
                }
            }
            if (fragmentContains(["tbody", "thead", "tfoot"], name)) {
                let section = inScope(["tbody", "thead", "tfoot"], ["table", "html", "template"])
                if (section >= 0) {
                    truncate(section)
                }
            }
            if (fragmentContains(["td", "th", "tr"], name) && stack[stack.size - 1].name == "table") {
                open("tbody")
            }
            if ((name == "td" || name == "th") && fragmentContains(["tbody", "thead", "tfoot"],
                stack[stack.size - 1].name)) {
                open("tr")
            }
        }
        reconstruct();
        open(name, attributes: token.attributes)
    }
    func end(token: FragmentToken): Unit {
        if (!bodyStarted) {
            if (token.name == "head") {
                truncate(1);
                return
            }
            if (token.name == "body" || token.name == "html" || token.name == "br") {
                beginBody()
            } else if (stack.size == 1 || refEq(stack[stack.size - 1], documentHead)) {
                return
            }
        }
        if (stack[stack.size - 1].namespace != 0) {
            if (token.name == "br" || token.name == "p") {
                while (stack.size > 1 && foreignContent()) {
                    truncate(stack.size - 1)
                }
            } else {
                var index = stack.size
                while (index > 1) {
                    index--
                    if (stack[index].name == token.name) {
                        truncate(index);
                        return
                    }
                    if (stack[index].namespace == 0) {
                        break
                    }
                }
            }
        }
        if (token.name == "html" || token.name == "body" || token.name == "head") {
            return
        }
        if (token.name == "br") {
            open("br");
            return
        }
        if (fragmentContains(fragmentFormattingTags, token.name)) {
            closeFormatting(token.name)
        } else {
            closeName(token.name)
        }
    }
    func text(value: String, references!: Bool = true): Unit {
        if (value.isEmpty()) {
            return
        }
        // HTML tokenization resolves references before tree insertion. Initial,
        // in-head and after-head character buffers consume leading HTML space
        // outside the returned body before reprocessing their non-space tail.
        var characters = if (references) {
            fragmentReferences(value)
        } else {
            value.replace("\u{0}", "\u{fffd}")
        }
        if (!bodyStarted && !headContainer()) {
            var first: Int64 = 0
            while (first < characters.size && mermaidHtmlSpace(characters[first])) {
                first++
            }
            if (first == characters.size) {
                return
            }
            characters = characters[first..]
            beginBody()
        }
        let inForeign = foreignContent()
        if (!inForeign) {
            reconstruct()
        }
        let node = FragmentNode("", text: characters)
        if (!inForeign && fragmentContains(["table", "tbody", "thead", "tfoot", "tr"], stack[stack.size - 1].name)) {
            var nonSpace = false
            for (byte in characters.toArray()) {
                if (!mermaidHtmlSpace(byte)) {
                    nonSpace = true
                    break
                }
            }
            if (nonSpace) {
                let at = inScope(["table"], ["html", "template"])
                if (at >= 0) {
                    let table = stack[at]
                    if (let Some(parent) <- table.parent) {
                        insertBefore(parent, node, table);
                        return
                    }
                }
            }
        }
        let parent = stack[stack.size - 1];
        node.parent = Some(parent)
        parent.children.add(node)
    }
    func safeAttributes(node: FragmentNode): Array<FragmentAttribute> {
        let output = ArrayList<FragmentAttribute>()
        var target: ?String = None<String>
        var temporary: ?String = None<String>
        let hooked = preserveLinkTarget && node.namespace == 0 && node.name == "a"
        if (hooked) {
            for (attribute in node.attributes) {
                if (attribute.name == "target") {
                    target = Some(attribute.value)
                }
                if (attribute.name == "data-temp-href-target") {
                    temporary = Some(attribute.value)
                }
            }
            if (target.isNone()) {
                target = temporary
            }
        }
        var relPresent = false
        for (attribute in node.attributes) {
            if (hooked && (attribute.name == "target" || attribute.name == "data-temp-href-target")) {
                continue
            }
            if (!fragmentAttributeAllowed(attribute, node.name)) {
                continue
            }
            if (hooked && target == Some("_blank") && attribute.name == "rel") {
                output.add(FragmentAttribute("rel", "noopener", attribute.start, attribute.end));
                relPresent = true
            } else {
                output.add(attribute)
            }
        }
        if (let Some(value) <- target) {
            // common.ts hooks run for removeScript and then sanitizeText. The
            // second pass keeps existing rel in place and appends target last.
            if (value == "_blank" && !relPresent) {
                output.add(FragmentAttribute("rel", "noopener", -1, -1))
            }
            output.add(FragmentAttribute("target", value, -1, -1))
        }
        return output.toArray()
    }
    func validNamespace(node: FragmentNode): Bool {
        let parent = node.parent ?? root
        if (node.namespace == 1) {
            if (parent.namespace == 0) {
                return node.name == "svg"
            }
            if (parent.namespace == 2) {
                return node.name == "svg" && (parent.name == "annotation-xml" || mathTextIntegration(parent))
            }
            return fragmentContains(fragmentAllSvgTags, node.name)
        }
        if (node.namespace == 2) {
            if (parent.namespace == 0) {
                return node.name == "math"
            }
            if (parent.namespace == 1) {
                return node.name == "math" && parent.name == "annotation-xml"
            }
            return fragmentContains(fragmentAllMathTags, node.name)
        }
        if (parent.namespace == 1 && parent.name != "annotation-xml") {
            return false
        }
        if (parent.namespace == 2 && !mathTextIntegration(parent)) {
            return false
        }
        return !fragmentContains(fragmentAllMathTags, node.name) && (fragmentContains(
            ["title", "style", "font", "a", "script"], node.name) || !fragmentContains(fragmentAllSvgTags, node.name))
    }
    func serialize(): String {
        let output = StringBuilder();
        let frames = ArrayList<(FragmentNode, Bool)>()
        var index = root.children.size
        while (index > 0) {
            index--;
            frames.add((root.children[index], false))
        }
        while (!frames.isEmpty()) {
            let (node, closing) = frames[frames.size - 1];
            frames.remove(at: frames.size - 1)
            if (closing) {
                output.append("</" + fragmentSerializedName(node.name, node.namespace, false) + ">");
                continue
            }
            if (node.name.isEmpty()) {
                let rawStyle = if (let Some(parent) <- node.parent) {
                    parent.namespace == 0 && parent.name == "style"
                } else {
                    false
                }
                output.append(if (rawStyle) {
                    node.text
                } else {
                    fragmentEscape(node.text)
                });
                continue
            }
            // DOMPurify first applies one union allowlist (with KEEP_CONTENT
            // for disallowed names), then independently namespace-validates
            // allowed elements. Invalid namespaces drop the entire subtree.
            let allowed = fragmentContains(fragmentGlobalTags, node.name) || (!forbidStyle && node.name == "style")
            if (!allowed) {
                if (fragmentContains(fragmentForbiddenContent, node.name)) {
                    continue
                }
            } else {
                if (!validNamespace(node)) {
                    continue
                }
                output.append("<" + fragmentSerializedName(node.name, node.namespace, false))
                for (attribute in safeAttributes(node)) {
                    output.append(
                        " " + fragmentSerializedName(attribute.name, node.namespace, true) + "=\"" + fragmentEscape(
                            attribute.value, attribute: true) + "\"")
                }
                output.append(">")
                if (node.namespace == 0 && fragmentContains(fragmentVoidTags, node.name)) {
                    continue
                }
                frames.add((node, true))
            }
            var child = node.children.size
            while (child > 0) {
                child--
                if (!allowed) {
                    node.children[child].parent = node.parent
                }
                frames.add((node.children[child], false))
            }
        }
        return output.toString()
    }
}
// Candidate producer normalization only; not the display-only06 HTML parser.
// Actual fixed DOMPurify returns a String without '<' unchanged before parsing.
private func fragmentNormalizePass(source: String, preserveLinkTarget: Bool, forbidStyle: Bool): String {
    if (!source.contains("<")) {
        return source
    }
    var prefixEnd: Int64 = 0
    while (prefixEnd < source.size && (source[prefixEnd] == b'\r' || source[prefixEnd] == b'\n' || source[prefixEnd] ==
            b'\t' || source[prefixEnd] == b' ')) {
        prefixEnd++
    }
    let tokenizer = FragmentTokenizer(source);
    let tree = FragmentTree(preserveLinkTarget, source[0..prefixEnd], forbidStyle)
    while (true) {
        // Same namespace/integration-point condition as the fixed browser's
        // tokenizer flag (HTMLTreeBuilder::ConstructTree, lines400–411).
        tokenizer.allowCdata = tree.foreignContent()
        let token = tokenizer.next()
        match (token.kind) {
            case 0 => break
            case 1 => tree.text(token.text)
            case 2 | 6 =>
                tree.start(token)
                if (token.kind == 6 && tree.stack[tree.stack.size - 1].namespace != 0 &&
                    tree.stack[tree.stack.size - 1].name == token.name) {
                    tree.end(token)
                }
                if (tree.stack[tree.stack.size - 1].namespace == 0 && fragmentContains(
                    ["textarea", "title", "script", "style", "xmp", "iframe", "noembed", "noframes"], token.name)) {
                    tokenizer.textMode(token.name, token.name == "textarea" || token.name == "title")
                }
            case 3 => tree.end(token)
            case 5 => tree.text(token.text, references: false)
            case _ => ()
        }
    }
    return tree.serialize()
}

// common.sanitizeText uses removeScript (default DOMPurify with style allowed)
// only for safe HTML profiles, then always a second FORBID_TAGS style pass.
// Each pass has its own no-'<' fast path and parses the preceding serialized fragment.
protected func mermaidNormalizeHtmlFragment(source: String, preserveLinkTarget!: Bool = false): String {
    let input = if (preserveLinkTarget) {
        fragmentNormalizePass(source, true, false)
    } else {
        source
    }
    return fragmentNormalizePass(input, preserveLinkTarget, true)
}
