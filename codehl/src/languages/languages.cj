package codehl.languages

import std.collection.{ArrayList, HashMap, HashSet}
import std.fs.*
import std.sort.sort
import std.sync.Mutex
import codehl.grammar.{Grammar, GrammarLoader}
import seajson.*

public class LanguageRegistration {

    public LanguageRegistration(public let language: String, public let grammar: String, public let aliases!: Array<String> = []) {}
}

public class LanguageAlias {

    public LanguageAlias(public let alias: String, public let language: String) {}
}

public class LanguageRegistry {
    private let builtInGrammarDirs: Array<String>
    private let userGrammarDirs: Array<String>
    private let grammarCache: HashMap<String, Grammar>
    private let tokenizerCache: HashMap<String, CodeTokenizer>
    private let registryLock = Mutex()
    private let customGrammars: HashMap<String, String>
    private let customAliases: HashMap<String, String>
    private let customLanguageIds: HashMap<String, Array<String>>
    private let discoveredGrammars: HashMap<String, String>
    private let discoveredScopes: HashMap<String, String>
    private var grammarDiscoveryScanned: Bool

    public LanguageRegistry(
        grammarDir!: String = "assets/grammars",
        grammarDirs!: Array<String> = [],
        languages!: Array<LanguageRegistration> = [],
        aliases!: Array<LanguageAlias> = []
    ) {
        this.builtInGrammarDirs = if (grammarDir.trimAscii().isEmpty()) { [] } else { [grammarDir] }
        this.userGrammarDirs = grammarDirs
        this.grammarCache = HashMap<String, Grammar>()
        this.tokenizerCache = HashMap<String, CodeTokenizer>()
        this.customGrammars = HashMap<String, String>()
        this.customAliases = HashMap<String, String>()
        this.customLanguageIds = HashMap<String, Array<String>>()
        this.discoveredGrammars = HashMap<String, String>()
        this.discoveredScopes = HashMap<String, String>()
        this.grammarDiscoveryScanned = false

        for (registration in languages) {
            let language = normalizeRawLanguage(registration.language)
            if (language.isEmpty() || registration.grammar.trimAscii().isEmpty()) {
                continue
            }
            this.customGrammars[language] = registration.grammar.trimAscii()
            let ids = ArrayList<String>()
            ids.add(language)
            for (alias in registration.aliases) {
                let normalizedAlias = normalizeRawLanguage(alias)
                if (!normalizedAlias.isEmpty()) {
                    this.customAliases[normalizedAlias] = language
                    if (!ids.contains(normalizedAlias)) {
                        ids.add(normalizedAlias)
                    }
                }
            }
            this.customLanguageIds[language] = ids.toArray()
        }

        for (alias in aliases) {
            let normalizedAlias = normalizeRawLanguage(alias.alias)
            let normalizedLanguage = normalizeRawLanguage(alias.language)
            if (!normalizedAlias.isEmpty() && !normalizedLanguage.isEmpty()) {
                this.customAliases[normalizedAlias] = normalizedLanguage
            }
        }
    }

    public func findTokenizer(lang: String): ?CodeTokenizer {
        synchronized(registryLock) {
            return findTokenizerLocked(lang)
        }
    }

    private func findTokenizerLocked(lang: String): ?CodeTokenizer {
        let normalized = normalizeConfiguredLanguage(lang)
        match (tokenizerCache.get(normalized)) {
            case Some(tokenizer) => return Some(tokenizer)
            case None => ()
        }
        let path = match (customGrammars.get(normalized)) {
            case Some(fileName) => resolveGrammarPath(fileName)
            case None => discoverGrammarFile(normalized) ?? ""
        }
        if (let Some(grammar) <- loadGrammarAt(path, grammarCache)) {
            let tokenizer = GrammarTokenizer(grammar, languageIdsForConfigured(normalized), externalLookup(grammar.scopeName))
            tokenizerCache[normalized] = tokenizer
            return Some(tokenizer)
        }
        return None
    }

    public func normalizeConfiguredLanguage(lang: String): String {
        let raw = normalizeRawLanguage(lang)
        match (customAliases.get(raw)) {
            case Some(language) => return normalizeRawLanguage(language)
            case None => return normalizeLanguage(raw)
        }
    }

