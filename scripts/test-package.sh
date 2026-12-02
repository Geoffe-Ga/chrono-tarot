#!/usr/bin/env bash
# Run ChronoTarotKit's tests with `swift test` and report line coverage.
#
# Usage: scripts/test-package.sh
#
# On macOS it uses the selected Xcode's Swift and tests every module on the Mac.
# On Linux it always runs inside the pinned Swift image (scripts/tools/versions.env),
# whatever Swift the host has, and Package.swift declares only the modules that
# build without Apple's UI and storage frameworks: the Domain layer, TarotCore.
# CI's "Domain tests" job is this script on Linux.
#
# Coverage is reported per module and not enforced; thresholds arrive with #15.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly PACKAGE="${ROOT}/Packages/ChronoTarotKit"

swift_cmd() {
  local os
  os="$(uname -s)"
  if [[ ${os} == "Darwin" ]]; then
    swift "$@"
  else
    "${ROOT}/scripts/tools/swift-image.sh" swift "$@"
  fi
}

cd "${ROOT}"
swift_cmd --version
swift_cmd test --package-path "${PACKAGE}" --enable-code-coverage

codecov="$(swift_cmd test --package-path "${PACKAGE}" --show-codecov-path)"
echo
echo "Line coverage by module (reported, not enforced):"
python3 - "${codecov}" "${PACKAGE}/Sources" <<'PYTHON'
import json, sys
from pathlib import Path

report, sources = Path(sys.argv[1]), Path(sys.argv[2]).resolve()
totals = {}
for entry in json.loads(report.read_text(encoding="utf-8"))["data"][0]["files"]:
    path = Path(entry["filename"]).resolve()
    if sources not in path.parents:
        continue
    module = path.relative_to(sources).parts[0]
    lines = entry["summary"]["lines"]
    covered, count = totals.get(module, (0, 0))
    totals[module] = (covered + lines["covered"], count + lines["count"])
if not totals:
    # TarotCore holds only a declaration so far, which has no executable lines.
    print("  no executable lines in the modules built here yet")
for module, (covered, count) in sorted(totals.items()):
    percent = 100.0 * covered / count if count else 100.0
    print(f"  {module:<20} {percent:6.1f}%  ({covered}/{count} lines)")
PYTHON
