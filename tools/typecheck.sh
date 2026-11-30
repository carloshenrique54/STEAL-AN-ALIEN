#!/usr/bin/env bash
# Checagem de tipos com luau-lsp usando as definições da API do Roblox.
# Baixa globalTypes.d.luau (repositório oficial do luau-lsp) na primeira execução.
set -euo pipefail
cd "$(dirname "$0")/.."

DEFS="globalTypes.d.luau"
if [[ ! -f "$DEFS" ]]; then
	curl -fsSL -o "$DEFS" \
		"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau"
fi

rojo sourcemap -o sourcemap.json
luau-lsp analyze \
	--sourcemap=sourcemap.json \
	--definitions="$DEFS" \
	--ignore="Packages/**" \
	--ignore="src/server/Vendor/**" \
	src
