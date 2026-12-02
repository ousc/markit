package mermaid4cj.core

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}

// reference text/label.ts RE_PIECE, expressed with the same JS whitespace
// set instead of the host regex engine's broader \s classification. Hangul is
// intentionally not in the CJK range. Atom slots still cannot split a cluster.
private let mermaidWrapPiecePattern = "[\\t\\n\u{b}\u{c}\\r \u{a0}\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*(?:[（［｛「『【〔〈《〘〖(\\[{]*[\u{2e80}-\u{9fff}\u{f900}-\u{faff}\u{ff00}-\u{ff60}][、。，．：；！？）］｝」』】〕〉》〙〗ー…‥・ゝゞぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮ,.:;!?)\\]}]*|[^\\t\\n\u{b}\u{c}\\r \u{a0}\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\u{2e80}-\u{9fff}\u{f900}-\u{faff}\u{ff00}-\u{ff60}\u{200b}\u{ad}]+[\u{200b}\u{ad}]*[、。，．：；！？）］｝」』】〕〉》〙〗ー…‥・ゝゞぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮ,.:;!?)\\]}]*|[\u{200b}\u{ad}]+)[\\t\\n\u{b}\u{c}\\r \u{a0}\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*|[\\t\\n\u{b}\u{c}\\r \u{a0}\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+"

internal struct MermaidStyledPiece {
    MermaidStyledPiece(let start: Int64, let end: Int64, let soft: Bool) {}
}

internal func mermaidStyledPieces(atoms: Array<MermaidStyledTextAtom>, from: Int64, end: Int64): Array<MermaidStyledPiece> {
    let pieces = ArrayList<MermaidStyledPiece>();
    var group = from
    while (group < end) {
        var until = group + 1
        let key = mermaidStyledFontKey(atoms[group].style)
        while (until < end && mermaidStyledFontKey(atoms[until].style) == key) {
            until++
        }
        let text = StringBuilder();
        for (i in group..until) {
            text.append(atoms[i].text)
        }
        var offset: Int64 = 0;
        var atom = group;
        var atomOffset: Int64 = 0;
        var first = group
        for (matched in Regex(mermaidWrapPiecePattern, [RegexFlag.Unicode]).findAll(text.toString())) {
            offset += matched.matchString().size
            while (atom < until && atomOffset < offset) {
                atomOffset += atoms[atom].text.size
                atom++
            }
            if (atom > first) {
                pieces.add(MermaidStyledPiece(first, atom, atoms[atom - 1].text.endsWith("\u{ad}")));
                first = atom
            }
        }
        if (first < until) {
            pieces.add(MermaidStyledPiece(first, until, atoms[until - 1].text.endsWith("\u{ad}")))
        }
        group = until
    }
    return pieces.toArray()
}

internal func mermaidStyledTrimmedWidth(atoms: Array<MermaidStyledTextAtom>, from: Int64, end: Int64): Float64 {
    var until = end
    while (until > from && mermaidStyledSpace(atoms[until - 1].text)) {
        until--
    }
    return mermaidStyledRowWidth(atoms, from, until)
}

internal class MermaidStyledHyphenFact {
    MermaidStyledHyphenFact(let text: String, let advance: Float64, let canvasKern: Float64, let drawKern: Float64,
        let tracking: Int64, let ascent: Float64, let descent: Float64, let approximate: Bool) {}
}

internal func mermaidStyledHyphenFact(atom: MermaidStyledTextAtom, measurer: MermaidTextMeasurer,
    previous: ?MermaidStyledTextAtom): MermaidStyledHyphenFact {
    let font = atom.style.font
    // The hint belongs to its preceding grapheme slot. Change that slot's
    // suffix only; neither the source text nor physical child count changes.
    let replacement = atom.text[..atom.text.size - 2] + "-"
    if (measurer is MermaidAutoTextMeasurer || measurer is DefaultMermaidTextMeasurer) {
        let prefix = previous.map({value => value.text}).getOrDefault({=> ""})
        let facts = ArrayList<MermaidTextClusterFact>()
        let metrics = mermaidRequestedTextMetrics(prefix + replacement, font, mermaidStyledWeight(atom.style),
            mermaidStyledShaping(atom.style), facts: Some(facts), extendedArial: mermaidUsesExtendedArial(measurer))
        let from = mermaidGraphemes(prefix).size
        var advance = 0.0
        var tracking: Int64 = 0
        for (i in from..facts.size) {
            advance += facts[i].advance + (if (i == from) {
                0.0
            } else {
                facts[i].canvasKern
            })
            tracking += facts[i].trackingCount
        }
        return MermaidStyledHyphenFact(replacement, advance, facts[from].canvasKern, facts[from].drawKern, tracking,
            metrics.ascent, metrics.descent, atom.approximate || metrics.approximate)
    }
    let zeroTracking = MermaidFontStyle(family: font.family, size: font.size, weight: font.weight, italic: font.italic,
        monospace: font.monospace, lineHeight: font.lineHeight, baselineShift: font.baselineShift)
    let metrics = measurer.measureText(replacement, zeroTracking, mermaidStyledWeight(atom.style),
        mermaidStyledShaping(atom.style))
    return MermaidStyledHyphenFact(replacement, metrics.width, 0.0, 0.0, mermaidTextClusters(replacement),
        metrics.ascent, metrics.descent, true)
}

