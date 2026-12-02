package markit

import markit.bundles.StandardMarkdownBundle
import markit.config.HtmlConfig as GlobalHtmlConfig
import markit.core.block.{BlockDispatchTable, BlockTreeBuilder, BlockParsingKernel, BlockEditingFacet, ContinuationBlockDispatchTable, ParagraphBlockParser}
import markit.core.inline.{InlineParserEngine, InlineParser, InlineEditingFacet, ParagraphEditingInventoryBinding}
import markit.core.document.DocumentSnapshot
import markit.core.incremental.{IncrementalSession, IncrementalUpdate, DocumentEditingSession}
import markit.core.nodes.{Node, NodeCodec}
import markit.core.plugin.{Bundle, NodeBatchProcessor, NodeEmissionFilter, Plugin, PluginRegistry, PostFinalizeProcessor, SessionFinalizeProcessor}
import markit.core.editing.{IncrementalParser, IncrementalParseRequest, IncrementalParserFacet, EditableSourceVersion}
import markit.core.session.{ParagraphTermination, ParseOptions, ParseSession, SessionSymbolTableStore}
import markit.core.source.{SourceBuffer, SourceLine, SourceSpan, EditableRopeStore}
import std.collection.ArrayList
import std.io.InputStream

public class Markit {
    private var registry: PluginRegistry
    private var pendingDefaultStandardBundle: Bool = false
    private var runtimePlan: ?MarkitRuntimePlan = None

    public Markit(useStandard!: Bool = true) {
        registry = PluginRegistry()
        if (useStandard) {
            pendingDefaultStandardBundle = true
        }
    }

    public init(bundle: Bundle) {
        registry = PluginRegistry()
        registry.register(bundle)
    }

    public init(plugin: Plugin) {
        registry = PluginRegistry()
        registry.register(plugin)
    }

    public static func empty(): Markit {
        return Markit(useStandard: false)
    }

    public func use(plugin: Plugin): Markit {
        ensureDefaultBundleRegistered()
        registry.register(plugin)
        runtimePlan = None
        return this
    }

    public func use(bundle: Bundle): Markit {
        if (pendingDefaultStandardBundle && bundle.includesStandardMarkdown) {
            pendingDefaultStandardBundle = false
        } else {
            ensureDefaultBundleRegistered()
        }
        registry.register(bundle)
        runtimePlan = None
        return this
    }

    public func createSession(options!: ParseOptions = ParseOptions()): IncrementalSession {
        let plan = ensureRuntimePlan()
        let parseSession = createParserSession(plan, options, SourceBuffer(retentionMode: options.sourceRetentionMode))
        let incrementalSession = IncrementalSession(
            parseSession,
            plan.continuationDispatchTable,
            plan.blockDispatchTable,
            plan.paragraphBlockParsers,
            plan.nodeEmissionFilters,
            registry.createRenderRegistry(htmlConfig: GlobalHtmlConfig.snapshot())
        )
        for (processor in plan.postFinalizeProcessors) {
            incrementalSession.addPostFinalizeHook({ root, tables => processor.process(root, tables) })
        }
        for (processor in plan.sessionFinalizeProcessors) {
            incrementalSession.addSessionFinalizeHook({ session => processor.process(session) })
        }
        return incrementalSession
    }

