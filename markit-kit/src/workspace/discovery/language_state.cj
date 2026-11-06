package markit_kit.workspace.discovery

import std.fs.{Path, exists}
import std.collection.ArrayList
import seajson.*
import markit_kit.utils.FileHandler

public class WorkspaceLanguageState {
    public static func load(project: DiscoveredProject): ?String {
        let file = languageStatePath(project)
        if (!exists(Path(file))) { return None }
        let state = readLanguageState(file)
        let projects = jsonField(state, "projects")
        if (projects.isNone()) { return None }
        requireObject(projects.getOrThrow(), file)
        return jsonField(projects.getOrThrow(), project.id).flatMap({ entry => jsonFieldString(entry, "language") })
    }
    public static func save(project: DiscoveredProject, language: String): Unit {
        if (!validLanguage(language)) { throw IllegalArgumentException("Invalid language code") }
        let file = languageStatePath(project)
        let state = if (exists(Path(file))) { readLanguageState(file) } else {
            let entries = ArrayList<(String, JsonValue)>()
            entries.add(("version", JsonIntVal(1))); entries.add(("projects", JsonObjVal(ArrayList<(String, JsonValue)>()))); JsonObjVal(entries)
        }
        let projects = jsonField(state, "projects") ?? JsonObjVal(ArrayList<(String, JsonValue)>())
        requireObject(projects, file)
        let languageFields = ArrayList<(String, JsonValue)>(); languageFields.add(("language", JsonStrVal(language)))
        let updatedProjects = replacingField(projects, project.id, JsonObjVal(languageFields))
        let updated = replacingField(state, "projects", updatedProjects)
        // All parsing and shape checks precede writing. In particular malformed
        // state must remain byte-for-byte untouched, including other projects.
        FileHandler.writeFileContent(file, jsonValueToString(updated) + "\n")
    }
}
private func languageStatePath(project: DiscoveredProject): String {
    return Path(project.workspaceRoot).join(".config").join(".markit-current-lang.json").toString()
}
private func readLanguageState(file: String): JsonValue {
    let content = FileHandler.readFileContent(file)
    let input = if (content.startsWith("\u{FEFF}")) { content[3..] } else { content }
    let state = parseJson(input); requireObject(state, file); return state
}
private func requireObject(value: JsonValue, file: String): Unit {
    match (value) { case JsonObjVal(_) => (); case _ => throw IllegalArgumentException("Invalid language state: ${file}") }
}
private func replacingField(value: JsonValue, key: String, replacement: JsonValue): JsonValue {
    let output = ArrayList<(String, JsonValue)>(); var found = false
    match (value) {
        case JsonObjVal(fields) =>
            for ((name, item) in fields) {
                if (name == key) { output.add((name, replacement)); found = true } else { output.add((name, item)) }
            }
        case _ => throw IllegalArgumentException("Language state must be an object")
    }
    if (!found) { output.add((key, replacement)) }
    return JsonObjVal(output)
}
private func validLanguage(language: String): Bool {
    if (language.isEmpty() || !languageLetter(language[0])) { return false }
    for (at in 1..language.size) {
        let byte = language[at]
        if (!(languageLetter(byte) || (byte >= b'0' && byte <= b'9') || byte == b'-')) { return false }
    }
    return true
}
private func languageLetter(byte: Byte): Bool { return (byte >= b'a' && byte <= b'z') || (byte >= b'A' && byte <= b'Z') }