    public static func normalizeLanguage(lang: String): String {
        let lower = normalizeRawLanguage(lang)
        return match (lower) {
            case "" => "plain"
            case "text" => "plain"
            case "txt" => "plain"
            case "plaintext" => "plain"
            case "bat" => "batchfile"
            case "cmd" => "batchfile"
            case "coffee" => "coffeescript"
            case "cc" => "cpp"
            case "cxx" => "cpp"
            case "c++" => "cpp"
            case "h" => "c"
            case "hpp" => "cpp"
            case "cu" => "cuda-cpp"
            case "cs" => "csharp"
            case "cj" => "cangjie"
            case "dockerfile" => "docker"
            case "env" => "dotenv"
            case "fs" => "fsharp"
            case "fsx" => "fsharp"
            case "gitignore" => "ignore"
            case "hbs" => "handlebars"
            case "handlebars" => "handlebars"
            case "js" => "javascript"
            case "mjs" => "javascript"
            case "cjs" => "javascript"
            case "jsx" => "javascriptreact"
            case "tex" => "latex"
            case "bib" => "bibtex"
            case "mk" => "make"
            case "makefile" => "make"
            case "sh" => "bash"
            case "shell" => "bash"
            case "shellscript" => "bash"
            case "zsh" => "bash"
            case "fish" => "bash"
            case "ksh" => "bash"
            case "md" => "markdown"
            case "objc" => "objective-c"
            case "objcpp" => "objective-cpp"
            case "ps1" => "powershell"
            case "py" => "python"
            case "python3" => "python"
            case "rb" => "ruby"
            case "rs" => "rust"
            case "rst" => "restructuredtext"
            case "ts" => "typescript"
            case "tsx" => "typescriptreact"
            case "vbnet" => "vb"
            case "antlr" => "antlr4"
            case "g4" => "antlr4"
            case "yml" => "yaml"
            case _ => lower
        }
    }

    private static func normalizeRawLanguage(lang: String): String {
        return lang.trimAscii().toAsciiLower()
    }

    private static func loadGrammarAt(path: String, cache: HashMap<String, Grammar>): ?Grammar {
        if (path.isEmpty()) {
            return None
        }
        if (let Some(grammar) <- cache.get(path)) { return Some(grammar) }
        try {
            let json = String.fromUtf8(File.readFrom(Path(path)))
            let grammar = GrammarLoader().loadFromJson(json)
            cache[path] = grammar
            return Some(grammar)
        } catch (_: Exception) {
            return None
        }
    }

    private func externalLookup(rootScope: String): (String) -> ?Grammar {
        ensureGrammarDiscovery()
        let paths = discoveredScopes
        let rules = grammarCache
        let lock = registryLock
        let resolved = HashMap<String, ?Grammar>()
        return { scope =>
            if (scope == rootScope) { return None }
            if (let Some(cached) <- resolved.get(scope)) { return cached }
            let grammar = LanguageRegistry.resolveExternalGrammar(scope, paths, rules, lock)
            resolved[scope] = grammar
            return grammar
        }
    }

    private static func resolveExternalGrammar(scope: String, paths: HashMap<String, String>,
        rules: HashMap<String, Grammar>, lock: Mutex): ?Grammar {
        if (let Some(path) <- paths.get(scope)) {
            synchronized(lock) {
                return loadGrammarAt(path, rules)
            }
        }
        return None
    }

    private func resolveGrammarPath(fileName: String): String {
        let direct = Path(fileName)
        if (isAbsolutePath(fileName) && exists(direct)) {
            return resolvedPath(direct)
        }
        for (grammarDir in userGrammarDirs) {
            for (base in grammarDirCandidateBases(grammarDir)) {
                let candidate = base.join(fileName).normalize().toString()
                if (exists(Path(candidate))) {
                    return resolvedPath(Path(candidate))
                }
            }
        }
        for (grammarDir in builtInGrammarDirs) {
            for (base in grammarDirCandidateBases(grammarDir)) {
                let candidate = base.join(fileName).normalize().toString()
                if (exists(Path(candidate))) {
                    return resolvedPath(Path(candidate))
                }
            }
        }
        return ""
    }

    private func discoverGrammarFile(lang: String): ?String {
        ensureGrammarDiscovery()
        return discoveredGrammars.get(lang)
    }