    private func createParserSession(plan: MarkitRuntimePlan, options: ParseOptions,
        source: SourceBuffer, editing!: Bool = false): ParseSession {
        let parseSession = ParseSession(source, options, registry.createSymbolTables(checkpointEnabled: editing))
        parseSession.setInlineParser({
            session: ParseSession,
            text: String,
            span: SourceSpan =>
            plan.inlineParserEngine.parse(session, text, span)
        })
        parseSession.setInlineRangeParser({
            session: ParseSession,
            text: String,
            startByte: Int64,
            endByte: Int64,
            span: SourceSpan =>
            plan.inlineParserEngine.parseRange(session, text, startByte, endByte, span)
        })
        parseSession.setInlineUntilParser({ session: ParseSession, text: String, startByte: Int64,
            endByte: Int64, span: SourceSpan, stop: (Node) -> Bool =>
            plan.inlineParserEngine.parseUntil(session, text, startByte, endByte, span, stop)
        })
        parseSession.setDetachedBlockParser({ lines: ArrayList<SourceLine> =>
            var nodes = BlockTreeBuilder.parseLines(
                parseSession,
                plan.continuationDispatchTable,
                plan.blockDispatchTable,
                plan.paragraphBlockParsers,
                lines
            )
            for (processor in plan.nodeBatchProcessors) {
                nodes = processor.process(parseSession, nodes)
            }
            nodes
        }, sandboxedStates: editing, prefixParser: Some({ nextLine: () -> ?SourceLine, minimumEndByte: Int64 =>
            var nodes = BlockTreeBuilder.parsePrefix(parseSession, plan.continuationDispatchTable,
                plan.blockDispatchTable, plan.paragraphBlockParsers, nextLine, minimumEndByte)
            for (processor in plan.nodeBatchProcessors) { nodes = processor.process(parseSession, nodes) }
            nodes
        }))
        parseSession.setRegisteredBlockStartDetector({
            session: ParseSession,
            line: String =>
            for (parser in plan.continuationDispatchTable.candidatesFor(line)) {
                if (parser.tryStart(session, line).isSome()) {
                    return true
                }
            }
            if (editing) {
                for (parser in plan.blockDispatchTable.candidatesFor(line)) {
                    if (session.sandboxProbe({ => parser.tryParse(session, line).isSome() })) { return true }
                }
            }
            return false
        }, sandboxed: editing)
        parseSession.setParagraphNodeFactory({
            lines: ArrayList<SourceLine>,
            sourceSpan: SourceSpan,
            termination: ParagraphTermination =>
            if (plan.paragraphBlockParsers.isEmpty()) {
                let parts = ArrayList<String>()
                for (line in lines) {
                    parts.add(line.text)
                }
                parseSession.createNodeWithSpan(
                    "Paragraph",
                    sourceSpan,
                    literal: String.join(parts.toArray(), delimiter: "\n")
                )
            } else {
                plan.paragraphBlockParsers[0].finalize(parseSession, lines, sourceSpan, termination)
            }
        })
        return parseSession
    }

    // Parse an existing document and accept versioned edit batches. Use
    // createSession to append chunks to a stream that has an end of input.
    public func createEditingSession(documentId: String, text: String, codec: NodeCodec): DocumentEditingSession {
        return createEditingSession(documentId, EditableRopeStore(documentId, text: text), codec)
    }

