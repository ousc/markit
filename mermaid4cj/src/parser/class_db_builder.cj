package mermaid4cj.parser

import std.collection.{ArrayList, HashMap}
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.*
import mermaid4cj.core.mermaidNormalizeHtmlFragment

private let classMethodPattern = Regex(
    "([#+~-])?([^\\n\\r\u{2028}\u{2029}]+)\\(([^\\n\\r\u{2028}\u{2029}]*)\\)([\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}$*])?([^\\n\\r\u{2028}\u{2029}]*)([$*])?",
    [RegexFlag.Unicode])

internal func classPrepend(value: String, items: Array<String>): Array<String> {
    return Array<String>(items.size + 1, {
        i => if (i == 0) {
            value
        } else {
            items[i - 1]
        }
    })
}

internal func classAppend(items: Array<String>, value: String): Array<String> {
    return Array<String>(items.size + 1, {
        i => if (i < items.size) {
            items[i]
        } else {
            value
        }
    })
}

internal func classLegacyMarker(marker: String): String {
    return match (marker) {
        case "extension" => "inheritance";
        case "dependency" => "association";
        case "none" => "";
        case _ => marker
    }
}

internal func classLegacyRelation(start: String, end: String, dashed: Bool): ClassRelationType {
    if (start == "extension" || end == "extension") {
        return if (dashed) {
            ClassRelationType.Realization
        } else {
            ClassRelationType.Inheritance
        }
    }
    if (start == "composition" || end == "composition") {
        return ClassRelationType.Composition
    }
    if (start == "aggregation" || end == "aggregation") {
        return ClassRelationType.Aggregation
    }
    if (start == "lollipop" || end == "lollipop") {
        return ClassRelationType.Lollipop
    }
    if (start == "dependency" || end == "dependency") {
        return if (dashed) {
            ClassRelationType.Dependency
        } else {
            ClassRelationType.Association
        }
    }
    return if (dashed) {
        ClassRelationType.DashedLink
    } else {
        ClassRelationType.Link
    }
}

internal func classRelationToken(start: String, end: String, dashed: Bool): String {
    let first = match (start) {
        case "extension" => "<|";
        case "dependency" => "<";
        case "composition" => "*";
        case "aggregation" => "o";
        case "lollipop" => "()";
        case _ => ""
    }
    let last = match (end) {
        case "extension" => "|>";
        case "dependency" => ">";
        case "composition" => "*";
        case "aggregation" => "o";
        case "lollipop" => "()";
        case _ => ""
    }
    return first + (if (dashed) {
        ".."
    } else {
        "--"
    }) + last
}

