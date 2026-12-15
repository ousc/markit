#!/usr/bin/env bash
set -euo pipefail
[[ ${TAG:-} =~ ^v[0-9][a-zA-Z0-9.+_-]*$ ]] || exit 2
: "${ATOMGIT_TOKEN:?Release token required}"
repo=Cangjie-TPC/markit
cd target/dist
shasum -a 256 -c SHA256SUMS
shasum -a 256 -c VSIX.sha256
pa() { npx --yes --package=power-atomgit@0.1.0 pa "$@"; }
pa release create "$TAG" -R "$repo" --name "Markit $TAG" --body "Linux x64 CLI, Markit Preview for VS Code, bundled assets and static documentation. Verify downloads with SHA256SUMS."
for file in markit-linux-x64.tar.gz markit-site.tar.gz markit-preview-*.vsix VSIX.sha256 SHA256SUMS; do
  pa release upload "$TAG" "$file" -R "$repo"
done