    // An explicit grammar reinitialization may build a candidate on the exact
    // accepted source store. Its document/version acknowledgement is preserved;
    // the caller owns candidate publication and any required view resync.
    public func createEditingSession(documentId: String, source: EditableRopeStore, codec: NodeCodec): DocumentEditingSession {
        if (documentId != source.current.identity.documentId) {
            throw IllegalArgumentException("Editing source belongs to a different document")
        }
        let registered = ensureRuntimePlan()
        let inlineParsers = registry.inlineParsersForEditing()
        let leafParsers = registry.getLeafBlockParsers().toArray()
        let continuationParsers = registry.getContinuationBlockParsers().toArray()
        for (parser in continuationParsers) { parser.registerEditingCodecs(codec) }
        let paragraphs = ArrayList<ParagraphBlockParser>()
        for (parser in registered.paragraphBlockParsers) {
            paragraphs.add(if (let binding: ParagraphEditingInventoryBinding <- parser) {
                binding.bindEditingInventory(codec, inlineParsers, leafParsers, continuationParsers)
            } else { parser })
        }
        let plan = MarkitRuntimePlan(registered.continuationDispatchTable, registered.blockDispatchTable,
            registered.inlineParserEngine, paragraphs, registered.nodeBatchProcessors,
            registered.nodeEmissionFilters, registered.sessionFinalizeProcessors, registered.postFinalizeProcessors)
        let providers = ArrayList<BlockEditingFacet>(); let hooks = ArrayList<IncrementalParser>()
        let defaults = ArrayList<IncrementalParser>(); let parsers = ArrayList<IncrementalParser>()
        for (parser in continuationParsers) { parsers.add(parser) }
        for (parser in leafParsers) { parsers.add(parser) }
        for (parser in paragraphs) { parsers.add(parser) }
        for (parser in parsers) {
            let implementation = parser.parseIncremental(IncrementalParseRequest<?BlockEditingFacet>(
                { => None }, { facet: IncrementalParserFacet => facet as BlockEditingFacet }))
            if (let Some(facet) <- implementation) {
                var seen = false
                for (existing in providers) {
                    if (refEq((existing as Object).getOrThrow(), (facet as Object).getOrThrow())) { seen = true }
                }
                if (!seen) { providers.add(facet); hooks.add(parser) }
            } else { defaults.add(parser) }
        }
        let inlineExports = ArrayList<InlineEditingFacet>()
        let inlineBindings = ArrayList<(InlineParser, InlineEditingFacet, String)>()
        let inlineFacetProbe = IncrementalParseRequest<?InlineEditingFacet>(
            { => None }, { facet: IncrementalParserFacet => facet as InlineEditingFacet })
        for (parser in inlineParsers) {
            let local = parser.parseIncremental(inlineFacetProbe)
            if (let Some(facet) <- local) {
                inlineBindings.add((parser, facet, facet.grammarVersion))
                var seen = false
                for (existing in inlineExports) {
                    if (refEq((existing as Object).getOrThrow(), (facet as Object).getOrThrow())) { seen = true }
                }
                if (!seen) { inlineExports.add(facet) }
            } else { defaults.add(parser) }
        }
        // A plugin can register only a processor. Its default hook still means
        // the original complete pipeline; parser overrides cannot hide it.
        let registeredFacets = ArrayList<IncrementalParserFacet>()
        for (facet in providers) { registeredFacets.add(facet) }
        for (facet in inlineExports) { registeredFacets.add(facet) }
        let postExports = ArrayList<IncrementalParserFacet>()
        let processors = ArrayList<(IncrementalParser, Bool)>()
        for (processor in plan.nodeBatchProcessors) { processors.add((processor, false)) }
        for (processor in plan.nodeEmissionFilters) { processors.add((processor, false)) }
        for (processor in plan.sessionFinalizeProcessors) { processors.add((processor, false)) }
        for (processor in plan.postFinalizeProcessors) { processors.add((processor, true)) }
        for ((processor, postFinalize) in processors) {
            let local = processor.parseIncremental(IncrementalParseRequest<?IncrementalParserFacet>(
                { => None }, { facet => Some(facet) }))
            if (local.isNone()) { defaults.add(processor); continue }
            let facet = local.getOrThrow()
            if (postFinalize) {
                var registered = false
                for (parserFacet in registeredFacets) {
                    if (refEq((facet as Object).getOrThrow(), (parserFacet as Object).getOrThrow())) { registered = true }
                }
                for (existing in postExports) {
                    if (refEq((facet as Object).getOrThrow(), (existing as Object).getOrThrow())) { registered = true }
                }
                if (!registered) { postExports.add(facet) }
            }
            if (let block: BlockEditingFacet <- facet) {
                var seen = false
                for (existing in providers) {
                    if (refEq((existing as Object).getOrThrow(), (block as Object).getOrThrow())) { seen = true }
                }
                if (!seen) { providers.add(block); hooks.add(processor) }
            } else if (let inline: InlineEditingFacet <- facet) {
                var seen = false
                for (existing in inlineExports) {
                    if (refEq((existing as Object).getOrThrow(), (inline as Object).getOrThrow())) { seen = true }
                }
                if (!seen) { inlineExports.add(inline) }
            } else { throw IllegalArgumentException("Processor hook returned an invalid execution facet") }
        }
        let frozenInlineBindings = inlineBindings.toArray()
        let parser = createParserSession(plan, ParseOptions(emitHtmlFragments: false, emitPreview: false),
            SourceBuffer(editableSource: Some(source.current)), editing: true)
        parser.root.attachRenderHooks(registry.createRenderRegistry(htmlConfig: GlobalHtmlConfig.snapshot()))
        return DocumentEditingSession(source, parser,
            { session: ParseSession => BlockParsingKernel(session, plan.continuationDispatchTable,
                plan.blockDispatchTable, plan.paragraphBlockParsers, trimNormalizedSpan: false) },
            providers.toArray(), codec, parserHooks: hooks.toArray(), defaultHooks: defaults.toArray(), inlineExportProviders: inlineExports.toArray(),
            postExportFacets: postExports.toArray(),
            validateExecution: Some({ =>
                for ((hook, expected, version) in frozenInlineBindings) {
                    let current = hook.parseIncremental(inlineFacetProbe)
                    if (current.isNone() || !refEq((current.getOrThrow() as Object).getOrThrow(), (expected as Object).getOrThrow()) ||
                        current.getOrThrow().grammarVersion != version) {
                        throw IllegalArgumentException("Inline execution identity changed")
                    }
                }
            }),
            fullParser: Some({ version: EditableSourceVersion => this.parse(version.sliceBytes(0, version.byteLength)).snapshot }))
    }

    public func parse(markdown: String): ParseOutput {
        let session = createSession(options: batchParseOptions())
        session.feed(markdown)
        let finalUpdate = session.finalize()
        return ParseOutput(session.snapshot(), finalUpdate, session.symbolTables(), session.renderer())
    }

    public func parse(input: InputStream): ParseOutput {
        let session = createSession(options: batchParseOptions())
        var buffer = Array<Byte>(8192, repeat: 0)

        while (true) {
            let readLen = input.read(buffer)
            if (readLen == 0) {
                break
            }
            session.feedBytes(buffer.slice(0, readLen))
        }

        let finalUpdate = session.finalize()
        return ParseOutput(session.snapshot(), finalUpdate, session.symbolTables(), session.renderer())
    }

