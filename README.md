# OpenSSF mentorship groundwork (Winter–Spring 2027)

Checks I ran on two OpenSSF projects before applying to their LFX mentorships. Every number below comes from a script in this repo, and you can re-run it.

| Project | What I checked | Folder |
|---|---|---|
| [Darnit](https://github.com/darnitdevorg/darnit) | Does the core test suite run without the Baseline plugin? | [`darnit/`](darnit/) |
| [Gemara](https://github.com/gemaraproj/gemara) | One complete Gemara chain for go-gemara, from objective to evaluation log | [`gemara/`](gemara/) |

Environment: macOS 27.2.1 (arm64), Python 3.14.7, Go 1.27.4. Run on 2026-12-17.

## Darnit: core tests depend on darnit-baseline

Darnit's core is meant to work with any framework plugin. I installed darnit-core with only darnit-hello and darnit-testchecks, ran `tests/darnit`, then ran it again with darnit-baseline added.

Result at darnit `4533d6e` (2026-12-16):

| | Count |
|---|---|
| Tests that pass with Baseline but fail without it | **397**, in 61 files |
| Test modules that cannot even be imported without Baseline | **5** (4 in `context_integrity/`, plus the `parity/tier1` package) |
| Files among the 61 that never name Baseline in their own code | **12** |

Of those 12 files, 6 are in `parity/tier1`, whose `conftest.py` imports `darnit_baseline`. The other 6 depend on it indirectly, for example through the default framework that context definitions load (`openssf-baseline`):

- `agent/test_remediate_platform_policy.py`
- `config/test_context_filtering.py`
- `context/test_auto_detect.py`
- `harness/test_answer_sources.py`
- `harness/test_driver.py`
- `parity/tier2/test_backend_extensibility.py`

Full list: [`darnit/output/broken-without-baseline.txt`](darnit/output/broken-without-baseline.txt). Summary: [`darnit/output/summary.txt`](darnit/output/summary.txt).

Re-run it (about 3 minutes):

```bash
git clone https://github.com/darnitdevorg/darnit
darnit/measure.sh darnit out   # this repo's script, pointed at the checkout
cat out/summary.txt
```

Limits:
- Even with Baseline installed, 43 tests fail and 33 error on my machine. Most need optional pieces I did not install, such as darnit-gittuf, `skills_ref` and external tools. The script only counts tests that pass with Baseline, so these do not affect the 397.
- `upstream` and `live` tests are excluded, the same way Darnit excludes them by default.
- An earlier run on 2026-12-14, on an older commit, gave 297 tests. The suite has grown since.

## Gemara: a complete chain for go-gemara

I wrote all six Gemara artifacts for one go-gemara objective, "follow the released specification":

| File | Artifact | Main entry |
|---|---|---|
| `1-guidance.yaml` | Guidance catalog | Objective: follow the released specification |
| `2-capabilities.yaml` | Capability catalog | Generate Go types from the specification |
| `3-threats.yaml` | Threat catalog | The SDK falls behind and nobody notices |
| `4-controls.yaml` | Control catalog | AR01: types match the pinned version. AR02: the pin is the latest release |
| `5-policy.yaml` | Policy | Both requirements are checked before a release |
| `6-evaluation-log.yaml` | Evaluation log | Written by `check.sh` |

### Finding 1: go-gemara is one release behind, and CI says "in sync"

go-gemara's `Makefile` pins `SPECVERSION := v1.5.0`. Gemara v1.6.0 was released on 2026-09-30. CI regenerates the types from the pinned version and reports them in sync, so it stays green however old the pin gets.

At go-gemara `3ef3eef` (2026-12-09):
- `make generate` at v1.5.0 changes nothing, so **AR01 passes**.
- The pin is v1.5.0 and the latest release is v1.6.0, so **AR02 is Needs Review**.
- `make generate SPECVERSION=v1.6.0` changes only `version.go` (`SchemaVersion`) and comments in `generated_types.go`. The gap is small today, but nothing would flag a larger one.

### Finding 2: a broken link between artifacts still passes `cue vet`

`broken-link.sh` points the control at a threat ID that no threat catalog defines, then validates it. `cue vet` still passes, because each file is checked on its own. This is known upstream (gemara epic #584), but it matters for the chain: the links are what connect an objective to its evidence.

Output: [`gemara/check-output.txt`](gemara/check-output.txt) and [`gemara/broken-link-output.txt`](gemara/broken-link-output.txt).

Re-run it:

```bash
# go-gemara generates with this cue build (the one its CI installs)
go install cuelang.org/go/cmd/cue@v0.17.0-0.dev.0.20260320151706-d267795de4d3
git clone https://github.com/gemaraproj/go-gemara
gemara/check.sh go-gemara       # needs gh logged in, to read the latest release
gemara/broken-link.sh
```

This chain is a first draft to test the idea. The wording and the IDs should come from Gemara's maintainers.
