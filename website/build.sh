#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "$(uname -s)-$(uname -m)" in
  Darwin-x86_64) platform=macos-x64 ;;
  Darwin-arm64) platform=macos-arm64 ;;
  Linux-x86_64) platform=linux-x64 ;;
  *) echo "Unsupported build host" >&2; exit 1 ;;
esac
if [[ ${1:-} != --package-only ]]; then
  (cd markit-cli && cjpm build)
fi
name=markit-$platform
mkdir -p target
tmp=$(mktemp -d "$PWD/target/package.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/$name" "$tmp/dist"
bash website/package-unix.sh "$tmp/$name"
cli="$tmp/$name/markit"
export COPYFILE_DISABLE=1
tar -czf "$tmp/dist/$name.tar.gz" -C "$tmp" "$name"
"$cli" render -i docs -o "$tmp/site" -c docs/markit.json
test -s "$tmp/site/zh/index.html"
cp website/index.html "$tmp/site/"
if [[ -d website/site-assets ]]; then cp -R website/site-assets "$tmp/site/"; fi
mkdir -p "$tmp/site/downloads"
cp "$tmp/dist/$name.tar.gz" "$tmp/site/downloads/"
sed -i.bak "s/@PLATFORM@/$platform/g;s/@REVISION@/$(git rev-parse --short HEAD)/g" "$tmp/site/index.html"
rm "$tmp/site/index.html.bak"
tar -czf "$tmp/dist/markit-site.tar.gz" -C "$tmp/site" .
(cd "$tmp/dist" && shasum -a 256 *.tar.gz > SHA256SUMS)
mkdir -p target/dist
cp "$tmp/dist/"* target/dist/
echo "Built target/dist/$name.tar.gz and target/dist/markit-site.tar.gz"
