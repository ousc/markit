package markit.plugins.standard.block.fenced_code_block

import std.collection.{ArrayList, HashSet}
import codehl.{LanguageAlias, LanguageRegistration}
import markit.core.block.{BlockEditingContext, BlockPayloadUpdate}
import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot}
import markit.core.nodes.{RawSyntaxNode, MaterializableNodePayload}
import markit.core.editing.{OwnedEffectPayload, OwnedSemanticEffect}

private let fenceConfigurationKey = "standard.fence.configuration"

private func copyFenceConfiguration(value: FencedCodeBlockConfig): FencedCodeBlockConfig {
    return FencedCodeBlockConfig(enableGroup: value.enableGroup, theme: value.theme,
        lightTheme: value.lightTheme, darkTheme: value.darkTheme, enableCodehl: value.enableCodehl,
        enableMermaid: value.enableMermaid, targetLanguage: value.targetLanguage,
        codehlGrammarDirs: value.codehlGrammarDirs.clone(), codehlThemeDirs: value.codehlThemeDirs.clone(),
        codehlLanguages: Array<LanguageRegistration>(value.codehlLanguages.size, { at =>
            let language = value.codehlLanguages[at]
            LanguageRegistration(language.language, language.grammar, aliases: language.aliases.clone())
        }), codehlAliases: Array<LanguageAlias>(value.codehlAliases.size, { at =>
            let alias = value.codehlAliases[at]; LanguageAlias(alias.alias, alias.language)
        }), autoAnchor: value.autoAnchor)
}

private class FenceConfigurationValue <: OwnedEffectPayload {
    let config: FencedCodeBlockConfig
    FenceConfigurationValue(value: FencedCodeBlockConfig) { config = copyFenceConfiguration(value) }
    public func cloneEffectPayload(): OwnedEffectPayload { return FenceConfigurationValue(config) }
}

// Reads the current document fact after checkpoint restoration. Full and
// stream parsing have no editing context and retain their constructor config.
func currentFenceConfiguration(context: BlockEditingContext, fallback: FencedCodeBlockConfig): FencedCodeBlockConfig {
    if (let Some(effect) <- context.effects.peek(fenceConfigurationKey)) {
        if (let value: FenceConfigurationValue <- effect.payload) { return value.config }
    }
    return fallback
}

private func sameFenceConfiguration(left: FencedCodeBlockConfig, right: FencedCodeBlockConfig): Bool {
    return left.enableGroup == right.enableGroup && left.enableCodehl == right.enableCodehl &&
        left.enableMermaid == right.enableMermaid && left.targetLanguage == right.targetLanguage &&
        left.autoAnchor == right.autoAnchor &&
        FencedCodeBlockCodehlRenderer.grammarConfigurationKey(left) == FencedCodeBlockCodehlRenderer.grammarConfigurationKey(right) &&
        FencedCodeBlockCodehlRenderer.styleConfigurationKey(left) == FencedCodeBlockCodehlRenderer.styleConfigurationKey(right)
}

// An explicit configuration request may visit all current raw headers, including
// selected and inactive owned references. It never reads a fence literal,
// invokes a grammar, or builds a legacy document. Ordinary edits do not use it.
public func setFencedCodeConfiguration(session: DocumentEditingSession,
    config: FencedCodeBlockConfig): EditingDocumentSnapshot {
    let next = copyFenceConfiguration(config)
    return session.publishSemanticChanges(session.versions.sourceVersion, { context =>
        let previous = context.effects.peek(fenceConfigurationKey)
        let owner = previous.map({ value => value.ownerId }) ?? context.session.allocateNodeId()
        context.effects.replay(owner, [OwnedSemanticEffect(owner, fenceConfigurationKey, FenceConfigurationValue(next), 0)])
        let tree = context.previous.getOrThrow()
        let pending = ArrayList<RawSyntaxNode>(); pending.add((tree.root as RawSyntaxNode).getOrThrow())
        let visited = HashSet<Int64>(); let updates = ArrayList<BlockPayloadUpdate>()
        while (!pending.isEmpty()) {
            let node = pending.remove(at: pending.size - 1)
            if (!visited.add(node.identity.nodeId)) { continue }
            if (let payload: FencePayload <- node.payload) {
                if (!sameFenceConfiguration(payload.config, next)) {
                    updates.add(BlockPayloadUpdate(payload.withConfiguration(next), node.identity.nodeId))
                }
            }
            for (at in 0..node.childCount) { pending.add(node.childAt(at)) }
            if (let payload: MaterializableNodePayload <- node.payload) {
                for (id in payload.references()) { if (let Some(reference) <- tree.raw(id)) { pending.add(reference) } }
            }
        }
        updates.toArray()
    })
}
