package markit.core.nodes

// Immutable provider state bound to one completed syntax/effects snapshot.
// This runs only at an explicit mutable export boundary, never during parsing.
// Implementations may visit the exported graph; they must not retain it or a
// mutable ParseSession, nor retain the previous projection object after deriving.
public interface NodeExportProjection {
    prop owner: String
    func project(root: Node): Unit
    // A selected semantic view may change the detached export root's type.
    // Existing projections continue to mutate their original root.
    func projectNode(root: Node): Node { project(root); return root }
    // IDs whose rendered headers changed without a source-tree patch.
    // The immutable snapshot binding owns this publication's delta only.
    func renderingChanges(): Array<Int64> { return [] }
}
