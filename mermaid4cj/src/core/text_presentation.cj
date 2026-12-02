package mermaid4cj.core

import std.collection.HashMap
import std.math.floor
import std.deriving.*

// Physical producer text targets, not family semantic nodes or a layout model.
@Derive[Equatable]
protected enum MermaidTextRole {
    Node
    | Edge
    | RootNode
    | MindmapSection(Int64)
    | Heading
    | Actor
    | Message
    | Note
    | Axis
    | Task
    | Section
    | PieSlice
    | PieLegend
    | Title
}

// Ephemeral specified properties for the real root -> text cascade. A computed
// identity exists only after the shared StyleResolver has validated these values.
protected class MermaidTextPresentation {
    private let rootValues: HashMap<String, String>
    private let textValues: HashMap<String, String>
    private let rootOrigins: HashMap<String, Array<MermaidConfigDeclaration>>
    private let textOrigins: HashMap<String, Array<MermaidConfigDeclaration>>
    protected init(root: HashMap<String, String>, text: HashMap<String, String>,
        rootDeclarations: HashMap<String, Array<MermaidConfigDeclaration>>,
        textDeclarations: HashMap<String, Array<MermaidConfigDeclaration>>) {
        rootValues = root.clone()
        textValues = text.clone()
        rootOrigins = rootDeclarations.clone()
        textOrigins = textDeclarations.clone()
    }
    protected prop rootProperties: HashMap<String, String> {
        get() {
            return rootValues.clone()
        }
    }
    protected prop properties: HashMap<String, String> {
        get() {
            return textValues.clone()
        }
    }
    protected prop rootDeclarationFacts: HashMap<String, Array<MermaidConfigDeclaration>> {
        get() {
            return mermaidTextDeclarationCopy(rootOrigins)
        }
    }
    protected prop declarationFacts: HashMap<String, Array<MermaidConfigDeclaration>> {
        get() {
            return mermaidTextDeclarationCopy(textOrigins)
        }
    }
    protected func rootDeclarations(property: String): Array<MermaidConfigDeclaration> {
        return rootOrigins.get(property).getOrDefault({=> []}).clone()
    }
    protected func declarations(property: String): Array<MermaidConfigDeclaration> {
        return textOrigins.get(property).getOrDefault({=> []}).clone()
    }
}

protected func mermaidGanttHostFontSize(options: MermaidRenderOptions): ?Float64 {
    let configured = if (let Some(context) <- options.sourceContext) {
        context.siteFontSize
    } else {
        options.config.fontSize
    }
    if (let Some(size) <- configured) {
        if (!size.isNaN() && !size.isInf() && size > 0.0) {
            return size
        }
    }
    return None
}

