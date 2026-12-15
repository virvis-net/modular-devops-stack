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
if [ ! -f .devcontainer/compose.ai-engineering.yaml ]; then
  echo "ERROR: repository devcontainer is missing .devcontainer/compose.ai-engineering.yaml for the shared workspace volume" >&2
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
FILES_RAW="$(jq -r '.dockerComposeFile | if type=="array" then .[] else . end | select((split("/") | last) != "compose.local.yaml")' "$DC_JSON")"
COMPOSE=(docker compose -p mds-ai-workspace)
while IFS= read -r file; do
  [ -n "$file" ] && COMPOSE+=(-f ".devcontainer/$file")
done <<< "$FILES_RAW"
COMPOSE+=(-f .devcontainer/compose.ai-engineering.yaml)

CONTAINER="${DEV_CONTAINER:-$("${COMPOSE[@]}" ps -q "$SERVICE" | head -1)}"
if [ -z "$CONTAINER" ] || ! docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null | grep -q true; then
  STOPPED="$("${COMPOSE[@]}" ps --all -q "$SERVICE" | head -1)"
  if [ -n "$STOPPED" ]; then
    echo "ERROR: devcontainer service $SERVICE has stopped. Recent service logs:" >&2
    "${COMPOSE[@]}" ps --all "$SERVICE" >&2 || true
    "${COMPOSE[@]}" logs --tail=40 "$SERVICE" >&2 || true
  else
    echo "ERROR: devcontainer service $SERVICE has no container. Preparation may not have started it." >&2
  fi
  exit 3
fi

exec docker exec -w "$CONTAINER_WORKDIR" "$CONTAINER" "$@"
