#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

lua5.1 tests/run.lua
lua5.1 tests/smoke_test.lua
for file in Soulbound/*.lua; do
    luac -p "$file"
done
echo "Lua syntax OK"
