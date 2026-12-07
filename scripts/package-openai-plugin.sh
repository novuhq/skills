#!/bin/sh
# Builds the ZIP to upload at https://platform.openai.com/plugins.
# It packs the committed files at HEAD only: the manifest, MCP config, skills, assets, README, and LICENSE.
set -eu

cd "$(git rev-parse --show-toplevel)"

version=$(node -p "require('./plugin.json').version")
out="dist/novu-openai-plugin-${version}.zip"

mkdir -p dist
rm -f "$out"
git archive --format=zip --output="$out" HEAD plugin.json mcp.json skills assets README.md LICENSE

echo "Wrote $out"
