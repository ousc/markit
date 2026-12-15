#!/usr/bin/env bash
# Build a relocatable distribution without requiring envsetup.sh at runtime.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$1
mkdir -p "$out/runtime"
cp markit-cli/target/release/bin/main "$out/markit-bin"
cp -R markit-cli/target/release/bin/assets LICENSE "$out/"
cp "$CANGJIE_HOME/LICENSE" "$out/runtime/LICENSE"
cp "$CANGJIE_HOME/Open_Source_Software_Notice.docx" "$out/runtime/"
case "$(uname -s)" in
  Darwin) ext=dylib ;;
  Linux) ext=so ;;
  *) exit 1 ;;
esac
for lib in libcangjie-runtime libboundscheck; do
  cp "$CANGJIE_HOME"/runtime/lib/*/"$lib.$ext" "$out/runtime/"
done
chmod 755 "$out/runtime/"*."$ext"
cat > "$out/markit" <<'LAUNCH'
#!/bin/sh
set -eu
root=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
case "$(uname -s)" in
  Darwin) export DYLD_LIBRARY_PATH="$root/runtime${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}" ;;
  Linux) export LD_LIBRARY_PATH="$root/runtime${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ;;
esac
exec "$root/markit-bin" "$@"
LAUNCH
chmod 755 "$out/markit"
env -u CANGJIE_HOME -u LD_LIBRARY_PATH -u DYLD_LIBRARY_PATH "$out/markit" help --command render
