package markit_kit.workspace.discovery

import std.collection.{ArrayList, HashMap, HashSet}
import std.fs.{Path, Directory}
import seajson.*
import markit.Markit
import markit.bundles.GFMBundle
import markit.core.nodes.Node
import markit.plugins.standard.inline.link.LinkNode
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockConfig
import markit_kit.config.ConfigLoader
import markit_kit.utils.FileHandler

public class WorkspaceDiscovery {
    public static func discover(roots: Array<String>,
        readText!: (String) -> String = { file: String => FileHandler.readFileContent(file) }): Array<DiscoveredProject> {
        let result = ArrayList<DiscoveredProject>(); let seen = HashSet<String>()
        for (rawRoot in roots) {
            let root = discoveryPath(rawRoot); let paths = ArrayList<String>(); collectConfigs(root, paths)
            for (project in projectsFromKnownConfigPaths(root, paths.toArray(), readText)) {
                // The first root retains the identity of an overlapping project.
                if (seen.add(discoveryPathKey(project.configPath))) { result.add(project) }
            }
        }
        return result.toArray()
    }
    // Re-read an existing project's known variants without enumerating any
    // directory. File creation/rename remains an explicit discover operation.
    public static func refresh(project: DiscoveredProject,
        readText!: (String) -> String = { file: String => FileHandler.readFileContent(file) }): DiscoveredProject {
        let paths = Array<String>(project.variants.size, { at => project.variants[at].configPath })
        for (candidate in projectsFromKnownConfigPaths(project.workspaceRoot, paths, readText)) {
            if (discoveryPathKey(candidate.directory) == discoveryPathKey(project.directory)) {
                return DiscoveredProject(project.workspaceRoot, candidate.directory, candidate.configPath, project.id,
                    candidate.title, candidate.languages, candidate.variants)
            }
        }
        throw IllegalArgumentException("Known configuration variants no longer describe a website preview project")
    }
    public static func owners(projects: Array<DiscoveredProject>, file: String,
        readText!: (String) -> String = { source: String => FileHandler.readFileContent(source) }): Array<DiscoveredProject> {
        let result = ArrayList<DiscoveredProject>(); var best: Int64 = 0
        for (project in projects) {
            let score = membership(project, discoveryPath(file), readText)
            if (score > best) { result.clear(); result.add(project); best = score }
            else if (score > 0 && score == best) { result.add(project) }
        }
        return result.toArray()
    }
}

