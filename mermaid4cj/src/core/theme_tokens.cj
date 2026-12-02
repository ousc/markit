package mermaid4cj.core

import std.collection.{HashMap, ArrayList}
import std.sort.sort

// the renderer’s public theme inputs. The private aliases are the actual SVG root
// declarations; they do not paint a canvas background.
public class ThemeTokens {
    public ThemeTokens(public let background!: String = "#fff", public let foreground!: String = "#1f1f1f",
        public let muted!: String = "#6e6e6e", public let line!: String = "#1f1f1f",
        public let surface!: String = "#f3f3f3", public let surfaceAlt!: String = "#e6e6e6",
        public let border!: String = "#8a8a8a", public let accent!: String = "#5b7bd5",
        public let critical!: String = "#e45756") {}

    protected func variables(): HashMap<String, String> {
        let result = HashMap<String, String>()
        for ((name, value) in [("bg", background), ("fg", foreground), ("muted", muted), ("line", line),
            ("surface", surface), ("surface-alt", surfaceAlt), ("border", border), ("accent", accent),
            ("critical", critical)]) {
            result["--mmd-" + name] = value
        }
        return result
    }
    protected func properties(): HashMap<String, String> {
        let values = HashMap<String, String>()
        for ((name, value) in [("--_bg", background), ("--_fg", foreground), ("--_m", muted), ("--_l", line),
            ("--_s", surface), ("--_a", surfaceAlt), ("--_b", border), ("--_c", accent)]) {
            let publicName = match (name) {
                case "--_bg" => "bg";
                case "--_fg" => "fg";
                case "--_m" => "muted";
                case "--_l" => "line"
                case "--_s" => "surface";
                case "--_a" => "surface-alt";
                case "--_b" => "border";
                case _ => "accent"
            }
            values[name] = "var(--mmd-" + publicName + "," + mermaidCssColorText(value) + ")"
        }
        values["color"] = "var(--_fg)"
        return values
    }

    protected func resolve(cssVariables: Bool, variables!: HashMap<String, String> = HashMap<String, String>(),
        facts!: MermaidStaticColorFacts = MermaidStaticColorFacts(),
        declarations!: HashMap<String, String> = HashMap<String, String>()): ThemePaints {
        let selectedFacts = MermaidStaticColorFacts(currentColor: facts.currentColor ?? variables.get("color"),
            dark: facts.dark, systemColors: facts.systemColors)
        let values = [background, foreground, muted, line, surface, surfaceAlt, border, accent, critical]
        let names = ["bg", "fg", "muted", "line", "surface", "surface-alt", "border", "accent", "critical"]
        let aliases = ["--_bg", "--_fg", "--_m", "--_l", "--_s", "--_a", "--_b", "--_c", ""]
        let resolved = Array<String>(
            9,
            {
                i =>
                    let expression = variables.get("--mmd-" + names[i]) ?? values[i]
                    if (mermaidOutputColorStatus(values[i]) < 0) {
                        throw IllegalArgumentException("style.paint: Invalid theme token fallback --mmd-" + names[i])
                    }
                    if (cssVariables) {
                        if (mermaidOutputColorStatus(expression) < 0) {
                            throw IllegalArgumentException("style.paint: Invalid theme token --mmd-" + names[i])
                        }
                        if (i == 8) {
                            "var(--mmd-critical," + mermaidCssColorText(values[i]) + ")"
                        } else {
                            "var(" + aliases[i] + ")"
                        }
                    } else {
                        mermaidThemeLiteralPaint(expression, variables, facts: selectedFacts)
                    }
            }
        )
        var root = ""
        for (i in 0..8) {
            root += aliases[i] + ":" + if (cssVariables) {
                "var(--mmd-" + names[i] + "," + mermaidCssColorText(values[i]) + ")"
            } else {
                resolved[i]
            }
            root += ";"
        }
        root += "color:" + resolved[1]
        if (cssVariables) {
            for ((name, value) in declarations) {
                if (name.startsWith("--")) {
                    root += ";" + mermaidCssIdentifier(name) + ":" + mermaidCssColorText(value)
                }
            }
        }
        return ThemePaints(resolved[0], resolved[1], resolved[2], resolved[3], resolved[4], resolved[5], resolved[6],
            resolved[7], resolved[8], root)
    }

    public func fingerprint(): String {
        var result = ""
        for (value in [background, foreground, muted, line, surface, surfaceAlt, border, accent, critical]) {
            result += mermaidConfigField(value)
        }
        return result
    }
}

protected class ThemePaints {
    protected ThemePaints(protected let background: String, protected let foreground: String,
        protected let muted: String, protected let line: String, protected let surface: String,
        protected let surfaceAlt: String, protected let border: String, protected let accent: String,
        protected let critical: String, protected let rootStyle: String) {}
}

protected func mermaidThemeLiteralPaint(value: String, variables: HashMap<String, String>,
    facts!: MermaidStaticColorFacts = MermaidStaticColorFacts()): String {
    let result = mermaidResolveOutputPaint(value, variables: variables, facts: facts)
    if (!result.valid || result.requiresFacts || result.rgba.isNone()) {
        throw IllegalArgumentException("style.paint: " + result.reason)
    }
    let expanded = mermaidCssSubstitute(value, variables).getOrThrow()
    return if (mermaidOutputOrdinaryPaint(expanded)) {
        mermaidCssColorText(expanded)
    } else {
        result.rgba.getOrThrow()
    }
}

// Dynamic paint aliases retain their root binding when the host supplies CSS.
protected func mermaidThemePaintVariable(name: String): Bool {
    return name.startsWith("--mmd-") || ["--_bg", "--_fg", "--_m", "--_l", "--_s", "--_a", "--_b", "--_c"].contains(
        name)
}

// The root uses the same cascade and physical id as the actual SVG. Own custom
// declarations are request work and never retained by measured geometry snapshots.
protected func mermaidThemeRoot(options: MermaidRenderOptions, kind: DiagramKind): MermaidComputedStyle {
    let input = mermaidTextPresentation(options, kind, MermaidTextRole.Node, options.tokens)
    let properties = input.rootProperties
    for ((name, value) in SeriesPalette(options, kind).rootProperties) {
        properties[name] = value
    }
    let allowExplicitSvgRoot = if (let DiagramKind.Sequence <- kind) { true } else { false }
    return MermaidStyleResolver(options, allowExplicitSvgRoot: allowExplicitSvgRoot)
        .resolveThemePresentation(MermaidStyleElement("svg", id: options.idPrefix),
        properties: properties, declarations: input.rootDeclarationFacts)
}

protected func mermaidThemePaints(options: MermaidRenderOptions, kind: DiagramKind): ThemePaints {
    let root = mermaidThemeRoot(options, kind)
    return options
        .tokens
        .resolve(options.cssVariables, variables: root.properties,
            facts: MermaidStaticColorFacts(currentColor: root.properties.get("color")),
            declarations: root.specifiedCustomProperties)
}

protected func mermaidThemeInputIdentity(options: MermaidRenderOptions): String {
    var result = mermaidConfigField(options.tokens.fingerprint())
    for (color in options.seriesColors) {
        result += mermaidConfigField(color)
    }
    let names = ArrayList<String>()
    for ((name, _) in options.resolvedVariables) {
        names.add(name)
    }
    let ordered = names.toArray();
    sort(ordered)
    for (name in ordered) {
        result += mermaidConfigField(name) + mermaidConfigField(options.resolvedVariables[name])
    }
    return result
}
