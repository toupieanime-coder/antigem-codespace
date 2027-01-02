#!/usr/bin/env bash
set -u

ROOT="/workspaces/antigem-codespace"
LOG_DIR="$HOME/.cache"
LOG="$LOG_DIR/kaggle-controller.log"
PID_FILE="$LOG_DIR/kaggle-controller.pid"

mkdir -p "$LOG_DIR"

echo "======================================"
echo " ANTIGEM CLOUD STARTUP"
echo "======================================"

# Start existing SSH and WebSocket services.
if command -v sudo >/dev/null 2>&1; then
    sudo service supervisor start || true
    sudo supervisorctl reread || true
    sudo supervisorctl update || true
fi

# Start FreeLLMAPI Docker Compose.
echo "[1/2] Starting FreeLLMAPI..."

if [ -d /workspaces/freellmapi ]; then
    if command -v docker >/dev/null 2>&1 &&
       docker compose version >/dev/null 2>&1; then

        if (cd /workspaces/freellmapi && docker compose up -d); then
            echo "FreeLLMAPI started successfully."
        else
            echo "WARNING: Docker Compose startup failed."
        fi
    else
        echo "WARNING: Docker Compose or Docker daemon unavailable."
    fi
else
    echo "WARNING: /workspaces/freellmapi not found."
fi

# Start Kaggle controller.
echo "[2/2] Starting Kaggle controller..."

cd "$ROOT"

if [ -z "${KAGGLE_SHARED_TOKEN:-}" ]; then
    echo "WARNING: KAGGLE_SHARED_TOKEN is missing."
    echo "Add it to GitHub Codespaces Secrets."
else
    RUNNING_PID=""

    if [ -f "$PID_FILE" ]; then
        OLD_PID="$(cat "$PID_FILE" 2>/dev/null || true)"

        if [[ "$OLD_PID" =~ ^[0-9]+$ ]] &&
           kill -0 "$OLD_PID" 2>/dev/null &&
           ps -p "$OLD_PID" -o args= 2>/dev/null |
               grep -Fq 'kaggle.controller.main'; then
            RUNNING_PID="$OLD_PID"
        fi
    fi

    if [ -n "$RUNNING_PID" ]; then
        echo "Kaggle controller already running (PID $RUNNING_PID)."
    else
        nohup env \
            KAGGLE_SHARED_TOKEN="$KAGGLE_SHARED_TOKEN" \
            PYTHONUNBUFFERED=1 \
            python -m kaggle.controller.main \
            >> "$LOG" 2>&1 < /dev/null &

        echo $! > "$PID_FILE"
        sleep 2

        if kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
            echo "Kaggle controller started."
        else
            echo "WARNING: Controller failed to start."
            tail -30 "$LOG" || true
        fi
    fi
fi

echo "======================================"
echo " STARTUP FINISHED"
echo "======================================"