internal func mermaidStyledApplyHyphen(atom: MermaidStyledTextAtom, fact: MermaidStyledHyphenFact): Unit {
    atom.text = fact.text
    atom.advance = fact.advance
    atom.canvasKern = fact.canvasKern
    atom.drawKern = fact.drawKern
    atom.tracking = fact.tracking
    atom.ascent = fact.ascent
    atom.descent = fact.descent
    atom.approximate = fact.approximate
}

internal func mermaidStyledWrap(atoms: Array<MermaidStyledTextAtom>, limit: Float64, measurer: MermaidTextMeasurer): Array<(Int64,
    Int64)> {
    let ranges = ArrayList<(Int64, Int64)>();
    var paragraph: Int64 = 0
    while (paragraph <= atoms.size) {
        var end = paragraph
        while (end < atoms.size && !mermaidStyledBreak(atoms[end].text)) {
            end++
        }
        let pieces = mermaidStyledPieces(atoms, paragraph, end)
        let own = Array<Float64>(pieces.size, {i => mermaidStyledTrimmedWidth(atoms, pieces[i].start, pieces[i].end)})
        let rest = Array<Float64>(pieces.size + 1, {_ => 0.0})
        let hyphens = ArrayList<?MermaidStyledHyphenFact>()
        for (piece in pieces) {
            hyphens.add(if (piece.soft) {
                Some(mermaidStyledHyphenFact(atoms[piece.end - 1], measurer, if (piece.end - 1 > piece.start) {
                    Some(atoms[piece.end - 2])
                } else {
                    None
                }))
            } else {
                None
            })
        }
        var q = pieces.size
        while (q > 0) {
            q--
            rest[q] = own[q] + (if (pieces[q].soft) {
                if (q + 1 < pieces.size) {
                    if (mermaidStyledFontKey(atoms[pieces[q].start].style) == mermaidStyledFontKey(
                        atoms[pieces[q + 1].start].style)) {
                        rest[q + 1]
                    } else {
                        Float64.Inf
                    }
                } else {
                    0.0
                }
            } else {
                0.0
            })
        }
        var line = paragraph;
        var width = 0.0
        for (p in 0..pieces.size) {
            let piece = pieces[p]
            let partWidth = own[p]
            var fits = width + partWidth <= limit
            if (let Some(hyphen) <- hyphens[p]) {
                let last = atoms[piece.end - 1]
                let visibleWidth = partWidth - mermaidStyledAtomWidth(last, piece.end - 1 == piece.start) + hyphen
                    .advance + (if (piece.end - 1 == piece.start) {
                    0.0
                } else {
                    hyphen.canvasKern
                }) + Float64(hyphen.tracking) * last.style.font.letterSpacing
                fits = width + visibleWidth <= limit || width + rest[p] <= limit
            }
            // Like the pinned algorithm, a natural Latin token can overflow;
            // fixed-box family fitters choose cluster cutting before graph layout.
            if (width > 0.0 && !fits) {
                let followsWithoutSpace = piece.start < piece.end && !mermaidStyledSpace(atoms[piece.start].text)
                if (p > 0 && piece.start > line && followsWithoutSpace) {
                    if (let Some(hyphen) <- hyphens[p - 1]) {
                        mermaidStyledApplyHyphen(atoms[piece.start - 1], hyphen)
                    }
                }
                mermaidStyledTrim(atoms, line, piece.start);
                ranges.add((line, piece.start))
                line = piece.start
                width = 0.0
                var leading = piece.start
                while (leading < piece.end && mermaidStyledSpace(atoms[leading].text)) {
                    atoms[leading].text = ""
                    leading++
                }
            }
            // Summed cluster facts retain font kerning across paint-only leaves.
            // No prefix strings are remeasured while scanning each piece.
            for (i in piece.start..piece.end) {
                if (!atoms[i].text.isEmpty()) {
                    width += mermaidStyledAtomWidth(atoms[i], width == 0.0)
                }
            }
        }
        mermaidStyledTrim(atoms, line, end)
        if (end < atoms.size) {
            atoms[end].text = ""
            ranges.add((line, end + 1))
        } else {
            if (line < end || ranges.isEmpty() || paragraph == atoms.size) {
                ranges.add((line, end))
            };
            break
        }
        paragraph = end + 1
    }
    return ranges.toArray()
}
