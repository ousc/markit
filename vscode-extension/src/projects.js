'use strict';
const path = require('node:path');
const EXCLUDED = new Set(['.git', '.hg', '.svn', 'node_modules', 'target', 'dist', '.codex', '.agents']);
function inside(root, file) {
  const relative = path.relative(path.resolve(root), path.resolve(file));
  return !relative || (relative !== '..' && !relative.startsWith('..' + path.sep) && !path.isAbsolute(relative));
}
function fileKey(file) {
  const key = path.resolve(file);
  return process.platform === 'win32' ? key.toLowerCase() : key;
}
function workspaceRoots(roots = []) {
  return [...new Set(roots.map(root => path.resolve(typeof root === 'string' ? root : root.uri.fsPath)))];
}
function projectFor(projects, projectId) { return projects.find(p => p.projectId === projectId); }
// A resolved native link is a URL, not a Markdown expression. Do not re-resolve
// fuzzy/heading links or scan Summary files here.
function localLink(record, project, href) {
  if (typeof href !== 'string' || !href || href.length > 32768) return undefined;
  if (/^https?:\/\//i.test(href)) return { external: href };
  if (/^[a-z][a-z\d+.-]*:/i.test(href) || href.startsWith('//')) return undefined;
  let url;
  try { url = new URL(href, 'https://markit.local/' + path.basename(record.uri).replace(/\.(md|markdown)$/i, '.html')); }
  catch { return undefined; }
  let pathname;
  try { pathname = decodeURIComponent(url.pathname); } catch { return undefined; }
  if (!pathname || href.startsWith('#')) return { fragment: url.hash.slice(1) };
  const relative = href.split(/[?#]/)[0];
  let decoded;
  try { decoded = decodeURIComponent(relative); } catch { return undefined; }
  const file = path.resolve(decoded.startsWith('/') ? project.workspaceRoot : path.dirname(record.uri),
    decoded.replace(/^[/\\]+/, '').replace(/\.html?$/i, '.md'));
  if (!inside(project.workspaceRoot, file) || !/\.(md|markdown)$/i.test(file)) return undefined;
  return { file, fragment: url.hash.slice(1) };
}
function relevantFile(file) {
  const parts = path.resolve(file).split(path.sep);
  return !parts.some(part => EXCLUDED.has(part)) && !parts.includes('.config');
}
module.exports = { EXCLUDED, inside, fileKey, workspaceRoots, projectFor, localLink, relevantFile };
