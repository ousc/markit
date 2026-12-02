# Markit Core

Markit is a session-based Markdown engine for Cangjie. It supports batch conversion, byte-safe streaming, versioned document edits, and writer-based HTML, Markdown, Typst, and JSON output.

The [developer documentation](../docs/markit.md) covers the public API, bundles, and plugin development.

Standard and GFM expand GitHub emoji shortcodes such as `:smile:` in prose. Markdown export preserves the alias. Standard, CommonMark, and GFM recognize four-column indented code blocks.

## Quick Start

```cangjie
import markit.Markit
import markit.bundles.GFMBundle

let parser = Markit(GFMBundle())
let out = parser.parse("# Title\n\nHello **Markit**.\n")

println(out.toHtml())
println(out.toMarkdown())
println(out.toTypst())
println(out.toJson())
```

`ParseOutput` supports direct strings, `OutputStream` writing, file dump helpers, and SeaJson writer output:

```cangjie
import std.env.getStdOut

out.writeHtml(getStdOut())
out.dumpJson("./target", filename: "ast.json")
```

## Streaming AI Output

Use `IncrementalSession` when tokens arrive in chunks. Stable blocks are emitted as soon as they are sealed, while open paragraphs, lists, fences, tables, and i18n blocks remain in the pending tail.

```cangjie
let session = Markit(GFMBundle()).createSession()

let u1 = session.feed("# 标")
let u2 = session.feed("题\n\n第一段")
let u3 = session.feed("继续。\n\n")
let done = session.finalize()

for (fragment in u3.emittedHtmlFragments) {
    println(fragment.html)
}
for (patch in done.astPatches) {
    println(patch.toString())
}
```

For arbitrary UTF-8 byte chunks, use `feedBytes`. This preserves Unicode correctness when a Chinese character or emoji is split across network chunks.

```cangjie
let session = Markit(GFMBundle()).createSession()
session.feedBytes([0xE4, 0xB8])
session.feedBytes([0xAD, 0xE6, 0x96, 0x87])
session.finalize()
```

## Editing an Existing Document

Use `createEditingSession` to start with a complete document. Pass the current source version and a batch of ranges to `applyEdits`, then call `flush` to commit the parse. Call `snapshot` to retain a published result and release it when finished. The session accepts further edits after each flush.

See the [working UTF-16 edit example](../docs/advanced/streaming-incremental.md#editing-an-existing-document) and the [plugin execution contract](../docs/plugins/plugin-system.md#parsers-in-editable-documents).

## Core Ideas

- `SourceBuffer + SourceSpan`: byte/rune offsets are tracked without making a whole-document `RuneArray` copy.
- `ParseSession`: parser state lives in a session, not in global plugin instances.
- Plugin registration: blocks, inline parsers, renderers, symbol tables, filters, and finalize hooks stay pluggable.
- Stable streaming: sealed blocks can be rendered immediately; pending tails can be patched as later chunks arrive.
- Low default retention: AST nodes keep spans and semantic fields; raw text is materialized only when requested or configured.
- Writer output: HTML, Markdown, Typst, and JSON support direct string APIs and stream/file APIs.

## Built-In Bundles

- `StandardMarkdownBundle`
- `CommonMarkBundle`
- `GFMBundle`

GFM includes tables, task lists, alphabetic lists, math blocks, bare autolinks, footnotes, inline math, strikethrough, relaxed emphasis, CommonMark extensions, and standard Markdown.

## Plugins

Plugins register parsers, renderers, and processors through `PluginRegistrar`. Register plugin-specific mutable state as session state.

```cangjie
let parser = Markit.empty()
    .use(MyBlockPlugin())
    .use(MyInlinePlugin())
```

This keeps the core small and lets CLI/site/PDF features compose parser behavior through configuration instead of mutating parser internals.

## Verification

The test suite covers batch parsing, append sessions, document editing, and custom plugins. Run it from the repository root.

```bash
cd markit
cjpm test --no-progress
```
