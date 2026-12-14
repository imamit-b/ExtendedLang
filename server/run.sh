#!/usr/bin/env bash
# Start the ExtendedLang caption server. The first run creates .venv and installs everything.
#   ./run.sh                      # Whisper "small" + translation + language specialists
#   ./run.sh --model medium       # more accurate general model, slower
#   MINIMAL=1 ./run.sh            # skip translation deps (~1 GB): English / original captions only
set -euo pipefail
cd "$(dirname "$0")"

PY="${PYTHON:-python3}"
if [ ! -d .venv ]; then
  "$PY" -m venv .venv
  .venv/bin/pip install -q --upgrade pip
  .venv/bin/pip install -q -r requirements.txt
fi
if [ "${MINIMAL:-0}" != "1" ] && ! .venv/bin/python -c "import transformers, torch" 2>/dev/null; then
  echo "Installing translation support (first run only)..."
  .venv/bin/pip install -q -r requirements-translate.txt
fi

exec .venv/bin/python captions_server.py "$@"
