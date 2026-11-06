package markit.core.editing

// One executable dispatch point. The default calls the original parser path;
// an override supplies its local implementation without a separate opt-in flag.
public interface IncrementalParser {
    func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseFull() }
}

public class IncrementalParseRequest<T> {
    private let full: () -> T
    private let local: (IncrementalParserFacet) -> T
    public let context: ?IncrementalParserContext
    public let source: ?EditableSourceVersion
    public let node: ?PersistentSyntaxNode
    public let startByte: Int64
    public let oldEndByte: Int64
    public let newEndByte: Int64
    public IncrementalParseRequest(full: () -> T, local: (IncrementalParserFacet) -> T,
        context!: ?IncrementalParserContext = None, source!: ?EditableSourceVersion = None,
        node!: ?PersistentSyntaxNode = None, startByte!: Int64 = -1,
        oldEndByte!: Int64 = -1, newEndByte!: Int64 = -1) {
        this.full = full; this.local = local; this.context = context; this.source = source; this.node = node
        this.startByte = startByte; this.oldEndByte = oldEndByte; this.newEndByte = newEndByte
    }
    public func parseFull(): T { return full() }
    public func parseWith(facet: IncrementalParserFacet): T { return local(facet) }
}
