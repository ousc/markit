#!/usr/bin/env bash
# Build the project homepage and documentation as one deployable site.
set -euo pipefail
cd "$(dirname "$0")/.."
cli=${MARKIT_BIN:-markit}
out=${1:-target/site}
"$cli" render -i docs -o "$out" -c docs/markit.json
test -s "$out/zh/index.html"
test -s "$out/assets/js/arctic-reader.js"
test -s "$out/assets/css/arctic-reader.css"
test -s "$out/zh/getting-started/overview.html"
cp website/index.html "$out/"
# Keep the previous /zh/ entry point without duplicating the WebGL assets.
sed -e 's|"site-assets/|"../site-assets/|g' -e 's|href="zh/|href="|g' website/index.html > "$out/zh/index.html"
cp -R website/site-assets "$out/"
cp "$out/assets/favicon.ico" "$out/favicon.ico"
test -s "$out/site-assets/scene.min.js"
node website/version-assets.mjs "$out"
