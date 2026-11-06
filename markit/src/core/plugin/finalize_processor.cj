package markit.core.plugin

import markit.core.editing.IncrementalParser
import markit.core.nodes.Node
import markit.core.session.{ParseSession, SessionSymbolTableStore}

public interface SessionFinalizeProcessor <: IncrementalParser {
    func process(session: ParseSession): Unit
}
public interface PostFinalizeProcessor <: IncrementalParser {
    func process(root: Node, tables: SessionSymbolTableStore): Unit
}

// Existing function registrations retain their original complete parse behavior.
class FunctionSessionFinalizeProcessor <: SessionFinalizeProcessor {
    public FunctionSessionFinalizeProcessor(private let action: (ParseSession) -> Unit) {}
    public func process(session: ParseSession): Unit { action(session) }
}
class FunctionPostFinalizeProcessor <: PostFinalizeProcessor {
    public FunctionPostFinalizeProcessor(private let action: (Node, SessionSymbolTableStore) -> Unit) {}
    public func process(root: Node, tables: SessionSymbolTableStore): Unit { action(root, tables) }
}
