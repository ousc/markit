// Keep cached resources across releases only when their contents match.
import { createHash } from 'node:crypto'
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, resolve, sep } from 'node:path'

const root = resolve(process.argv[2])
const hashes = new Map()
function versionPages(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const file = resolve(dir, entry.name)
    if (entry.isDirectory()) {
      versionPages(file)
      continue
    }
    if (!entry.name.endsWith('.html')) continue
    const html = readFileSync(file, 'utf8')
    const updated = html.replace(
      /(<(?:link|script|img)\b[^>]*?\s(?:href|src)=")((?:\.\.\/)*(?:public\/assets|assets|site-assets)\/[^"?#]+\.(?:css|js|png|svg|ico))"/gi,
      (_, prefix, url) => {
        const path = resolve(dirname(file), url)
        if (!path.startsWith(root + sep)) throw new Error('Invalid asset path: ' + url)
        if (!hashes.has(path)) {
          hashes.set(path, createHash('sha256').update(readFileSync(path)).digest('hex').slice(0, 12))
        }
        return prefix + url + '?v=' + hashes.get(path) + '"'
      }
    )
    // Markit rewrites image sources to public/ but leaves the enclosing Markdown link relative to the source.
    const linked = updated.replace(
      /<a href="(?:\.\.\/)+(assets\/shots\/[^"]+\.png)"><img src="((?:\.\.\/)+public\/\1\?v=[a-f0-9]+)"/g,
      '<a href="$2"><img src="$2"'
    )
    if (linked !== html) writeFileSync(file, linked)
  }
}
versionPages(root)
