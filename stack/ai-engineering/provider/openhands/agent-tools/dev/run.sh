#!/usr/bin/env bash
# Run a command inside the current repository's devcontainer.
# Usage: bash /opt/dev/run.sh <command> [args...]
set -euo pipefail

if [ "$#" -eq 0 ]; then
  echo "usage: run.sh <command> [args...]" >&2
  exit 2
fi

DC_JSON=".devcontainer/devcontainer.json"
if [ ! -f "$DC_JSON" ]; then
  echo "ERROR: run this command from a repository with $DC_JSON" >&2
  exit 3
fi

SERVICE="$(jq -r '.service' "$DC_JSON")"
WORKDIR="$(jq -r '.workspaceFolder // "."' "$DC_JSON")"
WORKSPACE_ROOT=/workspace
case "$PWD" in
  "$WORKSPACE_ROOT"/*) AI_ENGINEERING_RELATIVE_PATH="${PWD#"$WORKSPACE_ROOT"}" ;;
  *) echo "ERROR: current repository is not under $WORKSPACE_ROOT" >&2; exit 3 ;;
esac
export AI_ENGINEERING_RELATIVE_PATH
CONTAINER_WORKDIR="${WORKDIR%/}${AI_ENGINEERING_RELATIVE_PATH}"
FILES_RAW="$(jq -r '.dockerComposeFile | if type=="array" then .[] else . end' "$DC_JSON")"
COMPOSE=(docker compose -p mds-ai-workspace)
while IFS= read -r file; do
  [ -n "$file" ] && COMPOSE+=(-f ".devcontainer/$file")
done <<< "$FILES_RAW"
if [ -f .devcontainer/compose.ai-engineering.yaml ]; then
  COMPOSE+=(-f .devcontainer/compose.ai-engineering.yaml)
fi

CONTAINER="${DEV_CONTAINER:-$("${COMPOSE[@]}" ps -q "$SERVICE" | head -1)}"
if [ -z "$CONTAINER" ] || ! docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null | grep -q true; then
  echo "ERROR: devcontainer service $SERVICE is not running; run /opt/agent/prepare.sh first" >&2
  exit 3
fi

exec docker exec -w "$CONTAINER_WORKDIR" "$CONTAINER" "$@"