    private func ensureGrammarDiscovery(): Unit {
        if (grammarDiscoveryScanned) {
            return
        }
        grammarDiscoveryScanned = true
        let scanned = HashSet<String>()
        scanGrammarDirs(userGrammarDirs, scanned)
        scanGrammarDirs(builtInGrammarDirs, scanned)
    }

    private func scanGrammarDirs(dirs: Array<String>, scanned: HashSet<String>): Unit {
        for (grammarDir in dirs) {
            for (base in grammarDirCandidateBases(grammarDir)) {
                if (exists(base)) {
                    let root = resolvedPath(base)
                    if (!scanned.add(root)) { continue }
                    let paths = ArrayList<String>()
                    collectGrammarFiles(Path(root), paths)
                    sort(paths)
                    // Reserve exact file-name IDs before indexing broader metadata aliases.
                    // Each search root keeps its priority over later user/built-in roots.
                    for (path in paths) {
                        addDiscoveredGrammarId(grammarIdFromFileName(Path(path).fileName), path)
                    }
                    for (path in paths) {
                        indexDiscoveredGrammar(Path(path))
                    }
                }
            }
        }
    }

    private static func resolvedPath(path: Path): String {
        let resolved = try { canonicalize(path) } catch (_: Exception) { path.normalize() }
        return resolved.toString()
    }

    private static func grammarDirCandidateBases(grammarDir: String): Array<Path> {
        let dir = Path(grammarDir)
        if (isAbsolutePath(grammarDir)) {
            return [dir.normalize()]
        }

        let out = ArrayList<Path>()
        for (prefix in assetSearchPrefixes()) {
            let base = if (prefix.isEmpty()) { dir } else { Path(prefix).join(grammarDir) }
            if (!out.contains(base)) {
                out.add(base)
            }
        }
        return out.toArray()
    }

    private static func isAbsolutePath(path: String): Bool {
        if (Path(path).isAbsolute()) {
            return true
        }
        let normalized = path.replace("/", "\\")
        return normalized.startsWith("\\\\") || hasWindowsDrivePrefix(normalized)
    }

    private static func hasWindowsDrivePrefix(path: String): Bool {
        if (path.size < 3 || path[1] != 58) {
            return false
        }
        let c = path[0]
        return ((c >= 65 && c <= 90) || (c >= 97 && c <= 122)) &&
            (path[2] == 92 || path[2] == 47)
    }

    private func collectGrammarFiles(dir: Path, paths: ArrayList<String>): Unit {
        try {
            for (entry in Directory.readFrom(dir)) {
                if (entry.isDirectory()) {
                    collectGrammarFiles(entry.path, paths)
                } else if (isGrammarJson(entry.path)) {
                    paths.add(entry.path.normalize().toString())
                }
            }
        } catch (_: Exception) {
            ()
        }
    }

    private func indexDiscoveredGrammar(path: Path): Unit {
        let normalizedPath = path.toString()
        try {
            let root = parseJsonView(String.fromUtf8(File.readFrom(path)))
            addDiscoveredGrammarId(jsonFieldStringView(root, "name").map({ value => value.toString() }) ?? "", normalizedPath)
            if (let Some(scopeName) <- jsonFieldStringView(root, "scopeName")) {
                let value = scopeName.toString().trimAscii()
                if (!value.isEmpty()) {
                    // Detach the stored key from the grammar file's backing string.
                    let scope = String.fromUtf8(value.toArray())
                    if (!discoveredScopes.contains(scope)) {
                        discoveredScopes[scope] = normalizedPath
                    }
                    addScopeGrammarIds(scope, normalizedPath)
                }
            }
            match (jsonFieldView(root, "fileTypes")) {
                case Some(JsonArrViewVal(items)) =>
                    for (item in items) {
                        match (item) {
                            case JsonStrViewVal(fileType) => addDiscoveredGrammarId(fileType.toString(), normalizedPath)
                            case _ => ()
                        }
                    }
                case _ => ()
            }
        } catch (_: Exception) {
            ()
        }
    }