// Shared original parser, config ordering and metadata aggregation. Discovery
// supplies enumerated paths; a known project refresh supplies only its variants.
private func projectsFromKnownConfigPaths(root: String, paths: Array<String>,
    readText: (String) -> String): Array<DiscoveredProject> {
    let result = ArrayList<DiscoveredProject>()
    let ordered = paths.clone(); orderConfigPaths(ordered)
    let groups = HashMap<String, ArrayList<DiscoveredVariant>>(); let directories = ArrayList<String>()
    let titles = HashMap<String, String>(); let languageChoices = HashMap<String, Array<String>>()
    for (file in ordered) {
        try {
            let content = readText(file)
            let input = if (content.startsWith("\u{FEFF}")) { content[3..] } else { content }
            let json = parseJson(input)
            match (jsonField(json, "summary")) { case Some(JsonArrVal(_)) => (); case _ => continue }
            let format = jsonFieldString(json, "format") ?? ""
            if (!format.isEmpty() && format != "website") { continue }
            let config = ConfigLoader.fromContent(content); let directory = Path(file).parent.toString()
            titles[file] = jsonFieldString(json, "title") ?? ""
            let choices = ArrayList<String>()
            let settings = jsonFieldObj(json, "i18n")
            let defaultLanguage = settings.flatMap({ value => jsonFieldString(value, "default") }) ?? "zh"
            addLanguage(choices, defaultLanguage)
            addLanguage(choices, settings.flatMap({ value => jsonFieldString(value, "target") }) ?? defaultLanguage)
            if (let Some(labels) <- settings.flatMap({ value => jsonFieldObj(value, "summary") })) {
                for (language in jsonKeys(labels)) { addLanguage(choices, language) }
            }
            languageChoices[file] = choices.toArray()
            let key = discoveryPathKey(directory)
            if (!groups.contains(key)) { groups[key] = ArrayList<DiscoveredVariant>(); directories.add(key) }
            groups[key].add(DiscoveredVariant(file, config))
        } catch (_: Exception) { continue }
    }
    for (directory in directories) {
        let variants = groups[directory].toArray(); let base = variants[0]
        let languages = ArrayList<String>()
        for (variant in variants) {
            for (language in languageChoices[variant.configPath]) { addLanguage(languages, language) }
        }
        let parent = Path(base.configPath).parent.toString()
        result.add(DiscoveredProject(root, parent, base.configPath, discoveryRelative(root, base.configPath),
            if (titles[base.configPath].isEmpty()) { Path(parent).fileName } else { titles[base.configPath] }, languages.toArray(), variants))
    }
    return result.toArray()
}
private func collectConfigs(root: String, result: ArrayList<String>): Unit {
    for (entry in Directory.readFrom(Path(root))) {
        if (excludedDirectory(entry.name) || entry.isSymbolicLink()) { continue }
        if (entry.isDirectory()) { collectConfigs(entry.path.toString(), result) }
        else if (entry.isRegular() && isProjectConfig(entry.name)) { result.add(discoveryPath(entry.path.toString())) }
    }
}
private func excludedDirectory(name: String): Bool {
    for (excluded in [".git", ".hg", ".svn", "node_modules", "target", "dist", "tmp", "temp", ".cache", ".codex", ".agents"]) {
        if (name == excluded) { return true }
    }
    return false
}
private func isProjectConfig(name: String): Bool {
    let value = name.toAsciiLower()
    if (value == "markit.json") { return true }
    if (!value.startsWith("markit.") || !value.endsWith(".json") || value.size <= 12) { return false }
    for (at in 7..value.size - 5) {
        let byte = value[at]
        if (!((byte >= b'a' && byte <= b'z') || (byte >= b'0' && byte <= b'9') || byte == b'_' || byte == b'-')) { return false }
    }
    return true
}
private func orderConfigPaths(paths: Array<String>): Unit {
    for (at in 1..paths.size) {
        let item = paths[at]; var cursor = at
        while (cursor > 0 && configPathBefore(item, paths[cursor - 1])) { paths[cursor] = paths[cursor - 1]; cursor -= 1 }
        paths[cursor] = item
    }
}
private func configPathBefore(a: String, b: String): Bool {
    let first = Path(a); let second = Path(b)
    if (first.parent.toString() == second.parent.toString()) {
        if (first.fileName == "markit.json" && second.fileName != "markit.json") { return true }
        if (first.fileName != "markit.json" && second.fileName == "markit.json") { return false }
    }
    return a < b
}
private func addLanguage(values: ArrayList<String>, language: String): Unit {
    if (!values.contains(language)) { values.add(language) }
}
private func membership(project: DiscoveredProject, file: String, readText: (String) -> String): Int64 {
    if (!discoveryInside(project.workspaceRoot, file)) { return 0 }
    var score: Int64 = 0
    for (variant in project.variants) {
        let input = discoveryResolve(Path(variant.configPath).parent.toString(),
            if (variant.config.i18n.routePrefix.isEmpty()) { "." } else { variant.config.i18n.routePrefix })
        for (entry in variant.config.summary) {
            if (entry.file.isEmpty()) { continue }
            let summary = discoveryResolve(input, entry.file)
            if (!discoveryInside(project.workspaceRoot, summary)) { continue }
            if (discoveryPathKey(summary) == discoveryPathKey(file)) { return 100 }
            var text: String
            try { text = readText(summary) } catch (_: Exception) { continue }
            for (link in summaryLinks(text)) {
                if (discoveryPathKey(discoveryResolve(input, link)) == discoveryPathKey(file)) { return 90 }
            }
            if (entry.showDrafts && discoveryInside(input, file)) {
                let candidate = 10 + discoverySlash(input).split("/").size
                if (candidate > score) { score = candidate }
            }
        }
    }
    return score
}
private func summaryLinks(content: String): Array<String> {
    let stop = content.indexOf("<!-- homepage -->") ?? content.size
    let grammar = Markit(GFMBundle(fencedCodeBlockConfig: FencedCodeBlockConfig(enableCodehl: false)))
    let root = grammar.parse(content[..stop]).root(); let result = ArrayList<String>()
    collectSummaryLinks(root, result); return result.toArray()
}
private func collectSummaryLinks(node: Node, result: ArrayList<String>): Unit {
    if (let link: LinkNode <- node) {
        if (let Some(target) <- localMarkdownTarget(link.url)) { result.add(target) }
    }
    for (child in node.children) { collectSummaryLinks(child, result) }
}
private func localMarkdownTarget(url: String): ?String {
    if (url.startsWith("//")) { return None }
    if (let Some(colon) <- url.indexOf(":")) {
        if (colon > 0 && asciiLetter(url[0])) {
            var scheme = true
            for (at in 1..colon) {
                let byte = url[at]
                if (!(asciiLetter(byte) || (byte >= b'0' && byte <= b'9') || byte == b'+' || byte == b'.' || byte == b'-')) { scheme = false; break }
            }
            if (scheme) { return None }
        }
    }
    var end = url.size
    if (let Some(at) <- url.indexOf("#")) { end = at }
    if (let Some(at) <- url.indexOf("?")) { if (at < end) { end = at } }
    let bytes = ArrayList<Byte>(); var at: Int64 = 0
    while (at < end) {
        if (url[at] == b'%') {
            if (at + 2 >= end) { return None }
            let first = hexDigit(url[at + 1]); let second = hexDigit(url[at + 2])
            if (first < 0 || second < 0) { return None }
            bytes.add(UInt8(first * 16 + second)); at += 3
        } else { bytes.add(url[at]); at += 1 }
    }
    try {
        let target = String.fromUtf8(bytes.toArray()); let lower = target.toAsciiLower()
        return if (lower.endsWith(".md") || lower.endsWith(".markdown")) { Some(target) } else { Option<String>.None }
    } catch (_: Exception) { return None }
}
private func asciiLetter(byte: Byte): Bool { return (byte >= b'a' && byte <= b'z') || (byte >= b'A' && byte <= b'Z') }
private func hexDigit(byte: Byte): Int64 {
    if (byte >= b'0' && byte <= b'9') { return Int64(byte - b'0') }
    if (byte >= b'a' && byte <= b'f') { return Int64(byte - b'a') + 10 }
    if (byte >= b'A' && byte <= b'F') { return Int64(byte - b'A') + 10 }
    return -1
}
