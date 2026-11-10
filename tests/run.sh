#!/bin/bash
# Runs both test suites: the Chrome extension (in Node, against a fake Chrome) and the app
# itself (every screen, on a virtual display).
#
#   tests/run.sh                 run everything
#   tests/run.sh --shots DIR     also save a screenshot of each screen into DIR
#
# Needs: Python with tkinter (set PYTHON=python3.12 to pick one), node, xvfb-run.
set -euo pipefail
cd "$(dirname "$0")/.."
PY="${PYTHON:-python3}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

"$PY" -c 'import sys; sys.path.insert(0, "."); import focus_lock
open(sys.argv[1], "w").write(focus_lock.EXT_JS)' "$tmp/background.js"
echo "== Chrome extension =="
node tests/extension_test.js "$tmp/background.js"
echo "== App =="
xvfb-run -a -s "-screen 0 1600x1000x24" "$PY" tests/ui_flow.py "$@"