// Explicit font configuration overlays the small the renderer physical defaults.
protected func mermaidTextPresentation(options: MermaidRenderOptions, kind: DiagramKind, role: MermaidTextRole,
    tokens: ThemeTokens): MermaidTextPresentation {
    let root = tokens.properties()
    let text = HashMap<String, String>()
    let rootOrigins = HashMap<String, Array<MermaidConfigDeclaration>>()
    let origins = HashMap<String, Array<MermaidConfigDeclaration>>()
    root["font-family"] = "Arial,sans-serif"
    root["font-size"] = "16px"
    text["fill"] = "var(--_fg)"
    let setConfig = {
        property: String, value: String, path: String =>
            text[property] = value
            if (let Some(origin) <- options.configDeclaration(path)) {
                origins[property] = [origin]
            }
    }
    if (options.isConfigExplicit("fontFamily")) {
        if (let Some(value) <- options.config.fontFamily) {
            root["font-family"] = value
            if (let Some(origin) <- options.configDeclaration("fontFamily")) {
                rootOrigins["font-family"] = [origin]
            }
        }
    }
    if (options.isConfigExplicit("fontSize")) {
        if (let Some(value) <- options.config.fontSize) {
            root["font-size"] = mermaidJsNumberString(value) + "px"
            if (let Some(origin) <- options.configDeclaration("fontSize")) {
                rootOrigins["font-size"] = [origin]
            }
        }
    }
    match (kind) {
        case DiagramKind.Sequence =>
            let sequence = options.config.sequence
            let prefix = match (role) {
                case MermaidTextRole.Actor => "actor";
                case MermaidTextRole.Note => "note";
                case _ => "message"
            }
            let family = match (role) {
                case MermaidTextRole.Actor => sequence.actorFontFamily;
                case MermaidTextRole.Note => sequence.noteFontFamily;
                case _ => sequence.messageFontFamily
            }
            let size = match (role) {
                case MermaidTextRole.Actor => sequence.actorFontSize;
                case MermaidTextRole.Note => sequence.noteFontSize;
                case _ => sequence.messageFontSize
            }
            let weight = match (role) {
                case MermaidTextRole.Actor => sequence.actorFontWeight;
                case MermaidTextRole.Note => sequence.noteFontWeight;
                case _ => sequence.messageFontWeight
            }
            text["font-size"] = if (prefix == "actor") {
                "16px"
            } else {
                "14px"
            }
            if (options.isConfigExplicit("sequence." + prefix + "FontFamily")) {
                if (let Some(value) <- family) {
                    setConfig("font-family", value, "sequence." + prefix + "FontFamily")
                }
            }
            if (options.isConfigExplicit("sequence." + prefix + "FontSize")) {
                if (let Some(value) <- size) {
                    setConfig("font-size", mermaidTextFontSize(value), "sequence." + prefix + "FontSize")
                }
            }
            if (options.isConfigExplicit("sequence." + prefix + "FontWeight")) {
                if (let Some(value) <- weight) {
                    setConfig("font-weight", mermaidTextFontWeight(value), "sequence." + prefix + "FontWeight")
                }
            }
        case DiagramKind.Gantt =>
            let configured = options.config.fontSize ?? 16.0
            let rootSelected = options.isConfigExplicit("fontSize") && !configured.isNaN() && !configured.isInf() &&
                configured > 0.0
            let rootSize = if (rootSelected) {
                configured
            } else {
                16.0
            }
            let labelSize = floor(rootSize * 0.8125 + 0.5)
            if (rootSelected && role != MermaidTextRole.Title && role != MermaidTextRole.Axis) {
                if (let Some(origin) <- options.configDeclaration("fontSize")) {
                    origins["font-size"] = [origin]
                }
            }
            match (role) {
                case MermaidTextRole.Title | MermaidTextRole.Axis =>
                    let hostFontSize = mermaidGanttHostFontSize(options)
                    let baseSize = hostFontSize ?? 16.0
                    let isAxis = role == MermaidTextRole.Axis
                    let size = if (isAxis) { floor(baseSize * 0.75 + 0.5) } else { baseSize }
                    text["font-size"] = mermaidJsNumberString(size) + "px"
                    if (hostFontSize.isSome()) {
                        origins["font-size"] = [MermaidConfigDeclaration(MermaidConfigOrigin.Host, "fontSize")]
                    }
                    if (isAxis) {
                        text["fill"] = "var(--_m)"
                    }
                case MermaidTextRole.Section =>
                    text["font-size"] = mermaidJsNumberString(labelSize) + "px"
                    if (options.isConfigExplicit("gantt.fontSize")) {
                        if (let Some(value) <- options.config.gantt.fontSize) {
                            setConfig("font-size", mermaidJsNumberString(Float64(value)) + "px", "gantt.fontSize")
                        }
                    }
                    if (options.isConfigExplicit("gantt.sectionFontSize")) {
                        if (let Some(value) <- options.config.gantt.sectionFontSize) {
                            setConfig("font-size", mermaidTextFontSize(value), "gantt.sectionFontSize")
                        }
                    }
                case _ =>
                    text["font-size"] = mermaidJsNumberString(labelSize) + "px"
                    if (options.isConfigExplicit("gantt.fontSize")) {
                        if (let Some(value) <- options.config.gantt.fontSize) {
                            setConfig("font-size", mermaidJsNumberString(Float64(value)) + "px", "gantt.fontSize")
                        }
                    }
            }
        case DiagramKind.Flowchart =>
            if (role == MermaidTextRole.Edge) {
                text["font-size"] = "14px"
            }
        case DiagramKind.Pie =>
            let configured = options.config.fontSize ?? 16.0
            let rootSelected = options.isConfigExplicit("fontSize") && !configured.isNaN() && !configured.isInf() &&
                configured > 0.0
            let rootSize = if (rootSelected) {
                configured
            } else {
                16.0
            }
            text["font-size"] = mermaidJsNumberString(if (role == MermaidTextRole.Title) {
                rootSize
            } else {
                floor(rootSize * 0.875 + 0.5)
            }) + "px"
            if (rootSelected) {
                if (let Some(origin) <- options.configDeclaration("fontSize")) {
                    origins["font-size"] = [origin]
                }
            }
        case _ => ()
    }
    match (role) {
        case MermaidTextRole.Title | MermaidTextRole.Heading => text["font-weight"] = "bold"
        case MermaidTextRole.MindmapSection(index) =>
            if (let Some(ink) <- SeriesPalette(options, DiagramKind.Mindmap).ink(index)) {
                text["fill"] = ink
            }
        case _ => ()
    }
    return MermaidTextPresentation(root, text, rootOrigins, origins)
}

private func mermaidTextFontSize(value: MermaidCssNumber): String {
    return match (value) {
        case MermaidCssNumber.Number(number) => mermaidJsNumberString(number) + "px";
        case MermaidCssNumber.Text(text) => text
    }
}

private func mermaidTextFontWeight(value: MermaidCssNumber): String {
    return match (value) {
        case MermaidCssNumber.Number(number) => mermaidJsNumberString(number);
        case MermaidCssNumber.Text(text) => text
    }
}

private func mermaidTextDeclarationCopy(values: HashMap<String, Array<MermaidConfigDeclaration>>): HashMap<String, Array<MermaidConfigDeclaration>> {
    let result = HashMap<String, Array<MermaidConfigDeclaration>>()
    for ((key, declarations) in values) {
        result[key] = declarations.clone()
    }
    return result
}
