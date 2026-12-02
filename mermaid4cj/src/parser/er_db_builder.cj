package mermaid4cj.parser

import std.collection.{ArrayList, HashMap, HashSet}
import mermaid4cj.core.{ErAttribute, ErCardinality, ErClassAssignment, ErDiagram, ErDirection, ErEntity, ErParseResult,
    ErRelationship, ErStyleDeclaration, ErStyleDefinition, ErStyleTarget, ErSubgraph, MermaidDiagnostic,
    MermaidDiagnosticSeverity, MermaidMetadata, MermaidSourceContext, MermaidSourceSpan}
import mermaid4cj.core.mermaidNormalizeHtmlFragment

private func erStrings(value: String): ArrayList<String> {
    let out = ArrayList<String>();
    out.add(value);
    return out
}

private func erDocument(c: ErGrammarCell): ArrayList<ErDocumentMember> {
    if (let Some(document) <- c.document) {
        return document
    }
    let values = ArrayList<ErDocumentMember>()
    if (let Some(direction) <- c.direction) {
        values.add(ErDocumentMember.LocalDirection(direction))
    } else {
        values.add(ErDocumentMember.Name(c.text))
    }
    return values
}

internal class ErDbBuilder {
    let context: MermaidSourceContext
    let entities = ArrayList<ErEntity>()
    let relationships = ArrayList<ErRelationship>()
    let groups = ArrayList<ErSubgraph>()
    let classes = ArrayList<ErStyleDefinition>()
    let styleDeclarations = ArrayList<ErStyleDeclaration>()
    let classAssignments = ArrayList<ErClassAssignment>()
    let entityIndex = HashMap<String, ErEntity>()
    let groupIndex = HashMap<String, ErSubgraph>()
    let classIndex = HashMap<String, ErStyleDefinition>()
    let diagnostics = ArrayList<MermaidDiagnostic>()
    var metadata = MermaidMetadata()
    var direction = ErDirection.TB
    var directionDeclared = false
    var depth: Int64 = 0
    var groupDeclaration: Int64 = 0
    var declarationOrder: Int64 = 0
    var failed = false
    ErDbBuilder(context: MermaidSourceContext) {
        this.context = context
    }
    func diagnostic(code: String, message: String, span: MermaidSourceSpan, error: Bool): Unit {
        diagnostics.add(MermaidDiagnostic(code, message, span, if (error) {
            MermaidDiagnosticSeverity.Error
        } else {
            MermaidDiagnosticSeverity.Warning
        }))
        if (error) {
            failed = true
        }
    }
    func entity(name: String, span: MermaidSourceSpan, alias!: String = "", aliasSpan!: ?MermaidSourceSpan = None): ErEntity {
        if (let Some(current) <- entityIndex.get(name)) {
            if (current.alias.isEmpty() && !alias.isEmpty()) {
                current.alias = alias
                current.aliasSpan = aliasSpan
            }
            return current
        }
        let added = ErEntity(name, label: alias, dbId: Some("entity-" + name + "-" + entities.size.toString()),
            sourceSpan: Some(span), aliasSpan: aliasSpan)
        entities.add(added);
        entityIndex[name] = added
        return added
    }
    func addAttributes(name: String, span: MermaidSourceSpan, values: ArrayList<ErAttribute>): Unit {
        let target = entity(name, span);
        var index = values.size
        while (index > 0) {
            index--;
            target.attributes.add(values[index])
        }
    }
    func relationship(a: ErGrammarCell, b: ErGrammarCell, role: ErGrammarCell, spec: ErGrammarCell,
        span: MermaidSourceSpan): Unit {
        let limit = context.config.maxEdges ?? 500
        if (relationships.size >= limit) {
            diagnostic("source.max-edges", "Graph exceeds host maximum of " + limit.toString() + " edges", span, true);
            return
        }
        let first = entity(a.text, a.span);
        let last = entity(b.text, b.span)
        let source = if (groupIndex.contains(a.text)) {
            a.text
        } else {
            first.dbId
        }
        let target = if (groupIndex.contains(b.text)) {
            b.text
        } else {
            last.dbId
        }
        let facts = spec.spec.getOrThrow()
        relationships.add(
            ErRelationship(a.text, b.text, role.text, facts.cardB, facts.cardA, facts.identifying,
                context.original[spec.span.startByte..spec.span.endByte], sourceDbId: Some(source),
                targetDbId: Some(target), sourceSpan: Some(a.span), targetSpan: Some(b.span), labelSpan: Some(role.span),
                specificationSpan: Some(spec.span), statementSpan: Some(span)))
    }
    func setClass(ids: ArrayList<String>, names: ArrayList<String>, span: MermaidSourceSpan): Unit {
        for (id in ids) {
            if (let Some(node) <- entityIndex.get(id)) {
                for (name in names) {
                    node.cssClasses += " " + name
                }
            }
            if (let Some(group) <- groupIndex.get(id)) {
                for (name in names) {
                    group.classes.add(name)
                }
            }
        }
        classAssignments.add(ErClassAssignment(ids.toArray(), names.toArray(), span, declarationOrder));
        declarationOrder++
    }
    func addCssStyles(ids: ArrayList<String>, styles: ArrayList<String>, span: MermaidSourceSpan): Unit {
        for (id in ids) {
            if (let Some(node) <- entityIndex.get(id)) {
                for (style in styles) {
                    node.cssStyles.add(style)
                }
            }
            if (let Some(group) <- groupIndex.get(id)) {
                for (style in styles) {
                    group.cssStyles.add(style)
                }
            }
        }
        styleDeclarations.add(
            ErStyleDeclaration(ErStyleTarget.EntityOrGroup, ids.toArray(), styles.toArray(), span, declarationOrder));
        declarationOrder++
    }
    func addClass(ids: ArrayList<String>, styles: ArrayList<String>, span: MermaidSourceSpan): Unit {
        for (id in ids) {
            let definition = if (let Some(value) <- classIndex.get(id)) {
                value
            } else {
                let value = ErStyleDefinition(id, sourceSpan: Some(span));
                classes.add(value);
                classIndex[id] = value
                value
            }
            for (style in styles) {
                if (style.contains("color")) {
                    let text = if (let Some(at) <- style.indexOf("fill")) {
                        style[0..at] + "bgFill" + style[at + 4..]
                    } else {
                        style
                    }
                    definition.textStyles.add(text)
                }
                definition.styles.add(style)
            }
        }
        styleDeclarations.add(
            ErStyleDeclaration(ErStyleTarget.ClassDefinition, ids.toArray(), styles.toArray(), span, declarationOrder));
        declarationOrder++
    }
    func addSubgraph(header: ErGrammarGroupHeader, members: ArrayList<ErDocumentMember>, span: MermaidSourceSpan): String {
        let seen = HashSet<String>();
        let previous = HashSet<String>();
        let values = ArrayList<String>();
        var local: ?ErDirection = None
        for (group in groups) {
            for (id in group.members) {
                previous.add(id)
            }
        }
        for (member in members) {
            match (member) {
                case ErDocumentMember.LocalDirection(value) => local = Some(value)
                case ErDocumentMember.Name(id) =>
                    let trimmed = erTrimJs(id);
                    if (!trimmed.isEmpty() && !seen.contains(trimmed)) {
                        seen.add(trimmed);
                        if (!previous.contains(id)) {
                            values.add(id)
                        }
                    }
            }
        }
        let html = context.config.htmlLabels ?? context.config.flowchart.htmlLabels ?? true
        let security = context.config.securityLevel ?? "strict"
        let target = html && (security == "strict" || security == "antiscript" || security == "sandbox")
        let title = erTrimJs(mermaidNormalizeHtmlFragment(header.title, preserveLinkTarget: target))
        let group = ErSubgraph(erTrimJs(header.id), title, members: values, direction: local, sourceSpan: Some(span),
            titleSpan: Some(header.titleSpan), declarationIndex: header.declarationIndex)
        groups.add(group);
        groupIndex[group.id] = group
        return group.id
    }
    func cleanQuoted(cell: ErGrammarCell): ErGrammarCell {
        let span = cell.span
        let raw = context.original[span.startByte..span.endByte]
        let inner = if (raw.size >= 2 && raw.startsWith("\"") && raw.endsWith("\"")) {
            MermaidSourceSpan(span.startByte + 1, span.endByte - 1)
        } else {
            span
        }
        return ErGrammarCell(cell.text.replace("\"", ""), inner, syntaxSpan: Some(cell.syntaxSpan))
    }
    func namesCell(names: ArrayList<String>, span: MermaidSourceSpan): ErGrammarCell {
        let document = ArrayList<ErDocumentMember>();
        for (name in names) {
            document.add(ErDocumentMember.Name(name))
        }
        return ErGrammarCell("", span, document: Some(document))
    }
    func reduce(rule: Int64, c: Array<ErGrammarCell>, span: MermaidSourceSpan): ErGrammarCell {
        let empty = ErGrammarCell("", span)
        match (rule) {
            case 1 => return if (c.isEmpty()) {
                empty
            } else {
                c[0]
            }
            case 2 => return ErGrammarCell("", span, document: Some(ArrayList<ErDocumentMember>()))
            case 3 =>
                let doc = c[0].document.getOrThrow();
                for (member in erDocument(c[1])) {
                    doc.add(member)
                };
                return ErGrammarCell("", span, document: Some(doc))
            case 4 => return c[0]
            case 5 | 6 => return ErGrammarCell("", span, document: Some(ArrayList<ErDocumentMember>()))
            case 7 =>
                entity(c[0].text, c[0].span);
                entity(c[2].text, c[2].span);
                relationship(c[0], c[2], c[4], c[1], span);
                return namesCell(erPair(c[0].text, c[2].text), span)
            case 8 =>
                entity(c[0].text, c[0].span);
                entity(c[4].text, c[4].span);
                relationship(c[0], c[4], c[8], c[3], span);
                setClass(erStrings(c[0].text), c[2].strings.getOrThrow(), span);
                setClass(erStrings(c[4].text), c[6].strings.getOrThrow(), span);
                return namesCell(erPair(c[0].text, c[4].text), span)
            case 9 =>
                entity(c[0].text, c[0].span);
                entity(c[4].text, c[4].span);
                relationship(c[0], c[4], c[6], c[3], span);
                setClass(erStrings(c[0].text), c[2].strings.getOrThrow(), span);
                return namesCell(erPair(c[0].text, c[4].text), span)
            case 10 =>
                entity(c[0].text, c[0].span);
                entity(c[2].text, c[2].span);
                relationship(c[0], c[2], c[6], c[1], span);
                setClass(erStrings(c[2].text), c[4].strings.getOrThrow(), span);
                return namesCell(erPair(c[0].text, c[2].text), span)
            case 11 | 12 =>
                entity(c[0].text, c[0].span);
                addAttributes(c[0].text, c[0].span, c[if (rule == 11) {
                        2
                    } else {
                        4
                    }].attributes.getOrThrow());
                if (rule == 12) {
                    setClass(erStrings(c[0].text), c[2].strings.getOrThrow(), span)
                };
                return namesCell(erStrings(c[0].text), span)
            case 13 | 14 | 15 | 16 =>
                entity(c[0].text, c[0].span);
                if (rule == 14 || rule == 16) {
                    setClass(erStrings(c[0].text), c[2].strings.getOrThrow(), span)
                };
                return namesCell(erStrings(c[0].text), span)
            case 17 | 18 | 19 | 20 | 21 | 22 =>
                entity(c[0].text, c[0].span, alias: c[2].text, aliasSpan: Some(c[2].span))
                if (rule == 17 || rule == 18) {
                    addAttributes(c[0].text, c[0].span, c[if (rule == 17) {
                            5
                        } else {
                            7
                        }].attributes.getOrThrow())
                }
                if (rule == 18 || rule == 20 || rule == 22) {
                    setClass(erStrings(c[0].text), c[5].strings.getOrThrow(), span)
                }
                return if (rule == 21 || rule == 22) {
                    c[0]
                } else {
                    namesCell(erStrings(c[0].text), span)
                }
            case 23 | 24 =>
                let value = erTrimJs(c[c.size - 1].text);
                metadata = MermaidMetadata(accTitle: Some(value), accTitleSpan: Some(span),
                    accDescription: metadata.accDescription, accDescriptionSpan: metadata.accDescriptionSpan)
                return ErGrammarCell(value, span)
            case 25 | 26 =>
                let value = mermaidBodyAccDescription(erTrimJs(c[c.size - 1].text));
                metadata = MermaidMetadata(accTitle: metadata.accTitle, accTitleSpan: metadata.accTitleSpan,
                    accDescription: Some(value), accDescriptionSpan: Some(span))
                return ErGrammarCell(value, span)
            case 27 =>
                if (depth == 0) {
                    direction = c[0].direction.getOrThrow()
                    directionDeclared = true
                    return ErGrammarCell("", span, document: Some(ArrayList<ErDocumentMember>()))
                };
                return c[0]
            case 28 | 29 | 30 => return c[0]
            case 31 =>
                depth = max(0, depth - 1)
                let id = addSubgraph(c[0].group.getOrThrow(), c[1].document.getOrThrow(), span);
                return ErGrammarCell(id, span)
            case 32 | 33 =>
                depth++;
                let header = ErGrammarGroupHeader(c[1].text, c[if (rule == 32) {
                        1
                    } else {
                        3
                    }].text, c[1].span, c[if (rule == 32) {
                        1
                    } else {
                        3
                    }].span, groupDeclaration);
                groupDeclaration++;
                return ErGrammarCell("", span, group: Some(header))
            case 34 => return c[0]
            case 35 => return ErGrammarCell(c[0].text + " " + c[1].text, span)
            case 36 => return ErGrammarCell("", span, direction: Some(ErDirection.TB))
            case 37 => return ErGrammarCell("", span, direction: Some(ErDirection.BT))
            case 38 => return ErGrammarCell("", span, direction: Some(ErDirection.RL))
            case 39 => return ErGrammarCell("", span, direction: Some(ErDirection.LR))
            case 40 =>
                addClass(c[1].strings.getOrThrow(), c[2].strings.getOrThrow(), span);
                return c[0]
            case 41 | 42 => return ErGrammarCell("", span, strings: Some(erStrings(c[0].text)))
            case 43 | 44 =>
                let values = c[0].strings.getOrThrow();
                values.add(c[2].text);
                return ErGrammarCell("", span, strings: Some(values))
            case 45 =>
                setClass(c[1].strings.getOrThrow(), c[2].strings.getOrThrow(), span);
                return c[0]
            case 46 =>
                addCssStyles(c[1].strings.getOrThrow(), c[2].strings.getOrThrow(), span);
                return c[0]
            case 47 => return ErGrammarCell("", span, strings: Some(erStrings(c[0].text)))
            case 48 =>
                let values = c[0].strings.getOrThrow();
                values.add(c[2].text);
                return ErGrammarCell("", span, strings: Some(values))
            case 49 | 51 | 52 | 53 | 54 | 55 | 56 | 57 => return c[0]
            case 50 => return ErGrammarCell(c[0].text + c[1].text, span)
            case 58 | 84 | 85 => return cleanQuoted(c[0])
            case 59 | 60 | 61 | 62 | 69 | 71 | 74 | 86 => return c[0]
            case 63 =>
                let values = ArrayList<ErAttribute>();
                values.add(c[0].attribute.getOrThrow());
                return ErGrammarCell("", span, attributes: Some(values))
            case 64 =>
                let values = c[1].attributes.getOrThrow();
                values.add(c[0].attribute.getOrThrow());
                return ErGrammarCell("", span, attributes: Some(values))
            case 65 | 66 | 67 | 68 =>
                let keys = if (rule == 66 || rule == 68) {
                    c[2].strings
                } else {
                    None<ArrayList<String>>
                };
                let comment = if (rule == 67 || rule == 68) {
                    c[c.size - 1].text
                } else {
                    ""
                };
                let commentSpan = if (rule == 67 || rule == 68) {
                    Some(c[c.size - 1].span)
                } else {
                    None<MermaidSourceSpan>
                };
                let value = ErAttribute(c[0].text, c[1].text, keys: keys, comment: comment, sourceSpan: Some(span),
                    typeSpan: Some(c[0].span), nameSpan: Some(c[1].span), commentSpan: commentSpan);
                return ErGrammarCell("", span, attribute: Some(value))
            case 70 => return ErGrammarCell(c[0].text + c[1].text, span)
            case 72 => return ErGrammarCell("", span, strings: Some(erStrings(c[0].text)))
            case 73 =>
                let keys = c[0].strings.getOrThrow();
                keys.add(c[2].text);
                return ErGrammarCell("", span, strings: Some(keys))
            case 75 => return cleanQuoted(c[0])
            case 76 => return ErGrammarCell("", span,
                spec: Some(
                    ErGrammarRelSpec(c[2].cardinality.getOrThrow(), c[0].cardinality.getOrThrow(),
                        c[1].identifying.getOrThrow())))
            case 77 => return ErGrammarCell("", span, cardinality: Some(ErCardinality.ZeroOrOne))
            case 78 => return ErGrammarCell("", span, cardinality: Some(ErCardinality.ZeroOrMore))
            case 79 => return ErGrammarCell("", span, cardinality: Some(ErCardinality.OneOrMore))
            case 80 => return ErGrammarCell("", span, cardinality: Some(ErCardinality.ExactlyOne))
            case 81 => return ErGrammarCell("", span, cardinality: Some(ErCardinality.MdParent))
            case 82 => return ErGrammarCell("", span, identifying: Some(false))
            case 83 => return ErGrammarCell("", span, identifying: Some(true))
            case _ => throw IllegalStateException("Untranslated fixed ER action: " + rule.toString())
        }
    }
    func finish(bodyParsed!: Bool = true): ErParseResult {
        let prepared = context.withMetadata(metadata).withEdgeCount(relationships.size)
        return ErParseResult(
            ErDiagram(context.body, title: prepared.metadata.title, direction: direction, entities: entities,
                relationships: relationships, subgraphs: groups, classes: classes, styleDeclarations: styleDeclarations,
                classAssignments: classAssignments, directionDeclared: directionDeclared), context: Some(prepared),
            bodyDiagnostics: diagnostics.toArray(),
            bodyParsed: bodyParsed)
    }
}

private func erPair(a: String, b: String): ArrayList<String> {
    let out = ArrayList<String>();
    out.add(a);
    out.add(b);
    return out
}