    private func addScopeGrammarIds(scopeName: String, fileName: String): Unit {
        let parts = scopeName.trimAscii().split(".", removeEmpty: true)
        if (parts.size < 2) {
            addDiscoveredGrammarId(scopeName, fileName)
            return
        }
        addDiscoveredGrammarId(parts[1], fileName)
        addDiscoveredGrammarId(parts[parts.size - 1], fileName)
        let out = StringBuilder(scopeName.size)
        for (i in 1..parts.size) {
            if (i > 1) {
                out.append("-")
            }
            out.append(parts[i])
        }
        addDiscoveredGrammarId(out.toString(), fileName)
    }

    private func addDiscoveredGrammarId(id: String, fileName: String): Unit {
        let normalized = normalizeLanguage(normalizeRawLanguage(normalizeDiscoveryId(id)))
        if (normalized.isEmpty() || normalized == "plain") {
            return
        }
        match (discoveredGrammars.get(normalized)) {
            case Some(_) => ()
            case None => discoveredGrammars[normalized] = fileName
        }
    }

    private static func isGrammarJson(path: Path): Bool {
        let fileName = path.fileName.toAsciiLower()
        return fileName.endsWith(".json") && fileName != "package.json"
    }

    private static func grammarIdFromFileName(fileName: String): String {
        let lower = fileName.trimAscii()
        if (lower.endsWith(".tmLanguage.json")) {
            return lower[0..(lower.size - ".tmLanguage.json".size)]
        }
        if (lower.endsWith(".json")) {
            return lower[0..(lower.size - ".json".size)]
        }
        return lower
    }

    private static func normalizeDiscoveryId(id: String): String {
        let out = StringBuilder(id.size)
        var lastDash = false
        for (b in id.trimAscii().toArray()) {
            let keep = (b >= b'a' && b <= b'z') || (b >= b'A' && b <= b'Z') || (b >= b'0' && b <= b'9') || b == b'+' || b == b'#'
            if (keep) {
                out.append(String.fromUtf8([b]))
                lastDash = false
            } else if (!lastDash) {
                out.append("-")
                lastDash = true
            }
        }
        return trimAsciiDashes(out.toString())
    }

    private static func trimAsciiDashes(value: String): String {
        var start: Int64 = 0
        var end = value.size
        while (start < end && value[start] == b'-') {
            start += 1
        }
        while (end > start && value[end - 1] == b'-') {
            end -= 1
        }
        return value[start..end]
    }

    private static func assetSearchPrefixes(): Array<String> {
        return ["", "codehl", "../codehl", "../../codehl", "../../../codehl"]
    }

    private func languageIdsForConfigured(lang: String): Array<String> {
        match (customLanguageIds.get(lang)) {
            case Some(ids) => return ids
            case None => return languageIdsFor(lang)
        }
    }

    private static func languageIdsFor(lang: String): Array<String> {
        return match (lang) {
            case "cangjie" => ["cangjie", "cj"]
            case "batchfile" => ["batchfile", "bat", "cmd"]
            case "bash" => ["bash", "shellscript", "sh", "shell", "zsh", "fish", "ksh"]
            case "coffeescript" => ["coffeescript", "coffee"]
            case "cpp" => ["cpp", "c++", "cc", "cxx", "hpp"]
            case "cuda-cpp" => ["cuda-cpp", "cu"]
            case "csharp" => ["csharp", "cs"]
            case "dotenv" => ["dotenv", "env"]
            case "fsharp" => ["fsharp", "fs", "fsx"]
            case "handlebars" => ["handlebars", "hbs"]
            case "javascript" => ["javascript", "js", "mjs", "cjs"]
            case "javascriptreact" => ["javascriptreact", "jsx"]
            case "latex" => ["latex", "tex"]
            case "markdown" => ["markdown", "md"]
            case "objective-c" => ["objective-c", "objc"]
            case "objective-cpp" => ["objective-cpp", "objcpp"]
            case "powershell" => ["powershell", "ps1"]
            case "python" => ["python", "py", "python3"]
            case "restructuredtext" => ["restructuredtext", "rst"]
            case "ruby" => ["ruby", "rb"]
            case "rust" => ["rust", "rs"]
            case "typescript" => ["typescript", "ts"]
            case "typescriptreact" => ["typescriptreact", "tsx"]
            case "antlr4" => ["antlr4", "antlr", "g4"]
            case "jsonl" => ["jsonl", "ndjson"]
            case "toml" => ["toml"]
            case "yaml" => ["yaml", "yml"]
            case _ => [lang]
        }
    }
}
