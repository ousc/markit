<img src="https://raw.gitcode.com/Cangjie-TPC/markit/files/main/vscode-extension/media/logo.png" width="64" alt="Markit">

# Markit Preview for VS Code

Markit Preview 0.1.0 displays the current Markdown document beside its editor, with native rendering, code highlighting, math and diagrams. The preview contains the page body rather than website navigation, headers or footers.

## Install and open a preview

1. Download `markit-preview-0.1.0.vsix` from [GitHub Releases](https://github.com/ousc/markit/releases) and install it using **Extensions: Install from VSIX…**.
2. Open the documentation repository as a trusted workspace. Include the configuration and referenced sources, even when a Summary links outside the configuration directory.
3. If the CLI is missing, click **Select Executable** in the preview to choose the extracted binary and resume automatically. You can also use **Markit: Select Executable** from the Command Palette or configure `markit.executablePath`. Keep the complete `assets/` directory beside the executable. Download desktop distributions from [GitHub Releases](https://github.com/ousc/markit/releases). Source builds require Cangjie SDK **1.1.0 or newer** and its runtime environment.
4. Open a Markdown file and run **Markit: Open Preview to the Side**, or use its editor title button.
5. Choose a language when opening a project without a saved preference. Use the status bar or **Markit: Switch Preview Language** to change it later.

The native worker discovers projects and resolves file ownership from configuration and Summary input. Language variants in one configuration directory form one project. A project picker appears only for genuine ownership ambiguity. Switching documents restores each project’s language; background ownership checks do not prompt for language.

The extension opens a local TCP listener and starts one persistent `worker --client PORT` process. The worker connects to `127.0.0.1` using Cangjie's `std.net.TcpSocket`. A per-launch token identifies the connection, and the listener closes after authentication. Independent CLI rendering and build commands remain available outside the extension.

## Settings

| Setting | Default | Purpose |
| --- | --- | --- |
| `markit.executablePath` | `markit` | Executable path or command on PATH. Workspace-relative paths and `${workspaceFolder}` are supported. |
| `markit.environment` | `{}` | Environment overrides, including PATH if VS Code did not inherit the SDK environment. |
| `markit.debounceMs` | `24` | Delay for coalescing preview flushes. Source changes are acknowledged separately, in order. |
| `markit.editEffects` | `true` | Effects on changed prose; respects reduced-motion preferences. |
| `markit.startupTimeoutMs` | `120000` | Worker request timeout in milliseconds. |

For example:

```json
{
  "markit.executablePath": "C:\\Tools\\markit\\markit.exe",
  "markit.debounceMs": 24
}
```

Use **Markit: Refresh Preview** for explicit resynchronization. After a disconnect, Refresh starts a new worker and reopens the current editor buffer. Uncertain changes are not blindly replayed into another worker epoch.

## Editing and interaction

- Unsaved changes use their UTF16 ranges and inserted text. Source acknowledgements remain ordered; only render flushes are coalesced. Normal edits do not resend the whole Markdown document or start another process.
- The first flush displays the beginning of the page as soon as its first complete transaction arrives. The rest appears in order as rendering continues. While you scroll through the growing preview, later transactions for that render briefly wait for scrolling to settle so the scrollbar stays steady. Transport chunks and aborted transactions never partially update the page.
- After an edit, the worker sends patches for changed text, nodes and source maps. Unchanged DOM nodes retain controls, selection and scroll anchors. Structural edits can require replacing the affected part of the preview.
- The status indicator remains busy while an edit, language switch or initial page awaits its displayed commit. Failures retain the last committed page and report the error in the preview and **Markit Preview** output channel.
- Selection and scroll synchronization use native UTF16 source maps. Preview selections update the editor without taking keyboard focus. Pointer drags remain native browser selections; editor echoes do not clear them.
- Ctrl/Cmd+C copies selected visible text. Ctrl/Cmd+Shift+C requests the mapped source selection when that source version is current. Native math and diagram controls retain their interactions. Opaque content uses native whole-span positioning rather than guessed character alignment.
- Optional effects animate prose after its actual text is committed. They do not rewrite text or delay copy correctness. Code, math and complex content retain their normal controls.
- Local page links open Markdown in the editor; external HTTP links open in the browser. Resources stay within trusted local roots and the webview content security policy.
- Hidden previews keep source acknowledgements but pause display flushes. Returning to a document uses its actual applied revision or explicit initialization when the display base is unavailable.
- Source and configuration files are not automatically saved. Dirty Summary/configuration input and disk events go to the native workspace coordinator.

## Language preferences

The worker saves explicit choices in `.config/.markit-current-lang.json` under each workspace root, separately for each project:

```json
{
  "version": 1,
  "projects": {
    "docs/markit.json": { "language": "en" },
    "guide/markit.json": { "language": "zh" }
  }
}
```

Selecting the current default language also saves it. These are preview preferences, not translations. Language switches select existing Markit branches. Invalid preference JSON is reported without overwriting it.

## Development

From `vscode-extension/`:

```sh
npm install
npm test
npm run package
```

Set `MARKIT_TEST_BINARY` to an actual native executable for worker and Host integration tests. Set `MARKIT_TEST_CHROMIUM` to Chromium, with Playwright available to Node, for browser DOM, selection and clipboard tests. Tool-dependent tests report skips when tools are absent. `MARKIT_NATIVE_FIXTURE` selects captured native transaction fixtures.

The package script writes `target/markit-preview-0.1.0.vsix` in the repository. Inspect its contents and validate installation locally; packaging does not publish to the marketplace. The [source repository](https://gitcode.com/Cangjie-TPC/markit) remains on GitCode.

The **Build release assets** workflow installs dependencies, runs extension tests, and packages the VSIX on Ubuntu with Node.js 22. Every run archives it as the `markit-preview` artifact. A `v*` tag also uploads the VSIX to the [GitHub release](https://github.com/ousc/markit/releases), alongside the CLI archives. Manually dispatch the workflow to download a build from its Actions run.

CI's extension job runs the tests available in its Node.js environment. Native worker and Chromium tests use the tool paths described above.

`media/logo.svg` is the editable icon; `media/logo.png` is the PNG icon used by VS Code.
