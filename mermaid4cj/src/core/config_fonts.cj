package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}
import std.convert.*

internal class MermaidCssQuantity {
    MermaidCssQuantity(let value: Float64, let dimension: Int64) {}
}
// Resolve only from supplied facts. A percentage without a reference, unknown
// variable without fallback, unit mismatch or non-finite math returns None.
public func mermaidCssLength(value: String, parentFontSize!: Float64 = 16.0, rootFontSize!: Float64 = 16.0,
    percentBase!: ?Float64 = None, variables!: HashMap<String, String> = HashMap<String, String>()): ?Float64 {
    // The canonical token reader sees escaped function names and ignores
    // comment contents. A dependency-free length cannot read the variable map.
    let expanded: ?String = if (mermaidCssVariables(value).isEmpty()) {
        value
    } else {
        let sourceVariables = variables.clone();
        let resolvedVariables = variables.clone()
        for ((name, _) in sourceVariables) {
            if (mermaidCssVariableCycle(name, name, sourceVariables, HashSet<String>())) {
                resolvedVariables.remove(name)
            }
        }
        mermaidCssSubstitute(value, resolvedVariables)
    }
    if (expanded.isNone()) {
        return None
    }
    let reader = MermaidCssTokenLengthReader(expanded.getOrThrow(), parentFontSize, rootFontSize, percentBase)
    let result = reader.read()
    if (let Some(quantity) <- result) {
        if (quantity.dimension != 0 && quantity.dimension != 1) {
            return None
        }
        if (quantity.value.isNaN() || quantity.value.isInf()) {
            return None
        }
        for (token in mermaidCssTokens(expanded.getOrThrow())) {
            if (token.kind == MermaidCssTokenKind.Whitespace) {
                continue
            }
            if (token.kind == MermaidCssTokenKind.Function && quantity.dimension != 1) {
                return None
            }
            break
        }
        return Some(quantity.value)
    }
    return None
}

internal func mermaidCssVariableCycle(name: String, target: String, variables: HashMap<String, String>,
    visited: HashSet<String>, readNames!: ?HashSet<String> = None): Bool {
    let pending = ArrayList<String>();
    pending.add(name)
    while (!pending.isEmpty()) {
        let current = pending.remove(at: pending.size - 1)
        if (visited.contains(current)) {
            continue
        };
        visited.add(current)
        if (let Some(read) <- readNames) {
            read.add(current)
        }
        if (let Some(raw) <- variables.get(current)) {
            for (dependency in mermaidCssVariables(raw)) {
                if (dependency == target) {
                    return true
                };
                pending.add(dependency)
            }
        }
    }
    return false
}

public func mermaidCssNumberPixels(value: MermaidCssNumber, parentFontSize!: Float64 = 16.0,
    rootFontSize!: Float64 = 16.0, percentBase!: ?Float64 = None,
    variables!: HashMap<String, String> = HashMap<String, String>()): ?Float64 {
    match (value) {
        case MermaidCssNumber.Number(number) => return if (number.isNaN() || number.isInf()) {
            None
        } else {
            Some(number)
        }
        case MermaidCssNumber.Text(text) => return mermaidCssLength(text, parentFontSize: parentFontSize,
            rootFontSize: rootFontSize, percentBase: percentBase, variables: variables)
    }
}

public func mermaidCssFontWeight(value: MermaidCssNumber, parentWeight!: Int64 = 400): ?Int64 {
    if (let Some(number) <- mermaidCssFontWeightValue(value, parentWeight: Float64(parentWeight))) {
        return Some(Int64(number))
    }
    return None
}

protected func mermaidCssFontWeightValue(value: MermaidCssNumber, parentWeight!: Float64 = 400.0): ?Float64 {
    var number: Float64 = 0.0
    match (value) {
        case MermaidCssNumber.Number(weight) => number = weight
        case MermaidCssNumber.Text(text) => match (mermaidCssKeyword(text).getOrDefault({=> ""})) {
            case "normal" => return Some(400.0)
            case "bold" => return Some(700.0)
            case "bolder" => return Some(if (parentWeight < 350.0) {
                400.0
            } else if (parentWeight < 550.0) {
                700.0
            } else {
                900.0
            })
            case "lighter" => return Some(if (parentWeight < 550.0) {
                100.0
            } else if (parentWeight < 750.0) {
                400.0
            } else {
                700.0
            })
            case _ =>
                if (let Some(quantity) <- MermaidCssTokenLengthReader(text, 16.0, 16.0, None).read()) {
                    if (quantity.dimension != 0) {
                        return None
                    }
                    number = quantity.value
                } else {
                    return None
                }
        }
    }
    if (number.isNaN() || number.isInf() || number < 1.0 || number > 1000.0) {
        return None
    }
    return Some(number)
}

// Native equivalents of the official sequence FontCalculator getters.  Raw
// CssNumber inputs stay in config; these helpers resolve the same px/weight facts
// used by measurement and drawing, without executing a source function.
public func mermaidSequenceActorFont(config: MermaidConfig): ?MermaidFontStyle {
    return mermaidSequenceFont(config, "actor")
}

public func mermaidSequenceNoteFont(config: MermaidConfig): ?MermaidFontStyle {
    return mermaidSequenceFont(config, "note")
}

public func mermaidSequenceMessageFont(config: MermaidConfig): ?MermaidFontStyle {
    return mermaidSequenceFont(config, "message")
}

internal func mermaidSequenceFont(config: MermaidConfig, role: String): ?MermaidFontStyle {
    let sequence = config.sequence
    let explicit = match (role) {
        case "actor" => sequence.actorFont;
        case "note" => sequence.noteFont;
        case _ => sequence.messageFont
    }
    if (explicit.isSome()) {
        return explicit
    }
    let family = match (role) {
        case "actor" => sequence.actorFontFamily;
        case "note" => sequence.noteFontFamily;
        case _ => sequence.messageFontFamily
    }
    let size = match (role) {
        case "actor" => sequence.actorFontSize;
        case "note" => sequence.noteFontSize;
        case _ => sequence.messageFontSize
    }
    let weight = match (role) {
        case "actor" => sequence.actorFontWeight;
        case "note" => sequence.noteFontWeight;
        case _ => sequence.messageFontWeight
    }
    let parent = config.fontSize ?? 16.0
    let pixels = mermaidCssNumberPixels(size ?? MermaidCssNumber.Number(if (role == "message") {
        16.0
    } else {
        14.0
    }), parentFontSize: parent, rootFontSize: parent, percentBase: Some(parent))
    let resolvedWeight = mermaidCssFontWeight(weight ?? MermaidCssNumber.Number(400.0))
    if (pixels.isNone() || resolvedWeight.isNone() || pixels.getOrThrow() < 0.0) {
        return None
    }
    return Some(
        MermaidFontStyle(family: family ?? config.fontFamily ?? "Arial", size: pixels.getOrThrow(),
            weight: resolvedWeight.getOrThrow()))
}
