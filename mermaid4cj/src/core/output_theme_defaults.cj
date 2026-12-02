package mermaid4cj.core

import std.collection.HashMap

// reference ROOT_STYLE/theme.ts; actual default paint-role facts only.
// Canvas stays transparent; the independent paper token is the renderer --_bg white.
internal func mermaidDefaultRole(role: String, kind: DiagramKind, fallback: String): String {
    if (role == "node-fill" || role == "node-stroke") {
        if (match (kind) {
            case DiagramKind.Gantt => true;
            case _ => false
        }) {
            return "#5b7bd5"
        }
    }
    if (role == "edge" && match (kind) {
        case DiagramKind.Gantt => true;
        case _ => false
    }) {
        return "#8a8a8a"
    }
    match (role) {
        case "background" => return "transparent"
        case "paper" => return "#ffffff"
        case "node-fill" => return "#f3f3f3"
        case "node-stroke" => return "#8a8a8a"
        case "text" => return "#1f1f1f"
        case "edge" => return "#1f1f1f"
        case "edge-label-background" => return "#ffffff"
        case "surface" => return "#f3f3f3"
        case "surface-alt" => return "#e6e6e6"
        case "border" => return "#8a8a8a"
        case "line" => return "#1f1f1f"
        case "muted" => return "#6e6e6e"
        case "accent" => return "#5b7bd5"
        case "note-fill" => return "#e6e6e6"
        case "note-stroke" => return "#8a8a8a"
        case "root-fill" => return "#f3f3f3"
        case "root-stroke" => return "#8a8a8a"
        case "root-text" => return "#1f1f1f"
        case "critical" => return "#e45756"
        case "active" => return "rgba(91,123,213,0.25)"
        case "done" => return "#e6e6e6"
        case "milestone" => return "#5b7bd5"
        case "series-1" => return "#4c78a8"
        case "series-2" => return "#f58518"
        case "series-3" => return "#54a24b"
        case "series-4" => return "#e45756"
        case "series-5" => return "#72b7b2"
        case "series-6" => return "#eeca3b"
        case "series-7" => return "#b279a2"
        case "series-8" => return "#9d755d"
        case _ => return fallback
    }
}

internal func mermaidDefaultThemeVariables(): HashMap<String, String> {
    let values = HashMap<String, String>()
    values["background"] = "#ffffff"
    values["mainBkg"] = "#f3f3f3"
    values["nodeBkg"] = "#f3f3f3"
    values["nodeBorder"] = "#8a8a8a"
    values["primaryColor"] = "#f3f3f3"
    values["primaryBorderColor"] = "#8a8a8a"
    values["primaryTextColor"] = "#1f1f1f"
    values["textColor"] = "#1f1f1f"
    values["lineColor"] = "#1f1f1f"
    values["edgeLabelBackground"] = "#ffffff"
    values["actorBkg"] = "#f3f3f3"
    values["actorBorder"] = "#8a8a8a"
    values["actorTextColor"] = "#1f1f1f"
    values["noteBkgColor"] = "#e6e6e6"
    values["noteBorderColor"] = "#8a8a8a"
    values["taskBkgColor"] = "#5b7bd5"
    values["taskBorderColor"] = "#5b7bd5"
    values["fontFamily"] = "Arial"
    values["fontSize"] = "16px"
    values["rowOdd"] = "#f3f3f3"
    values["pie1"] = "#4c78a8"
    values["cScale0"] = "#4c78a8"
    values["pie2"] = "#f58518"
    values["cScale1"] = "#f58518"
    values["pie3"] = "#54a24b"
    values["cScale2"] = "#54a24b"
    values["pie4"] = "#e45756"
    values["cScale3"] = "#e45756"
    values["pie5"] = "#72b7b2"
    values["cScale4"] = "#72b7b2"
    values["pie6"] = "#eeca3b"
    values["cScale5"] = "#eeca3b"
    values["pie7"] = "#b279a2"
    values["cScale6"] = "#b279a2"
    values["pie8"] = "#9d755d"
    values["cScale7"] = "#9d755d"
    return values
}
