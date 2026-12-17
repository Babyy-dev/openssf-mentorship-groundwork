#!/usr/bin/env bash
# Usage: darnit/measure.sh <darnit checkout> <output dir>
# Runs tests/darnit twice: core + darnit-hello + darnit-testchecks only, then the same plus darnit-baseline.
# Writes the tests that pass with Baseline but fail or error without it.
set -euo pipefail
src=$(cd "$1" && pwd); out=$(mkdir -p "$2" && cd "$2" && pwd); py=${PYTHON:-python3}
run() { # $1 = name, rest = extra packages
  local name=$1; shift; local venv="$out/.venv-$name"
  "$py" -m venv "$venv"
  "$venv/bin/pip" install -q pytest -e "$src/packages/darnit" -e "$src/packages/darnit-hello" -e "$src/packages/darnit-testchecks" "$@"
  (cd "$src" && "$venv/bin/python" -m pytest tests/darnit -q --continue-on-collection-errors -p no:cacheprovider -o addopts="" -m "not upstream and not live" \
     --junitxml="$out/$name.xml" >"$out/$name.log" 2>&1) || true
}
run without-baseline
run with-baseline -e "$src/packages/darnit-baseline"
"$py" - "$out" "$src" <<'PY'
import sys, xml.etree.ElementTree as ET, pathlib, re
out = pathlib.Path(sys.argv[1])
def results(name):
    r = {}
    for tc in ET.parse(out / f"{name}.xml").iter("testcase"):
        key = f'{tc.get("classname")}::{tc.get("name")}'
        bad = tc.find("failure") is not None or tc.find("error") is not None
        skip = tc.find("skipped") is not None
        r[key] = "fail" if bad else "skip" if skip else "pass"
    return r
a, b = results("without-baseline"), results("with-baseline")
broken = sorted(k for k, v in b.items() if v == "pass" and a.get(k) != "pass" and a.get(k) != "skip")
def collect_errors(name):
    found = re.findall(r"^ERROR (tests/\S+?)(?: - .*)?$", (out / f"{name}.log").read_text(), re.M)
    return {f for f in found if "::" not in f}  # "::" = a test that errored, not a module that failed to import
# errors in both runs (missing darnit_gittuf, skills_ref) have nothing to do with Baseline
import_errors = sorted(collect_errors("without-baseline") - collect_errors("with-baseline"))
def path(k):  # junit classname "tests.darnit.cli.test_x.TestY" -> tests/darnit/cli/test_x.py
    parts = k.split("::")[0].split(".")
    i = next(i for i, x in enumerate(parts) if x.startswith("test_"))
    return "/".join(parts[: i + 1]) + ".py"
files = sorted({path(k) for k in broken})
src = pathlib.Path(sys.argv[2])
hidden = [f for f in files if "baseline" not in (src / f).read_text().lower()]
(out / "broken-without-baseline.txt").write_text("\n".join(broken) + "\n")
summary = (f"test modules that fail to import only without Baseline: {len(import_errors)}\n" + "".join(f"  {m}\n" for m in import_errors) +
           f"tests that pass with Baseline but fail without it: {len(broken)} (in {len(files)} files)\n" +
           f"files among them that never mention Baseline: {len(hidden)}\n" + "".join(f"  {f}\n" for f in hidden))
(out / "summary.txt").write_text(summary); print(summary)
PY
