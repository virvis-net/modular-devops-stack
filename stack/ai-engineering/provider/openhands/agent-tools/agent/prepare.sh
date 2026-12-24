#!/usr/bin/env bash
# Clone an issue repository, start its devcontainer, then create the issue branch.
# Usage: bash /opt/agent/prepare.sh <repository-full-name> <branch-name> [base-branch]
# Non-destructive: refuses to start on a dirty tree instead of cleaning it.
set -euo pipefail

REPOSITORY="${1:?usage: prepare.sh <repository-full-name> <branch-name>}"
BRANCH="${2:?missing branch name}"
BASE_BRANCH="${3:-main}"
HOOK_DIR="$(cd "$(dirname "$0")" && pwd)/hooks"
WORKSPACE_ROOT=/workspace

ok()   { echo "OK   $*"; }
warn() { echo "WARN $*"; }
fail() { echo "ERROR: $1" >&2; exit "${2:-1}"; }
run()  { bash /opt/dev/run.sh "$@"; }

# 1. Validate inputs and clone the issue repository into this conversation's workspace
[[ "$REPOSITORY" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] \
  || fail "repository must be owner/name" 2
[[ "$BRANCH" =~ ^[A-Za-z0-9._/-]+$ ]] || fail "unsafe branch name" 2
[[ "$BASE_BRANCH" =~ ^[A-Za-z0-9._/-]+$ ]] || fail "unsafe base branch name" 2
case "$PWD" in
  "$WORKSPACE_ROOT"/*) AI_ENGINEERING_RELATIVE_PATH="${PWD#"$WORKSPACE_ROOT"}" ;;
  *) fail "conversation workspace must be under $WORKSPACE_ROOT" 2 ;;
esac
export AI_ENGINEERING_RELATIVE_PATH

REPOSITORY_URL="http://scm:3000/${REPOSITORY}.git"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if ! git remote get-url origin >/dev/null 2>&1; then
    if [ -n "$(find . -mindepth 1 -maxdepth 1 ! -name .git -print -quit)" ]; then
      fail "workspace has files but its Git repository has no origin remote" 2
    fi
    git remote add origin "$REPOSITORY_URL" \
      || fail "could not configure origin for ${REPOSITORY}" 2
    git fetch origin \
      || fail "could not fetch ${REPOSITORY}" 2
    git checkout -B main origin/main \
      || fail "could not check out main from ${REPOSITORY}" 2
    ok "connected the initialized workspace to ${REPOSITORY}"
  fi
else
  if [ -n "$(find . -mindepth 1 -maxdepth 1 -print -quit)" ]; then
    fail "conversation workspace is not empty and is not a Git repository" 2
  fi
  git clone "$REPOSITORY_URL" . \
    || fail "could not clone ${REPOSITORY}" 2
  ok "cloned ${REPOSITORY}"
fi

git remote get-url origin >/dev/null 2>&1 || fail "repository has no origin remote" 2

# Give commits from this checkout the configured Gitea identity. Keep it local
# to the repository so preparing another checkout can use a different identity.
if [ -n "${GIT_USER_NAME:-}" ] && [ -n "${GIT_USER_EMAIL:-}" ]; then
  git config user.name "$GIT_USER_NAME"
  git config user.email "$GIT_USER_EMAIL"
  ok "configured Git commit identity"
else
  warn "GIT_USER_NAME and GIT_USER_EMAIL are unset; commits may lack an identity"
fi

STATUS="$(git status --short)"
if [ -n "$STATUS" ]; then
  echo "ERROR: working tree is not clean:" >&2
  echo "$STATUS" >&2
  exit 3
fi
ok "working tree clean"

# 2. Dev container and its dependencies, as defined by devcontainer.json
DC_JSON=".devcontainer/devcontainer.json"
[ -f "$DC_JSON" ] || fail "no $DC_JSON in this repository" 4
[ -f .devcontainer/compose.ai-engineering.yaml ] \
  || fail "repository devcontainer is missing .devcontainer/compose.ai-engineering.yaml for the shared workspace volume" 4

SERVICE="$(jq -r '.service' "$DC_JSON" 2>/dev/null)" \
  || fail "cannot parse $DC_JSON (comments in the file? jq needs plain JSON)" 4
DEVCONTAINER_WORKSPACE="$(jq -r '.workspaceFolder // "."' "$DC_JSON")"
FILES_RAW="$(jq -r '.dockerComposeFile | if type=="array" then .[] else . end | select((split("/") | last) != "compose.local.yaml")' "$DC_JSON")" \
  || fail "no dockerComposeFile in $DC_JSON" 4
SERVICES_RAW="$(jq -r '(.runServices // [.service]) | .[]' "$DC_JSON")"

COMPOSE=(docker compose -p mds-ai-workspace)
while IFS= read -r f; do COMPOSE+=(-f ".devcontainer/$f"); done <<< "$FILES_RAW"
COMPOSE+=(-f .devcontainer/compose.ai-engineering.yaml)
mapfile -t SERVICES <<< "$SERVICES_RAW"

# One issue runs at a time. Stop the preceding issue's devcontainer stack so
# different repositories can reuse services without leaving old containers.
"${COMPOSE[@]}" down --remove-orphans >/dev/null 2>&1 || true

# depends_on pulls in services such as mariadb and redis; --wait blocks until
# healthchecks pass. Build the repo's image when needed; repositories can use
# different base images and Dockerfiles under the shared Compose project.
if ! OUT="$("${COMPOSE[@]}" up -d --wait --wait-timeout 120 "${SERVICES[@]}" 2>&1)"; then
  echo "$OUT" | tail -15 >&2
  fail "could not bring up the dev container stack from $DC_JSON" 4
fi
ok "dev stack up: $("${COMPOSE[@]}" ps --format '{{.Service}}={{.State}}' | tr '\n' ' ')"

# Verify the service container started for this repository.
ACTUAL_ID="$("${COMPOSE[@]}" ps -q "$SERVICE" | head -1)"
[ -n "$ACTUAL_ID" ] || fail "devcontainer service $SERVICE is not running" 4
ok "devcontainer service $SERVICE running"

# 3. OpenHands and the devcontainer share the workspace volume
MARK=".git/agent-mount-check-$$"
touch "$MARK"
if ! run test -f "$MARK"; then
  rm -f "$MARK"
  fail "the devcontainer cannot see the shared workspace volume" 5
fi
rm -f "$MARK"
ok "OpenHands and devcontainer share the workspace volume"

UNWRITABLE="$(find . \( -path ./.git -o -path ./vendor -o -path ./node_modules \) -prune -o ! -writable -print 2>/dev/null | head -5 || true)"
[ -z "$UNWRITABLE" ] || fail "paths not writable by the agent user, fix ownership on the host: $(echo "$UNWRITABLE" | tr '\n' ' ')" 6
ok "working tree writable"
run git config --global --add safe.directory "$DEVCONTAINER_WORKSPACE"

# 4. Branch
git fetch origin
git show-ref --verify --quiet "refs/remotes/origin/$BASE_BRANCH" \
  || fail "base branch $BASE_BRANCH does not exist on origin" 7
if [[ "$BASE_BRANCH" == "$BRANCH" ]]; then
  git checkout -B "$BRANCH" "origin/$BASE_BRANCH"
  git branch --set-upstream-to="origin/$BASE_BRANCH" "$BRANCH"
  ok "checked out existing branch $BRANCH from origin/$BASE_BRANCH"
else
  git show-ref --verify --quiet "refs/heads/$BRANCH" && fail "branch $BRANCH already exists locally" 7
  git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1 && fail "branch $BRANCH already exists on origin" 7
  git checkout -B "$BASE_BRANCH" "origin/$BASE_BRANCH"
  git checkout -b "$BRANCH"
  ok "branch $(git branch --show-current) created from $(git rev-parse --short HEAD)"
fi

# 5. Stack-specific preparation (hooks are optional)
if   [ -f artisan ];      then STACK=laravel
elif [ -f go.mod ];       then STACK=go
elif [ -f package.json ]; then STACK=vue
else STACK=unknown; fi

if [ -f "$HOOK_DIR/$STACK.sh" ]; then
  # shellcheck disable=SC1090
  source "$HOOK_DIR/$STACK.sh"
  stack_prepare
fi

echo "READY STACK=$STACK BRANCH=$(git branch --show-current) BASE=$(git rev-parse --short HEAD)"
