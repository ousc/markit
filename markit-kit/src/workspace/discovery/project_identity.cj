package markit_kit.workspace.discovery

import std.fs.Path
import std.env.getWorkingDirectory
import markit_kit.config.MarkitConfig

public class DiscoveredVariant {
    public DiscoveredVariant(public let configPath: String, public let config: MarkitConfig) {}
}
public class DiscoveredProject {
    public let workspaceRoot: String
    public let directory: String
    public let configPath: String
    public let id: String
    public let title: String
    public let languages: Array<String>
    public let variants: Array<DiscoveredVariant>
    public prop key: String { get() { return discoveryPathKey(workspaceRoot) + "\n" + id } }
    public DiscoveredProject(workspaceRoot: String, directory: String, configPath: String,
        id: String, title: String, languages: Array<String>, variants: Array<DiscoveredVariant>) {
        this.workspaceRoot = workspaceRoot; this.directory = directory; this.configPath = configPath
        this.id = id; this.title = title; this.languages = languages.clone(); this.variants = variants.clone()
    }
}
internal func discoveryPath(value: String): String {
    let path = Path(value)
    return (if (path.isAbsolute()) { path } else { getWorkingDirectory().join(path) }).normalize().toString()
}
internal func discoverySlash(value: String): String { return value.replace("\\", "/") }
internal func discoveryPathKey(value: String): String {
    let text = discoverySlash(discoveryPath(value))
    return if (text.size > 1 && text[1] == b':') { text.toAsciiLower() } else { text }
}
internal func discoveryInside(root: String, file: String): Bool {
    let first = discoveryPathKey(root); let second = discoveryPathKey(file)
    return second == first || second.startsWith(if (first.endsWith("/")) { first } else { first + "/" })
}
internal func discoveryResolve(root: String, relative: String): String {
    return if (Path(relative).isAbsolute()) { discoveryPath(relative) } else { discoveryPath(Path(root).join(relative).toString()) }
}
internal func discoveryRelative(root: String, file: String): String {
    if (!discoveryInside(root, file)) { throw IllegalArgumentException("Project identity must be inside its workspace root") }
    let a = discoverySlash(discoveryPath(root)); let b = discoverySlash(discoveryPath(file))
    if (discoveryPathKey(root) == discoveryPathKey(file)) { return "" }
    let offset = a.size + if (a.endsWith("/")) { 0 } else { 1 }
    return b[offset..]
}