internal class ClassDbBuilder {
    let context: MermaidSourceContext
    let classes = ArrayList<ClassDef>()
    let namespaces = ArrayList<ClassNamespace>()
    let notes = ArrayList<ClassNote>()
    let relations = ArrayList<ClassRelation>()
    let interfaces = ArrayList<ClassInterface>()
    let styleDefinitions = ArrayList<ClassStyleDefinition>()
    let classIndex = HashMap<String, ClassDef>()
    let namespaceIndex = HashMap<String, ClassNamespace>()
    let noteIndex = HashMap<String, ClassNote>()
    let styleIndex = HashMap<String, ClassStyleDefinition>()
    let namespaceStack = ArrayList<String>()
    let diagnostics = ArrayList<MermaidDiagnostic>()
    var metadata = MermaidMetadata()
    var direction = "TB"
    var failed = false
    ClassDbBuilder(context: MermaidSourceContext) {
        this.context = context
    }
    func diagnostic(code: String, message: String, span: MermaidSourceSpan, error: Bool): Unit {
        diagnostics.add(MermaidDiagnostic(code, message, span, if (error) {
            MermaidDiagnosticSeverity.Error
        } else {
            MermaidDiagnosticSeverity.Warning
        }));
        if (error) {
            failed = true
        }
    }
    func sanitize(text: String): String {
        let config = context.config
        let html = config.htmlLabels ?? config.flowchart.htmlLabels ?? true
        let security = config.securityLevel ?? "strict"
        return mermaidNormalizeHtmlFragment(text,
            preserveLinkTarget: html && (security == "strict" || security == "antiscript" || security == "sandbox"))
    }
    func splitName(raw: String): (String, String) {
        let id = sanitize(raw)
        if (let Some(at) <- id.indexOf("~")) {
            if (at > 0) {
                let tail = id[at + 1..];
                let end = tail.indexOf("~") ?? tail.size;
                return (sanitize(id[..at]), sanitize(tail[..end]))
            }
        };
        return (id, "")
    }
    func addClass(raw: String, span: MermaidSourceSpan): ClassDef {
        let (name, typeName) = splitName(sanitize(raw))
        if (let Some(previous) <- classIndex.get(name)) {
            previous.sourceSpans.add(span);
            return previous
        }
        let node = ClassDef(sanitize(name), genericType: if (typeName.isEmpty()) {
            None<String>
        } else {
            Some(typeName)
        })
        node.sourceSpans.add(span);
        classIndex[node.id] = node
        classes.add(node);
        return node
    }
    func findClass(raw: String): ?ClassDef {
        let (name, _) = splitName(raw);
        return classIndex.get(name)
    }
    func setLabel(raw: String, label: String, span: MermaidSourceSpan): Unit {
        if (let Some(node) <- findClass(sanitize(raw))) {
            node.assignLabel(sanitize(label))
        } else {
            diagnostic("class.db.class-missing", "Cannot set a label on an absent class", span, true)
        }
    }
    func cleanupLabel(text: String): String {
        return sanitize(classTrimJs(if (text.startsWith(":")) {
            text[1..]
        } else {
            text
        }))
    }
    func addAnnotation(raw: String, annotation: String, span: MermaidSourceSpan): Unit {
        if (let Some(node) <- findClass(raw)) {
            node.annotations.add(annotation)
        } else {
            diagnostic("class.db.class-missing", "Cannot annotate an absent class", span, true)
        }
    }
    func makeMember(raw: String, span: MermaidSourceSpan): ?ClassMember {
        let isMethod = raw.indexOf(")").isSome() && (raw.indexOf(")").getOrThrow() > 0)
        let text = sanitize(raw)
        var id = "";
        var visibility = "";
        var classifier = "";
        var parameters: ?String = None;
        var returns: ?String = None
        if (isMethod) {
            if (let Some(found) <- classMethodPattern.find(text, group: true)) {
                visibility = classTrimJs(found.matchString(1))
                id = found.matchString(2)
                parameters = Some(classTrimJs(found.matchString(3)))
                classifier = classTrimJs(found.matchString(4))
                var result = classTrimJs(found.matchString(5))
                if (classifier.isEmpty() && !result.isEmpty() && (result.endsWith("$") || result.endsWith("*"))) {
                    classifier = result[result.size - 1..]
                    result = result[..result.size - 1]
                }
                returns = Some(result)
            } else {
                diagnostic("class.member.invalid", "Class method cannot be materialized by the fixed member parser",
                    span, true);
                return None<ClassMember>
            }
        } else {
            var first: Int64 = 0;
            var last = text.size
            if (!text.isEmpty() && (text[0] == b'#' || text[0] == b'+' || text[0] == b'~' || text[0] == b'-')) {
                visibility = text[..1]
                first = 1
            }
            if (last > first && (text.endsWith("$") || text.endsWith("*"))) {
                classifier = text[last - 1..]
                last--
            }
            id = text[first..last]
        }
        id = (if (id.startsWith(" ")) {
            " "
        } else {
            ""
        }) + classTrimJs(id)
        return Some(
            ClassMember("", isMethod, id: Some(id), visibility: visibility, classifier: classifier,
                parameters: parameters, returnType: returns, rawText: Some(text), sourceSpan: Some(span)))
    }
    func addMember(raw: String, value: String, span: MermaidSourceSpan): Unit {
        addClass(raw, span)
        let selected = findClass(raw)
        if (selected.isNone()) {
            diagnostic("class.db.class-missing", "Cannot add a member to an absent class", span, true);
            return
        }
        let node = selected.getOrThrow();
        let text = classTrimJs(value)
        if (text.startsWith("<<") && text.endsWith(">>")) {
            node.annotations.add(sanitize(text[2..text.size - 2]))
        } else if (!text.isEmpty()) {
            if (let Some(member) <- makeMember(text, span)) {
                node.members.add(member)
            }
        }
    }
    func addMembers(raw: String, values: Array<String>, spans: Array<MermaidSourceSpan>, span: MermaidSourceSpan): Unit {
        var i = values.size;
        while (i > 0) {
            i--;
            addMember(raw, values[i], if (i < spans.size) {
                spans[i]
            } else {
                span
            });
            if (failed) {
                return
            }
        }
    }
    func addNote(text: String, className: ?String, span: MermaidSourceSpan): String {
        let number = notes.size;
        let id = "note${number}";
        let note = ClassNote(text, classId: className, id: Some(id), index: Some(number), sourceSpan: Some(span));
        notes.add(note);
        noteIndex[id] = note
        return id
    }
    func addNamespace(id: String, label: ?String, span: MermaidSourceSpan): String {
        let qualified = (if (namespaceStack.isEmpty()) {
            ""
        } else {
            namespaceStack[namespaceStack.size - 1] + "."
        }) + id
        namespaceStack.add(qualified)
        if (let Some(previous) <- namespaceIndex.get(qualified)) {
            previous.explicit = true
            if (let Some(value) <- label) {
                if (!value.isEmpty()) {
                    previous.label = value
                }
            };
            previous.sourceSpans.add(span);
            return qualified
        }
        let parts = qualified.split(".");
        var prefix = "";
        var parent: ?String = None
        for (i in 0..parts.size) {
            prefix += (if (i == 0) {
                ""
            } else {
                "."
            }) + parts[i]
            let leaf = i == parts.size - 1
            if (namespaceIndex.get(prefix).isNone()) {
                let labelText = if (leaf && label.isSome() && !label.getOrThrow().isEmpty()) {
                    label.getOrThrow()
                } else {
                    parts[i]
                }
                let node = ClassNamespace(prefix, label: labelText, parentId: parent, explicit: leaf)
                node.label = labelText
                namespaces.add(node);
                namespaceIndex[prefix] = node
            } else if (leaf) {
                namespaceIndex[prefix].explicit = true
            }
            if (let Some(parentId) <- parent) {
                if (!parentId.isEmpty()) {
                    let node = namespaceIndex[parentId];
                    var present = false;
                    for (child in node.childIds) {
                        if (child == prefix) {
                            present = true
                        }
                    };
                    if (!present) {
                        node.childIds.add(prefix)
                    };
                    if (namespaceIndex[prefix].parentId.isNone()) {
                        namespaceIndex[prefix].parentId = Some(parentId)
                    }
                }
            }
            parent = Some(prefix)
        };
        namespaceIndex[qualified].sourceSpans.add(span);
        return qualified
    }
    func namespaceMembers(id: String, classIds: Array<String>, noteIds: Array<String>, span: MermaidSourceSpan): Unit {
        if (let Some(node) <- namespaceIndex.get(id)) {
            for (raw in classIds) {
                let (name, _) = splitName(raw);
                if (let Some(item) <- classIndex.get(name)) {
                    item.namespaceId = Some(id)
                    var present = false;
                    for (old in node.classIds) {
                        if (old == name) {
                            present = true
                        }
                    };
                    if (!present) {
                        node.classIds.add(name)
                    }
                } else {
                    diagnostic("class.db.class-missing", "Namespace contains an absent class", span, true)
                }
            }
            for (name in noteIds) {
                if (let Some(item) <- noteIndex.get(name)) {
                    item.namespaceId = Some(id)
                    var present = false;
                    for (old in node.noteIds) {
                        if (old == name) {
                            present = true
                        }
                    };
                    if (!present) {
                        node.noteIds.add(name)
                    }
                } else {
                    diagnostic("class.db.note-missing", "Namespace contains an absent note", span, true)
                }
            }
        }
        if (!namespaceStack.isEmpty()) {
            namespaceStack.remove(at: namespaceStack.size - 1)
        }
    }
    func setCssClass(ids: String, className: String): Unit {
        for (raw in ids.split(",")) {
            let id = if (!raw.isEmpty() && raw[0] >= b'0' && raw[0] <= b'9') {
                "classId-" + raw
            } else {
                raw
            }
            if (let Some(node) <- findClass(id)) {
                node.cssClasses += " " + className
            }
        }
    }
    func styles(id: String, values: Array<String>): Unit {
        if (let Some(node) <- classIndex.get(id)) {
            for (value in values) {
                for (item in value.split(",")) {
                    node.styles.add(item)
                }
            }
        }
    }
    func defineStyle(ids: Array<String>, values: Array<String>, span: MermaidSourceSpan): Unit {
        for (id in ids) {
            let definition = if (let Some(previous) <- styleIndex.get(id)) {
                previous
            } else {
                let fresh = ClassStyleDefinition(id);
                styleDefinitions.add(fresh);
                styleIndex[id] = fresh
                fresh
            }
            definition.sourceSpans.add(span)
            for (value in values) {
                definition.styles.add(value);
                if (value.contains("color")) {
                    if (let Some(at) <- value.indexOf("fill")) {
                        definition.textStyles.add(value[..at] + "bgFill" + value[at + 4..])
                    } else {
                        definition.textStyles.add(value)
                    }
                }
            }
            for (node in classes) {
                if (node.cssClasses.contains(id)) {
                    for (value in values) {
                        for (item in value.split(",")) {
                            node.styles.add(item)
                        }
                    }
                }
            }
        }
    }
    func tooltip(ids: String, text: String): Unit {
        for (id in ids.split(",")) {
            if (let Some(node) <- findClass(id)) {
                node.tooltip = Some(sanitize(text))
            }
        }
    }
    func link(ids: String, value: String, target: ?String, span: MermaidSourceSpan): Unit {
        for (raw in ids.split(",")) {
            let id = if (!raw.isEmpty() && raw[0] >= b'0' && raw[0] <= b'9') {
                "classId-" + raw
            } else {
                raw
            }
            if (let Some(node) <- findClass(id)) {
                if (let Some(safe) <- mermaidSafeHref(value)) {
                    node.link = Some(safe)
                } else {
                    node.link = None
                    diagnostic("class.link.unsafe", "Unsafe Class link omitted from native static metadata", span, false)
                }
                node.linkTarget = Some(if ((context.config.securityLevel ?? "strict") == "sandbox") {
                    "_top"
                } else {
                    if (let Some(value) <- target) {
                        sanitize(value)
                    } else {
                        "_blank"
                    }
                })
            }
        };
        setCssClass(ids, "clickable")
    }
    func callback(ids: String, name: String, args: ?String, span: MermaidSourceSpan): Unit {
        for (id in ids.split(",")) {
            if (let Some(node) <- findClass(sanitize(id))) {
                let values = ArrayList<String>()
                if (let Some(raw) <- args) {
                    var first: Int64 = 0;
                    var remaining: Int64 = 0;
                    for (byte in raw.toArray()) {
                        if (byte == b'"') {
                            remaining++
                        }
                    };
                    for (at in 0..raw.size) {
                        if (raw[at] == b'"') {
                            remaining--
                        } else if (raw[at] == b',' && remaining % 2 == 0) {
                            values.add(raw[first..at]);
                            first = at + 1
                        }
                    };
                    values.add(raw[first..])
                }
                if (values.isEmpty()) {
                    let (className, _) = splitName(sanitize(id));
                    values.add(className)
                }
                for (i in 0..values.size) {
                    var value = classTrimJs(values[i]);
                    if (value.startsWith("\"") && value.endsWith("\"") && value.size >= 2) {
                        value = value[1..value.size - 1]
                    };
                    values[i] = value
                }
                node.callbacks.add(ClassCallback(name, values.toArray(), rawArguments: args, sourceSpan: Some(span)))
            }
            if (let Some(node) <- findClass(id)) {
                node.haveCallback = Some(true)
            }
        };
        setCssClass(ids, "clickable")
    }
    func addRelation(value: ClassRelation, span: MermaidSourceSpan): Unit {
        var first = value.source;
        var last = value.target;
        let a = value.dbStartMarker;
        let b = value.dbEndMarker
        if (a == "lollipop" && b == "none") {
            addClass(last, span);
            first = "interface${interfaces.size}"
            interfaces.add(ClassInterface(first, value.source, value.target, sourceSpan: Some(span)))
        } else if (b == "lollipop" && a == "none") {
            addClass(first, span);
            last = "interface${interfaces.size}"
            interfaces.add(ClassInterface(last, value.target, value.source, sourceSpan: Some(span)))
        } else {
            addClass(first, span);
            addClass(last, span)
        }
        let (source, _) = splitName(first);
        let (target, _) = splitName(last)
        relations.add(
            ClassRelation(source, target, value.token, value.relationType, title: value.title,
                startMarker: value.startMarker, endMarker: value.endMarker, dashed: value.dashed,
                startCardinality: sanitize(classTrimJs(value.startCardinality)),
                endCardinality: sanitize(classTrimJs(value.endCardinality)), sourceSpan: Some(span)))
    }
    func relationCell(source: String, target: String, typeCell: ClassGrammarCell, span: MermaidSourceSpan,
        start!: String = "none", end!: String = "none"): ClassGrammarCell {
        let dashed = typeCell.lineType == 1
        let value = ClassRelation(source, target, classRelationToken(typeCell.type1, typeCell.type2, dashed),
            classLegacyRelation(typeCell.type1, typeCell.type2, dashed), startMarker: classLegacyMarker(typeCell.type1),
            endMarker: classLegacyMarker(typeCell.type2), dashed: dashed, startCardinality: start, endCardinality: end,
            sourceSpan: Some(span))
        return ClassGrammarCell("", span, relation: Some(value))
    }
    func reduce(rule: Int64, c: Array<ClassGrammarCell>, span: MermaidSourceSpan): ClassGrammarCell {
        let text = if (c.isEmpty()) {
            ""
        } else {
            c[0].text
        }
        match (rule) {
            case 8 => return ClassGrammarCell(c[1].text, span)
            case 9 | 10 | 13 | 15 => return ClassGrammarCell(c[0].text, span)
            case 11 | 14 => return ClassGrammarCell(c[0].text + "." + c[2].text, span)
            case 12 | 16 => return ClassGrammarCell(c[0].text + c[1].text, span)
            case 17 | 18 => return ClassGrammarCell(c[0].text + "~" + c[1].text + "~", span)
            case 19 => addRelation(c[0].relation.getOrThrow(), span)
            case 20 =>
                let r = c[0].relation.getOrThrow()
                addRelation(
                    ClassRelation(r.source, r.target, r.token, r.relationType, title: Some(cleanupLabel(c[1].text)),
                        startMarker: r.startMarker, endMarker: r.endMarker, dashed: r.dashed,
                        startCardinality: r.startCardinality, endCardinality: r.endCardinality, sourceSpan: Some(span)),
                    span)
            case 31 => metadata = MermaidMetadata(accTitle: Some(sanitize(classTrimJs(c[1].text))),
                accTitleSpan: Some(span), accDescription: metadata.accDescription,
                accDescriptionSpan: metadata.accDescriptionSpan)
            case 32 | 33 => metadata = MermaidMetadata(accTitle: metadata.accTitle, accTitleSpan: metadata.accTitleSpan,
                accDescription: Some(mermaidBodyAccDescription(sanitize(classTrimJs(c[c.size - 1].text)))),
                accDescriptionSpan: Some(span))
            case 34 => namespaceMembers(c[0].text, c[2].classIds, c[2].noteIds, span)
            case 35 => namespaceMembers(c[0].text, c[3].classIds, c[3].noteIds, span)
            case 36 => return ClassGrammarCell(addNamespace(c[1].text, None<String>, span), span)
            case 37 => return ClassGrammarCell(addNamespace(c[1].text, Some(c[2].text), span), span)
            case 38 | 39 => return ClassGrammarCell("", span, classIds: [c[0].text])
            case 40 => return ClassGrammarCell("", span, classIds: classPrepend(c[0].text, c[2].classIds),
                noteIds: c[2].noteIds)
            case 41 | 42 => return ClassGrammarCell("", span, noteIds: [c[0].text])
            case 43 => return ClassGrammarCell("", span, classIds: c[2].classIds,
                noteIds: classPrepend(c[0].text, c[2].noteIds))
            case 44 | 45 => return ClassGrammarCell("", span)
            case 46 => return ClassGrammarCell("", span, classIds: c[2].classIds, noteIds: c[2].noteIds)
            case 48 => setCssClass(c[0].text, c[2].text)
            case 49 => addMembers(c[0].text, c[2].strings, c[2].memberSpans, span)
            case 51 =>
                setCssClass(c[0].text, c[2].text);
                addMembers(c[0].text, c[4].strings, c[4].memberSpans, span)
            case 52 => addAnnotation(c[0].text, c[2].text, span)
            case 53 =>
                addAnnotation(c[0].text, c[2].text, span);
                if (!failed) {
                    addMembers(c[0].text, c[5].strings, c[5].memberSpans, span)
                }
            case 54 => addAnnotation(c[0].text, c[2].text, span)
            case 55 =>
                addClass(c[1].text, span);
                return ClassGrammarCell(c[1].text, span)
            case 56 =>
                addClass(c[1].text, span);
                setLabel(c[1].text, c[2].text, span);
                return ClassGrammarCell(c[1].text, span)
            case 60 => addAnnotation(c[3].text, c[1].text, span)
            case 61 => return ClassGrammarCell(text, span, strings: [text], memberSpans: [c[0].span])
            case 74 => return ClassGrammarCell(text, span, strings: [text])
            case 62 => return ClassGrammarCell(c[1].text, span, strings: classAppend(c[1].strings, c[0].text),
                memberSpans: Array<MermaidSourceSpan>(c[1].memberSpans.size + 1, {
                    i => if (i < c[1].memberSpans.size) {
                        c[1].memberSpans[i]
                    } else {
                        c[0].span
                    }
                }))
            case 64 => addMember(c[0].text, cleanupLabel(c[1].text), span)
            case 67 => return relationCell(c[0].text, c[2].text, c[1], span)
            case 68 => return relationCell(c[0].text, c[3].text, c[2], span, start: c[1].text)
            case 69 => return relationCell(c[0].text, c[3].text, c[1], span, end: c[2].text)
            case 70 => return relationCell(c[0].text, c[4].text, c[2], span, start: c[1].text, end: c[3].text)
            case 71 => return ClassGrammarCell(addNote(c[2].text, Some(c[1].text), span), span)
            case 72 => return ClassGrammarCell(addNote(c[1].text, None<String>, span), span)
            case 73 => defineStyle(c[1].strings, c[2].strings, span)
            case 75 => return ClassGrammarCell(text, span, strings: classAppend(c[0].strings, c[2].text))
            case 76 => direction = "TB"
            case 77 => direction = "BT"
            case 78 => direction = "RL"
            case 79 => direction = "LR"
            case 80 => return ClassGrammarCell("", span, type1: c[0].type1, type2: c[2].type1, lineType: c[1].lineType)
            case 81 => return ClassGrammarCell("", span, type2: c[1].type1, lineType: c[0].lineType)
            case 82 => return ClassGrammarCell("", span, type1: c[0].type1, lineType: c[1].lineType)
            case 83 => return ClassGrammarCell("", span, lineType: c[0].lineType)
            case 84 => return ClassGrammarCell(text, span, type1: "aggregation")
            case 85 => return ClassGrammarCell(text, span, type1: "extension")
            case 86 => return ClassGrammarCell(text, span, type1: "composition")
            case 87 => return ClassGrammarCell(text, span, type1: "dependency")
            case 88 => return ClassGrammarCell(text, span, type1: "lollipop")
            case 89 => return ClassGrammarCell(text, span, lineType: 0)
            case 90 => return ClassGrammarCell(text, span, lineType: 1)
            case 91 | 97 => callback(c[1].text, c[2].text, None<String>, span)
            case 92 | 98 =>
                callback(c[1].text, c[2].text, None<String>, span);
                tooltip(c[1].text, c[3].text)
            case 93 => link(c[1].text, c[2].text, None<String>, span)
            case 94 => link(c[1].text, c[2].text, Some(c[3].text), span)
            case 95 =>
                link(c[1].text, c[2].text, None<String>, span);
                tooltip(c[1].text, c[3].text)
            case 96 =>
                link(c[1].text, c[2].text, Some(c[4].text), span);
                tooltip(c[1].text, c[3].text)
            case 99 => callback(c[1].text, c[2].text, Some(c[3].text), span)
            case 100 =>
                callback(c[1].text, c[2].text, Some(c[3].text), span);
                tooltip(c[1].text, c[4].text)
            case 101 => link(c[1].text, c[3].text, None<String>, span)
            case 102 => link(c[1].text, c[3].text, Some(c[4].text), span)
            case 103 =>
                link(c[1].text, c[3].text, None<String>, span);
                tooltip(c[1].text, c[4].text)
            case 104 =>
                link(c[1].text, c[3].text, Some(c[5].text), span);
                tooltip(c[1].text, c[4].text)
            case 105 => styles(c[1].text, c[2].strings)
            case 106 => setCssClass(c[1].text, c[2].text)
            case 107 => return ClassGrammarCell(text, span, strings: [text])
            case 108 => return ClassGrammarCell(text, span, strings: classAppend(c[0].strings, c[2].text))
            case 110 => return ClassGrammarCell(c[0].text + c[1].text, span)
            case _ => ()
        }
        return if (c.isEmpty()) {
            ClassGrammarCell("", span)
        } else {
            ClassGrammarCell(text, span, strings: c[0].strings, memberSpans: c[0].memberSpans, classIds: c[0].classIds,
                noteIds: c[0].noteIds, relation: c[0].relation, type1: c[0].type1, type2: c[0].type2,
                lineType: c[0].lineType)
        }
    }
    func finish(bodyParsed!: Bool = true): ClassParseResult {
        let resolved = context.withMetadata(metadata)
        let diagram = ClassDiagram(context.original, title: resolved.metadata.title, classes: classes,
            relations: relations, namespaces: namespaces, notes: notes, direction: direction, interfaces: interfaces,
            styleDefinitions: styleDefinitions)
        return ClassParseResult(diagram, context: Some(resolved.withEdgeCount(diagram.edgeCount)),
            bodyDiagnostics: diagnostics.toArray(), bodyParsed: bodyParsed)
    }
}
