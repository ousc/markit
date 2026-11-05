package markit.plugins.toc

import std.collection.{ArrayList, HashMap}
import markit.core.document.PersistentDocumentVersion
import markit.core.nodes.{Node, TextNode}
import markit.plugins.i18n.I18nExportProjection
import markit.plugins.standard.block.heading.{HeadingExportProjection, headingIndexFor}

public class HeadingQueryValue {
    public HeadingQueryValue(public let nodeId: Int64, public let level: Int64, public let text: String,
        public let anchorId: String, public let number: String) {}
}

// One immutable query input per retained document view. Initial/target views
// enumerate headings, never bodies; ordinary body versions share these values
// and their final-slug buckets. Call advance before issuing queries in a newer
// document. A missing bucket is just as observable as a populated bucket.
public class HeadingQuerySnapshot {
    private let document: PersistentDocumentVersion
    private let entries: Array<HeadingQueryValue>
    private let buckets: HashMap<String, Array<HeadingQueryValue>>
    public prop documentId: String { get() { return document.documentId } }
    public prop values: Array<HeadingQueryValue> { get() { return entries.clone() } }
    public HeadingQuerySnapshot(document: PersistentDocumentVersion) {
        this.document = document
        entries = selectedHeadingValues(document)
        let building = HashMap<String, ArrayList<HeadingQueryValue>>()
        for (value in entries) {
            if (let Some(bucket) <- building.get(value.anchorId)) { bucket.add(value) }
            else { let bucket = ArrayList<HeadingQueryValue>(); bucket.add(value); building[value.anchorId] = bucket }
        }
        buckets = HashMap<String, Array<HeadingQueryValue>>()
        for ((key, bucket) in building) { buckets[key] = bucket.toArray() }
    }
    private init(document: PersistentDocumentVersion, entries: Array<HeadingQueryValue>,
        buckets: HashMap<String, Array<HeadingQueryValue>>) {
        this.document = document; this.entries = entries; this.buckets = buckets
    }
    public func advance(next: PersistentDocumentVersion): HeadingQuerySnapshot {
        if (canReuseHeadingQueries(document, next)) { return HeadingQuerySnapshot(next, entries, buckets) }
        return HeadingQuerySnapshot(next)
    }
    public func findSlug(slug: String): HeadingSlugRead {
        return HeadingSlugRead(this, slug, buckets.get(slug) ?? [])
    }
}

public class HeadingSlugRead {
    private let snapshot: HeadingQuerySnapshot
    public let slug: String
    private let entries: Array<HeadingQueryValue>
    private let evidence: String
    public prop documentId: String { get() { return snapshot.documentId } }
    public prop values: Array<HeadingQueryValue> { get() { return entries.clone() } }
    public prop found: Bool { get() { return !entries.isEmpty() } }
    public HeadingSlugRead(snapshot: HeadingQuerySnapshot, slug: String, values: Array<HeadingQueryValue>) {
        this.snapshot = snapshot; this.slug = slug; entries = values.clone()
        let out = StringBuilder()
        for (value in values) {
            out.append("${value.nodeId}:${value.level}:${value.text.size}:${value.text}:${value.anchorId.size}:${value.anchorId}:${value.number.size}:${value.number};")
        }
        evidence = out.toString()
    }
    public func isCurrent(next: HeadingQuerySnapshot): Bool {
        return next.documentId == documentId && evidence == next.findSlug(slug).evidence
    }
    public func isCurrent(next: PersistentDocumentVersion): Bool { return isCurrent(snapshot.advance(next)) }
}

public func queryHeadingSlug(document: PersistentDocumentVersion, slug: String): HeadingSlugRead {
    return HeadingQuerySnapshot(document).findSlug(slug)
}
private func queryHeadingProjection(document: PersistentDocumentVersion): HeadingExportProjection {
    let projection = document.exportProjection("HeadingPlugin").flatMap({ value => value as HeadingExportProjection })
    if (projection.isNone()) { throw IllegalArgumentException("Heading query requires the registered Heading projection") }
    return projection.getOrThrow()
}
private func queryLanguageProjection(document: PersistentDocumentVersion): ?I18nExportProjection {
    return document.exportProjection("I18nPlugin").flatMap({ value => value as I18nExportProjection })
}
private func canReuseHeadingQueries(before: PersistentDocumentVersion, after: PersistentDocumentVersion): Bool {
    if (before.documentId != after.documentId) { return false }
    let old = headingIndexFor(queryHeadingProjection(before).effects)
    let next = headingIndexFor(queryHeadingProjection(after).effects)
    if (old.map({ value => value.fingerprint }) != next.map({ value => value.fingerprint })) { return false }
    let oldLanguage = queryLanguageProjection(before); let language = queryLanguageProjection(after)
    if (oldLanguage.isSome() != language.isSome()) { return false }
    if (let Some(current) <- language) {
        if (!current.sharesHeadingSelection(oldLanguage.getOrThrow())) { return false }
    }
    return true
}
private func selectedHeadingValues(document: PersistentDocumentVersion): Array<HeadingQueryValue> {
    let scopes = queryHeadingProjection(document)
    let language = queryLanguageProjection(document)
    let ids = ArrayList<Int64>()
    if (let Some(selected) <- language) {
        for (id in selected.selectedHeadingIds) { ids.add(id) }
    } else if (let Some(index) <- headingIndexFor(scopes.effects)) {
        for (at in 0..index.size) { ids.add(index.at(at).getOrThrow().contribution.ownerId) }
    }
    let result = ArrayList<HeadingQueryValue>()
    for (id in ids) {
        if (!scopes.visible(id)) { continue }
        if (let Some(selected) <- language) {
            var cursor: ?Int64 = Some(id); var shown = true
            while (let Some(owner) <- cursor) {
                if (!selected.visible(owner)) { shown = false; break }
                cursor = selected.displayParent(owner)
            }
            if (!shown) { continue }
        }
        let node = document.materializeLegacy(nodeId: Some(id))
        if (node.string("render") == Some("false")) { continue }
        let text = StringBuilder()
        for (child in node.children) { queryHeadingText(child, text) }
        result.add(HeadingQueryValue(id, node.level, text.toString(), node.slug, node.string("number") ?? ""))
    }
    return result.toArray()
}
private func queryHeadingText(node: Node, out: StringBuilder): Unit {
    if (node.string("render") == Some("false")) { return }
    if (let text: TextNode <- node) { out.append(text.content); return }
    if (!node.literal.isEmpty() && node.children.isEmpty()) { out.append(node.literal); return }
    for (child in node.children) { queryHeadingText(child, out) }
}
