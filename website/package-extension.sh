#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p target/dist
cd vscode-extension
npm install --no-audit --no-fund
npm test
npm run package
file=$(node -p "const pkg=require('./package.json'); pkg.name+'-'+pkg.version+'.vsix'")
test -s "../target/$file"
unzip -p "../target/$file" extension/media/logo.png | cmp - media/logo.png
cp "../target/$file" ../target/dist/
(cd ../target/dist && shasum -a 256 "$file" > VSIX.sha256)