    public func renderHtml(markdown: String): String {
        let session = createSession(options: batchParseOptions())
        session.feed(markdown)
        session.finalize()
        return session.toHtml()
    }

    public func parseWithCallbacks(markdown: String, callbacks: ParseCallbacks): ParseOutput {
        let session = createSession()
        let update = session.feed(markdown)
        dispatchUpdate(callbacks, update)

        let finalUpdate = session.finalize()
        dispatchUpdate(callbacks, finalUpdate)
        let snapshot = session.snapshot()
        callbacks.onFinalize(snapshot)
        return ParseOutput(snapshot, finalUpdate, session.symbolTables(), session.renderer())
    }

    public func parseWithCallbacks(input: InputStream, callbacks: ParseCallbacks): ParseOutput {
        let session = createSession()
        var buffer = Array<Byte>(8192, repeat: 0)

        while (true) {
            let readLen = input.read(buffer)
            if (readLen == 0) {
                break
            }
            let update = session.feedBytes(buffer.slice(0, readLen))
            dispatchUpdate(callbacks, update)
        }

        let finalUpdate = session.finalize()
        dispatchUpdate(callbacks, finalUpdate)
        let snapshot = session.snapshot()
        callbacks.onFinalize(snapshot)
        return ParseOutput(snapshot, finalUpdate, session.symbolTables(), session.renderer())
    }

    private func dispatchUpdate(callbacks: ParseCallbacks, update: IncrementalUpdate): Unit {
        callbacks.onUpdate(update)
        for (node in update.sealedBlocks) {
            callbacks.onBlockSealed(node)
        }
        for (fragment in update.emittedHtmlFragments) {
            callbacks.onHtmlFragment(fragment)
        }
        for (patch in update.astPatches) {
            callbacks.onAstPatch(patch)
        }
        callbacks.onTailChanged(update.pendingTailState)
    }

    private func ensureDefaultBundleRegistered(): Unit {
        if (!pendingDefaultStandardBundle) {
            return
        }
        registry.register(StandardMarkdownBundle())
        pendingDefaultStandardBundle = false
    }

    private func batchParseOptions(): ParseOptions {
        return ParseOptions(emitHtmlFragments: false, emitPreview: false)
    }

    private func ensureRuntimePlan(): MarkitRuntimePlan {
        match (runtimePlan) {
            case Some(plan) => return plan
            case None =>
                ensureDefaultBundleRegistered()
                let plan = MarkitRuntimePlan(
                    registry.createContinuationBlockDispatchTable(),
                    registry.createBlockDispatchTable(),
                    InlineParserEngine(registry.createInlineDispatchTable()),
                    registry.getParagraphBlockParsers(),
                    registry.getNodeBatchProcessors(),
                    registry.getNodeEmissionFilters(),
                    registry.getSessionFinalizeProcessors(),
                    registry.getPostFinalizeProcessors()
                )
                runtimePlan = Some(plan)
                return plan
        }
    }
}

class MarkitRuntimePlan {
    let continuationDispatchTable: ContinuationBlockDispatchTable
    let blockDispatchTable: BlockDispatchTable
    let inlineParserEngine: InlineParserEngine
    let paragraphBlockParsers: ArrayList<ParagraphBlockParser>
    let nodeBatchProcessors: ArrayList<NodeBatchProcessor>
    let nodeEmissionFilters: ArrayList<NodeEmissionFilter>
    let sessionFinalizeProcessors: ArrayList<SessionFinalizeProcessor>
    let postFinalizeProcessors: ArrayList<PostFinalizeProcessor>

    MarkitRuntimePlan(
        continuationDispatchTable: ContinuationBlockDispatchTable,
        blockDispatchTable: BlockDispatchTable,
        inlineParserEngine: InlineParserEngine,
        paragraphBlockParsers: ArrayList<ParagraphBlockParser>,
        nodeBatchProcessors: ArrayList<NodeBatchProcessor>,
        nodeEmissionFilters: ArrayList<NodeEmissionFilter>,
        sessionFinalizeProcessors: ArrayList<SessionFinalizeProcessor>,
        postFinalizeProcessors: ArrayList<PostFinalizeProcessor>
    ) {
        this.continuationDispatchTable = continuationDispatchTable
        this.blockDispatchTable = blockDispatchTable
        this.inlineParserEngine = inlineParserEngine
        this.paragraphBlockParsers = paragraphBlockParsers
        this.nodeBatchProcessors = nodeBatchProcessors
        this.nodeEmissionFilters = nodeEmissionFilters
        this.sessionFinalizeProcessors = sessionFinalizeProcessors
        this.postFinalizeProcessors = postFinalizeProcessors
    }
}
