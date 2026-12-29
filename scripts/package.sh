#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(awk '/^## Version:/ {print $3}' "$ROOT/Soulbound/Soulbound.toc")"
OUT="$ROOT/dist/Soulbound-${VERSION}.zip"

mkdir -p "$ROOT/dist"
rm -f "$OUT"
(cd "$ROOT" && zip -q -r "$OUT" Soulbound -x '*.DS_Store' -x '*__MACOSX*')
echo "$OUT"
