package mermaid4cj.core

import std.collection.{ArrayList, HashMap}

// This pool lives for one snapshot operation only. It returns stripped styles,
// never an original request style, and is not retained by the measured result.
private class MermaidGeometryStyleSnapshots {
    private let styles = HashMap<String, MermaidComputedStyle>()
    private var previousSource: ?MermaidComputedStyle = None
    private var previousSnapshot: ?MermaidComputedStyle = None

    func snapshot(value: MermaidComputedStyle): MermaidComputedStyle {
        if (let Some(previous) <- previousSource) {
            if (refEq(previous, value)) {
                return previousSnapshot.getOrThrow()
            }
        }
        let properties = HashMap<String, String>()
        for ((name, text) in value.properties) {
            if (!name.startsWith("--") && mermaidStyleGeometry(name)) {
                properties[name] = text
            }
        }
        // Every retained style fact participates. In particular, public/manual
        // styles may have an empty or caller-provided geometryIdentity.
        let key = MermaidTextIdentity.field(value.geometryIdentity) + MermaidTextIdentity.field(
            mermaidStyleKey(properties, true)) + MermaidTextIdentity.field(MermaidTextIdentity.font(value.font)) +
            "${value.lineHeightExplicit};" + MermaidTextIdentity.field(value.dominantBaseline) +
            MermaidTextIdentity.field(value.effectiveBaseline)
        let copied = if (let Some(found) <- styles.get(key)) {
            found
        } else {
            let stripped = MermaidComputedStyle(value.font, properties, geometryIdentity: value.geometryIdentity,
                lineHeightExplicit: value.lineHeightExplicit, dominantBaseline: value.dominantBaseline,
                effectiveBaseline: value.effectiveBaseline)
            styles[key] = stripped
            stripped
        }
        previousSource = value
        previousSnapshot = copied
        return copied
    }
}

private func mermaidSnapshotGeometryRun(value: MermaidLabelRun): MermaidLabelRun {
    return MermaidLabelRun(value.text, value.font, underline: value.underline, strike: value.strike, href: value.href)
}

// A bounded family memo may retain this value, never a prepared request handle.
// Fresh prepareStyled reconstitutes all style work and request diagnostics even
// when it reuses these metric facts. Every exposed array below is cloned.
protected func mermaidMeasuredGeometrySnapshot(value: MermaidMeasuredLabel): MermaidMeasuredLabel {
    let parsed = MermaidParsedLabel(value.parsed.source,
        Array<MermaidLabelRun>(value.parsed.runs.size, {i => mermaidSnapshotGeometryRun(value.parsed.runs[i])}))
    let lines = Array<MermaidMeasuredLine>(
        value.lines.size,
        {
            i =>
                let line = value.lines[i]
                let runs = Array<MermaidMeasuredRun>(
                    line.runs.size,
                    {
                        j =>
                            let run = line.runs[j]
                            MermaidMeasuredRun(mermaidSnapshotGeometryRun(run.run), run.x, run.metrics,
                                glyphs: run.glyphs.clone(), inkMinX: run.inkMinX, inkMaxX: run.inkMaxX)
                    }
                )
                let measured = MermaidMeasuredLine(runs, line.width, line.baseline, line.ascent, line.descent)
                measured.semanticRuns = line.semanticRuns.map({spans => spans.clone()})
                measured
        }
    )
    let result = MermaidMeasuredLabel(parsed, lines, value.width, value.height, value.inkPadding, value.approximate,
        value.overflow, value.geometryIdentity, contentOffsetX: value.contentOffsetX)
    if (let Some(source) <- value.styledPlan) {
        let styles = MermaidGeometryStyleSnapshots()
        let atoms = ArrayList<MermaidStyledTextAtom>()
        for (original in source.atoms) {
            let atom = MermaidStyledTextAtom(original)
            atom.style = styles.snapshot(original.style)
            atoms.add(atom)
        }
        let identity = MermaidStyleElement("text", id: source.elementId, classes: source.elementClasses,
            index: source.elementIndex, count: source.elementCount)
        let plan = MermaidStyledTextPlan(atoms.toArray(), identity, styles.snapshot(source.rootStyle), source.revision,
            transform: source.transform)
        plan.logicalCellWidth = source.logicalCellWidth
        plan.logicalCellHeight = source.logicalCellHeight
        plan.logicalInkBounds = source.logicalInkBounds.clone()
        result.styledPlan = Some(plan)
    }
    return result
}
