#!/usr/bin/env bash
# Points the control's threat at an ID that exists nowhere, then validates the control catalog on its own.
# cue vet still passes: each file is checked alone, so links between artifacts are not checked.
set -euo pipefail
cd "$(dirname "$0")"; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sed 's/GEMARA\.SDK\.THR01/GEMARA.SDK.THR99/' 4-controls.yaml > "$tmp/4-controls.yaml"
grep -q THR99 "$tmp/4-controls.yaml"; ! grep -rq THR99 3-threats.yaml
cue vet -c -d '#ControlCatalog' github.com/gemaraproj/gemara@v1.6.0 "$tmp/4-controls.yaml" \
  && echo "cue vet passed with a threat ID (GEMARA.SDK.THR99) that no threat catalog defines"
