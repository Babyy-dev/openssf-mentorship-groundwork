#!/usr/bin/env bash
# Usage: check.sh <go-gemara checkout>. Needs cue and gh. Writes 6-evaluation-log.yaml, then validates the chain.
# Runs `make generate` in the checkout first, so it needs the cue build go-gemara CI uses (see README).
set -euo pipefail
cd "$(dirname "$0")"; sdk=$1
pin=$(sed -n 's/^SPECVERSION := //p' "$sdk/Makefile")
latest=$(gh release view -R gemaraproj/gemara --json tagName -q .tagName)
[ -n "$pin" ] && [ -n "$latest" ]
commit=$(git -C "$sdk" rev-parse --short HEAD); now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
make -C "$sdk" generate >/dev/null
changed=$(git -C "$sdk" status --porcelain)
[ -z "$changed" ] && r1=Passed || r1=Failed
[ "$pin" = "$latest" ] && r2=Passed || r2="Needs Review"   # an open issue may explain the gap; a person decides
if [ $r1 = Failed ]; then r=Failed; else r=$r2; fi
log() { cat <<Y
      - requirement: {reference-id: GEMARA.SDK.CTL, entry-id: GEMARA.SDK.CTL01.AR0$1}
        plan: {reference-id: GEMARA.SDK.POL, entry-id: PLAN0$1}
        description: $2
        result: $3
        message: $4
        applicability: [release]
        steps: ["$5"]
        steps-executed: 1
        start: "$now"
Y
}
cat > 6-evaluation-log.yaml <<Y
metadata:
  id: GEMARA.SDK.EVAL
  type: EvaluationLog
  gemara-version: "1.6.0"
  description: Result of check.sh on go-gemara $commit.
  author: {id: check-sh, name: check.sh, type: Software}
  mapping-references:
    - {id: GEMARA.SDK.CTL, title: go-gemara controls, version: 0.1.0}
    - {id: GEMARA.SDK.POL, title: go-gemara release policy, version: 0.1.0}
target: {id: go-gemara, name: go-gemara, type: Software, uri: "https://github.com/gemaraproj/go-gemara"}
result: $r
evaluations:
  - name: Keep generated types in step with the specification
    result: $r
    message: Pinned to $pin, latest release is $latest.
    control: {reference-id: GEMARA.SDK.CTL, entry-id: GEMARA.SDK.CTL01}
    assessment-logs:
$(log 1 "Types match the pinned version" "$r1" "make generate compared with commit $commit" "run make generate, then git status")
$(log 2 "Pin is the latest release" "$r2" "pinned $pin, latest $latest" "compare SPECVERSION with the latest gemara release")
Y
for x in 1-guidance:GuidanceCatalog 2-capabilities:CapabilityCatalog 3-threats:ThreatCatalog 4-controls:ControlCatalog 5-policy:Policy 6-evaluation-log:EvaluationLog; do
  cue vet -c -d "#${x#*:}" github.com/gemaraproj/gemara@v1.6.0 "${x%:*}.yaml" && echo "valid  ${x%:*}.yaml"
done
echo "control result: $r ($pin pinned, $latest latest)"
