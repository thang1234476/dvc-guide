#!/usr/bin/env bash
set -euo pipefail
task_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
set -a
for task_config in "$HOME/.config/tthc/env.sh" "$HOME/.config/tthc/dvc-keys.env"; do
  if [[ -f "$task_config" ]]; then source "$task_config"; fi
done
set +a
cd "$task_root"
export TTHC_ROOT="$task_root"
export OLLAMA_MODEL="${DVC_V3_MODEL:-tthc-v3:q8}"
export OLLAMA_BASE_URL="${OLLAMA_BASE_URL:-http://127.0.0.1:11434}"
export OLLAMA_TIMEOUT_SECONDS="${DVC_AI_TIMEOUT_SECONDS:-900}"
export TTHC_RUNTIME_ASSETS="${TTHC_RUNTIME_ASSETS:-$HOME/AI-Storage/runtime/tthc-v3/runtime_assets}"
export TTHC_NUM_CTX="${TTHC_NUM_CTX:-8192}" TTHC_NUM_PREDICT="${TTHC_NUM_PREDICT:-900}"
export OMP_NUM_THREADS="${DVC_AI_THREADS:-2}" MKL_NUM_THREADS="${DVC_AI_THREADS:-2}" OPENBLAS_NUM_THREADS="${DVC_AI_THREADS:-2}"
# A single worker owns the in-memory index and durable runtime snapshot.
exec "${DVC_AI_PYTHON:-$HOME/tthc/venv/bin/python}" -m uvicorn app.main:app \
  --host "${DVC_AI_HOST:-127.0.0.1}" --port "${DVC_AI_PORT:-8000}" --workers 1
