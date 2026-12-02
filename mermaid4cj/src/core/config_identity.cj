package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}

internal func mermaidConfigField(value: String): String { return "${value.size}:" + value }
internal func mermaidConfigStringsKey(values: Array<String>): String {
    var key = ""
    for (value in values) { key += mermaidConfigField(value) }
    return key
}
internal func mermaidCssNumberKey(value: MermaidCssNumber): String {
    match (value) {
        case MermaidCssNumber.Text(text) => return "text:" + mermaidConfigField(text)
        case MermaidCssNumber.Number(number) => return "number:${number.toBits()}"
    }
}
internal func mermaidLineHopsKey(value: MermaidLineHops): String {
    match (value) {
        case MermaidLineHops.Disabled => return "disabled"
        case MermaidLineHops.Arc => return "arc"
        case MermaidLineHops.Gap => return "gap"
    }
}
internal func mermaidConfigFontKey(style: MermaidFontStyle): String {
    return mermaidConfigField(style.family) + ":${style.size.toBits()}:${style.weight}:${style.italic}:${style.monospace}:${style.lineHeight.toBits()}:${style.letterSpacing.toBits()}:${style.baselineShift.toBits()}"
}
internal func mermaidThemeValueKey(value: MermaidThemeValue): String {
    match (value) {
        case MermaidThemeValue.Text(text) => return "text:" + mermaidConfigField(text)
        case MermaidThemeValue.Number(number) => return "number:${number.toBits()}"
        case MermaidThemeValue.Flag(flag) => return "flag:${flag}"
    }
}
internal func mermaidConfigGeometryProperty(name: String): Bool {
    let key = name.toAsciiLower()
    return key.contains("font") || key.contains("padding") || key.contains("spacing") ||
        key.contains("textsize") || key.contains("height") || key.contains("width") ||
        key.contains("radius") || key == "line-height" || key == "lineheight" ||
        key == "text-anchor" || key == "baseline-shift" || key == "transform"
}
internal func mermaidThemeGeometryNames(values: HashMap<String, MermaidThemeValue>): HashSet<String> {
    let names = HashSet<String>()
    for ((name, _) in values) { if (mermaidConfigGeometryProperty(name)) { names.add(name) } }
    var changed = true
    while (changed) {
        changed = false
        for ((name, value) in values) {
            if (!names.contains(name)) { continue }
            if (let MermaidThemeValue.Text(text) <- value) {
                for (dependency in mermaidCssVariables(text)) {
                    if (values.contains(dependency) && !names.contains(dependency)) { names.add(dependency); changed = true }
                }
            }
        }
    }
    return names
}
internal func mermaidThemeVariablesKey(values: HashMap<String, MermaidThemeValue>, group: String): String {
    let names = ArrayList<String>()
    for ((name, _) in values) { names.add(name) }
    var i: Int64 = 0
    while (i < names.size) {
        var j = i + 1
        while (j < names.size) {
            if (names[j] < names[i]) { let temporary = names[i]; names[i] = names[j]; names[j] = temporary }
            j++
        }
        i++
    }
    let geometryNames = mermaidThemeGeometryNames(values)
    var key = ""
    for (name in names) {
        let geometry = geometryNames.contains(name)
        if (group == "geometry" && !geometry) { continue }
        if (group == "paint" && geometry) { continue }
        key += mermaidConfigField(name) + mermaidThemeValueKey(values[name])
    }
    return key
}
