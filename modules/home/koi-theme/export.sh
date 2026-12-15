#!/usr/bin/env bash
# Regenerates themes.json from koi-pool (see export.ts). Needs node >= 22.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
pool=${1:-$HOME/Documents/Github/web-apps/koi/koi-pool}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$pool"/lib/theme/{color,generate,names,themes}.ts "$here/export.ts" "$work/"
# Node's type stripping needs explicit .ts imports and `type` on type-only names.
sed -i -E \
  -e 's#from "\./(names|themes|color|generate)"#from "./\1.ts"#' \
  -e 's#\{ KoiTheme as Theme \}#{ type KoiTheme as Theme }#' \
  -e 's#\{ KoiTheme as Theme, #{ type KoiTheme as Theme, #' \
  -e 's#, ThemeSpec \}#, type ThemeSpec }#' \
  -e 's#, Vision, #, type Vision, #' \
  "$work"/*.ts
# Written to a temp file first: a failed lookalike check leaves themes.json as it was.
node --experimental-strip-types --no-warnings "$work/export.ts" > "$work/themes.json"
mv "$work/themes.json" "$here/themes.json"
echo "wrote $here/themes.json ($(grep -c '"blurb"' "$here/themes.json") themes)"
