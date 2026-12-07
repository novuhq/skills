#!/bin/sh
# Builds the ZIP to upload at https://platform.openai.com/plugins.
# It packs the committed files at HEAD only. The OpenAI manifest and MCP config live in
# openai-plugin/ so they don't clash with the Claude plugin's manifest; they are placed
# at the ZIP root next to skills, assets, README, and LICENSE.
set -eu

cd "$(git rev-parse --show-toplevel)"

version=$(node -p "require('./openai-plugin/plugin.json').version")
out="$PWD/dist/novu-openai-plugin-${version}.zip"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

git archive HEAD skills assets README.md LICENSE | tar -x -C "$stage"
git archive HEAD:openai-plugin plugin.json mcp.json | tar -x -C "$stage"

mkdir -p dist
rm -f "$out"
(cd "$stage" && zip -qrX "$out" plugin.json mcp.json skills assets README.md LICENSE)

echo "Wrote $out"
