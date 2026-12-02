package mermaid4cj.core

import std.collection.ArrayList

// Whole declaration origins are attached only after comparing complete current
// canonical arrays against the guarded source facts. Values always come from
// current containers; this never replays source history into semantic state.
private func stateRenderTrim(text: String): String {
    let runes = text.toRuneArray();
    var first: Int64 = 0;
    var last = runes.size
    while (first < last && mermaidStyledSpace(runes[first].toString())) {
        first++
    }
    while (last > first && mermaidStyledSpace(runes[last - 1].toString())) {
        last--
    }
    return String(runes[first..last])
}

private func stateRenderSame(values: Array<String>, facts: ArrayList<(String, ?MermaidSourceSpan)>): Bool {
    if (values.size != facts.size) {
        return false
    }
    for (i in 0..values.size) {
        if (values[i] != facts[i][0]) {
            return false
        }
    }
    return true
}

private func stateRenderUnknown(values: Array<String>): Array<(String, ?MermaidSourceSpan)> {
    return Array<(String, ?MermaidSourceSpan)>(values.size, {i => (values[i], None<MermaidSourceSpan>)})
}

private func stateRenderClassInputs(diagram: StateDiagram, definition: StateStyleDefinition): (Array<(String, ?MermaidSourceSpan)>,
    Array<(String, ?MermaidSourceSpan)>) {
    let styles = definition.styles.toArray();
    let text = definition.textStyles.toArray()
    if (definition.sourceSpan.isNone()) {
        return (stateRenderUnknown(styles), stateRenderUnknown(text))
    }
    let expected = ArrayList<(String, ?MermaidSourceSpan)>();
    let expectedText = ArrayList<(String, ?MermaidSourceSpan)>()
    for (declaration in diagram.styleDeclarations) {
        let classTarget = match (declaration.target) {
            case StateStyleTarget.ClassDefinition => true;
            case _ => false
        }
        if (classTarget && declaration.scope.index == 0 && String.join(declaration.ids, delimiter: ",") == definition.id) {
            for (raw in declaration.declarations) {
                var fixed = raw
                // Fixed rootExtract classDef normalization, not CSS cascade.
                if (let Some(at) <- fixed.indexOf(";")) {
                    fixed = fixed[0..at] + fixed[at + 1..]
                }
                fixed = stateRenderTrim(fixed)
                expected.add((fixed, declaration.sourceSpan))
                if (raw.contains("color")) {
                    var value = fixed
                    if (let Some(at) <- value.indexOf("fill")) {
                        value = value[0..at] + "bgFill" + value[at + 4..]
                    }
                    if (let Some(at) <- value.indexOf("color")) {
                        value = value[0..at] + "fill" + value[at + 5..]
                    }
                    expectedText.add((value, declaration.sourceSpan))
                }
            }
        }
    }
    if (!stateRenderSame(styles, expected) || !stateRenderSame(text, expectedText)) {
        return (stateRenderUnknown(styles), stateRenderUnknown(text))
    }
    return (expected.toArray(), expectedText.toArray())
}

private func stateRenderNodeInputs(diagram: StateDiagram, node: StateDataNode): Array<(String, ?MermaidSourceSpan)> {
    if (let Some(source) <- node.sourceNode) {
        if (match (source.identityKind) {
            case StateIdentityKind.Author => true;
            case _ => false
        }) {
            var latest: ?StateStyleDeclaration = None<StateStyleDeclaration>
            for (declaration in diagram.styleDeclarations) {
                let nodeTarget = match (declaration.target) {
                    case StateStyleTarget.Node => true;
                    case _ => false
                }
                if (nodeTarget && declaration.scope.index == 0) {
                    for (id in declaration.ids) {
                        if (stateRenderTrim(id) == source.id) {
                            latest = declaration
                            break
                        }
                    }
                }
            }
            if (let Some(declaration) <- latest) {
                let expected = ArrayList<(String, ?MermaidSourceSpan)>()
                for (raw in declaration.declarations) {
                    expected.add((stateRenderTrim(raw.replace(";", "")), declaration.sourceSpan))
                }
                if (stateRenderSame(node.cssStyles, expected)) {
                    return expected.toArray()
                }
            }
        }
    }
    return stateRenderUnknown(node.cssStyles)
}

private func stateRenderIsLabelProperty(name: String): Bool {
    return ["color", "font-size", "font-family", "font-weight", "font-style", "text-decoration", "text-align",
        "text-transform", "line-height", "letter-spacing", "word-spacing", "text-shadow", "text-overflow", "white-space",
        "word-wrap", "word-break", "overflow-wrap", "hyphens"].contains(name)
}

