#!/usr/bin/env bash
# Render's start command is "bash start.sh". It brings the database schema up to date,
# then starts the server. If a migration fails, the server never starts and Render keeps
# serving the previous deploy. When nothing needs migrating, alembic does nothing.
set -euo pipefail

alembic upgrade head

# exec: uvicorn takes over this process, so Render's stop signal reaches it directly.
exec uvicorn main:app --host 0.0.0.0 --port "$PORT"
