package markit.plugins.gfm.inline.footnote

import std.collection.{ArrayList, HashMap}
import markit.core.session.{SessionState, SessionStateSnapshot, SessionStatePayload, RestorableSessionStateSnapshot}

public class FootnoteDefinition {
    public let references = ArrayList<Int64>()

    public FootnoteDefinition(public let id: String, public var content: String, public var number!: Int64 = 0) {}
}

public class FootnoteRegistry <: SessionState & FootnoteDefinitionLookup {
    private let definitions = HashMap<String, FootnoteDefinition>()
    private let renderDefinitions = HashMap<String, FootnoteDefinitionNode>()
    public func retainRenderDefinition(node: FootnoteDefinitionNode): Unit {
        if (!renderDefinitions.contains(node.footnoteId)) { renderDefinitions[node.footnoteId] = node }
    }
    public func definitionFor(label: String): ?FootnoteDefinitionNode { return renderDefinitions.get(label) }
    private var nextNumber: Int64 = 1

    public func addDefinition(id: String, content: String): Bool {
        if (let Some(existing) <- definitions.get(id)) {
            if (existing.content.isEmpty()) {
                existing.content = content
                return true
            }
            return false
        }
        definitions[id] = FootnoteDefinition(id, content)
        return true
    }

    public func addReference(id: String, offset: Int64): Int64 {
        if (!definitions.contains(id)) {
            definitions[id] = FootnoteDefinition(id, "")
        }
        let definition = definitions[id]
        if (definition.number == 0) {
            definition.number = nextNumber
            nextNumber += 1
        }
        definition.references.add(offset)
        return definition.number
    }

    public func getDefinition(id: String): ?FootnoteDefinition {
        return definitions.get(id)
    }

    public func reset(): Unit {
        definitions.clear()
        renderDefinitions.clear()
        nextNumber = 1
    }

    public prop supportsStateRestore: Bool { get() { return true } }
    public func snapshot(): SessionStateSnapshot {
        let values = ArrayList<FootnoteRegistryEntry>()
        for ((id, value) in definitions) { values.add(FootnoteRegistryEntry(id, value.content, value.number, value.references.toArray())) }
        let rendered = ArrayList<FootnoteDefinitionNode>()
        for ((_, node) in renderDefinitions) { rendered.add(node) }
        return RestorableSessionStateSnapshot("FootnotePlugin.registry", 0, "footnote-registry.v1", FootnoteRegistryPayload(values.toArray(), nextNumber, rendered.toArray()))
    }
    public func restoreSnapshot(snapshot: SessionStateSnapshot): Bool {
        if (snapshot.dynamicName != "FootnotePlugin.registry" || snapshot.contextFingerprint != "footnote-registry.v1") { return false }
        if (let Some(raw) <- snapshot.payloadCopy()) {
            if (let value: FootnoteRegistryPayload <- raw) {
                reset(); nextNumber = value.nextNumber
                for (entry in value.values) {
                    let definition = FootnoteDefinition(entry.id, entry.content, number: entry.number)
                    for (offset in entry.references) { definition.references.add(offset) }
                    definitions[entry.id] = definition
                }
                for (node in value.renderTargets) { renderDefinitions[node.footnoteId] = node }
                return true
            }
        }
        return false
    }
}

private class FootnoteRegistryEntry {
    private let offsets: Array<Int64>
    public let id: String
    public let content: String
    public let number: Int64
    public FootnoteRegistryEntry(id: String, content: String, number: Int64, references: Array<Int64>) {
        this.id = id; this.content = content; this.number = number; offsets = references.clone()
    }
    public prop references: Array<Int64> { get() { return offsets.clone() } }
}
private class FootnoteRegistryPayload <: SessionStatePayload {
    private let captured: Array<FootnoteRegistryEntry>
    private let capturedTargets: Array<FootnoteDefinitionNode>
    public let nextNumber: Int64
    public FootnoteRegistryPayload(values: Array<FootnoteRegistryEntry>, nextNumber: Int64, targets: Array<FootnoteDefinitionNode>) {
        captured = values.clone(); this.nextNumber = nextNumber; capturedTargets = targets.clone()
    }
    public prop values: Array<FootnoteRegistryEntry> { get() { return captured.clone() } }
    // Read-only syntax links: restoring the registry changes index membership,
    // never mutates an already parsed definition or its children.
    public prop renderTargets: Array<FootnoteDefinitionNode> { get() { return capturedTargets.clone() } }
    public prop fingerprint: String {
        get() {
            let builder = StringBuilder()
            builder.append("footnote-registry.v1:${nextNumber}")
            for (value in captured) {
                builder.append(":${value.id.size}:${value.id}/${value.content.size}:${value.content}/${value.number}")
                for (offset in value.references) { builder.append("/${offset}") }
            }
            for (node in capturedTargets) { builder.append(":render/${node.id}/${node.footnoteId.size}:${node.footnoteId}") }
            return builder.toString()
        }
    }
    public func detachedCopy(): SessionStatePayload { return FootnoteRegistryPayload(captured, nextNumber, capturedTargets) }
}