protected class StateRenderStyleInput {
    protected let group: MermaidSvgPaintWork
    protected let shape: MermaidSvgPaintWork
    protected let text: MermaidSvgPaintWork
    protected let groupRaw: String
    protected let shapeRaw: String
    protected let labelRaw: String
    protected let labelInline: Array<(String, ?MermaidSourceSpan)>
    internal StateRenderStyleInput(groups: Array<MermaidCssDeclaration>, shapes: Array<MermaidCssDeclaration>,
        labels: Array<MermaidCssDeclaration>) {
        group = MermaidSvgPaintWork(groups)
        shape = MermaidSvgPaintWork(shapes)
        text = MermaidSvgPaintWork(labels)
        let groupText = StringBuilder();
        let shapeText = StringBuilder();
        let labelText = StringBuilder()
        for (d in groups) {
            groupText.append(d.name + ":" + d.value + ";")
        }
        for (d in shapes) {
            shapeText.append(d.name + ":" + d.value + ";")
        }
        let origins = ArrayList<(String, ?MermaidSourceSpan)>()
        for (d in labels) {
            let value = d.name + ":" + d.value + ";";
            labelText.append(value);
            origins.add((value, d.originalSpan))
        }
        groupRaw = groupText.toString()
        shapeRaw = shapeText.toString()
        labelRaw = labelText.toString()
        labelInline = origins.toArray()
    }
}

protected func stateRenderStyleInputs(diagram: StateDiagram, node: StateDataNode): StateRenderStyleInput {
    let ordinary = ArrayList<(String, ?MermaidSourceSpan)>();
    let text = ArrayList<(String, ?MermaidSourceSpan)>()
    for (definition in diagram.classes) {
        if (definition.isDefault) {
            let input = stateRenderClassInputs(diagram, definition)
            for (value in input[0]) {
                ordinary.add(value)
            };
            for (value in input[1]) {
                text.add(value)
            }
        }
    }
    let compiled = ArrayList<(String, ?MermaidSourceSpan)>()
    // This is the same live DB class-token view used by StateDataView.compile;
    // compare the full compiled vector before retaining any source positions.
    for (name in node.cssClasses.split(" ")) {
        for (definition in diagram.classes) {
            if (definition.id == name) {
                let input = stateRenderClassInputs(diagram, definition)
                for (value in input[0]) {
                    compiled.add(value)
                };
                for (value in input[1]) {
                    text.add(value)
                }
                break
            }
        }
    }
    if (stateRenderSame(node.cssCompiledStyles, compiled)) {
        for (value in compiled) {
            ordinary.add(value)
        }
    } else {
        for (value in stateRenderUnknown(node.cssCompiledStyles)) {
            ordinary.add(value)
        }
    }
    for (value in stateRenderNodeInputs(diagram, node)) {
        ordinary.add(value)
    }
    if (let Some(source) <- node.sourceNode) {
        if (let Some(facts) <- source.facts) {
            // These author-mutable extra text styles have no original declaration
            // ownership in the current model, so keep them honestly unpositioned.
            for (value in facts.textStyles) {
                text.add((value, None<MermaidSourceSpan>))
            }
        }
    }
    let groups = ArrayList<MermaidCssDeclaration>();
    let shapes = ArrayList<MermaidCssDeclaration>();
    let labels = ArrayList<MermaidCssDeclaration>()
    for (d in mermaidStyleDeclaredInline(ordinary.toArray())) {
        let fixed = MermaidCssDeclaration(d.scope, d.name, d.valueWithoutPriority + " !important",
            startByte: d.startByte, endByte: d.endByte, originalSpan: d.originalSpan, originalSpanKnown: true)
        if (d.name.startsWith("--")) {
            groups.add(fixed)
        } else if (stateRenderIsLabelProperty(d.name)) {
            labels.add(fixed)
        } else {
            shapes.add(fixed)
        }
    }
    for (d in mermaidStyleDeclaredInline(text.toArray())) {
        labels.add(
            MermaidCssDeclaration(d.scope, d.name, d.valueWithoutPriority + " !important", startByte: d.startByte,
                endByte: d.endByte, originalSpan: d.originalSpan, originalSpanKnown: true))
    }
    return StateRenderStyleInput(groups.toArray(), shapes.toArray(), labels.toArray())
}

protected func stateRenderWhitespace(text: String): Bool {
    return mermaidStyledSpace(text)
}

protected func stateSvgAuthoredDeclarations(raw: String): Array<(String, String)> {
    let declarations = mermaidStyleInlineDeclarations(raw)
    return Array<(String, String)>(declarations.size, {i =>
        (declarations[i].name, declarations[i].valueWithoutPriority)
    })
}

// Shared the renderer typography supplies the root facts; this family overlays its
// accepted explicit legacy size using the same actual declaration provenance.
protected func stateRenderRootPresentation(options: MermaidRenderOptions): MermaidTextPresentation {
    let common = mermaidTextPresentation(options, DiagramKind.State, MermaidTextRole.Node, options.tokens)
    let root = common.rootProperties;
    let origins = common.rootDeclarationFacts
    if (options.isConfigExplicit("state.fontSize")) {
        if (let Some(size) <- options.config.state.fontSize) {
            if (mermaidFinite(size) && size >= 0.0) {
                root["font-size"] = mermaidJsNumberString(size) + "px"
                if (let Some(origin) <- options.configDeclaration("state.fontSize")) {
                    origins["font-size"] = [origin]
                } else {
                    origins.remove("font-size")
                }
            }
        }
    }
    return MermaidTextPresentation(root, common.properties, origins, common.declarationFacts)
}
