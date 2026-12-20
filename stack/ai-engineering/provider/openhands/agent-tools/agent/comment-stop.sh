#!/usr/bin/env bash
# Post a "stopped before opening a PR" comment on the issue.
# Usage: bash /opt/agent/comment-stop.sh <repository-full-name> <issue-number> <branch> "<reason>"
set -euo pipefail

REPOSITORY="${1:?usage: comment-stop.sh <repository-full-name> <issue-number> <branch> <reason>}"
ISSUE_NUMBER="${2:?missing issue number}"
BRANCH="${3:?missing branch}"
REASON="${4:?missing reason}"

: "${GITEA_API_URL:?}" "${GITEA_ACCESS_TOKEN:?}"
if [[ "$REPOSITORY" != */* || "$REPOSITORY" == */*/* ]]; then
  echo "repository must be owner/name: $REPOSITORY" >&2
  exit 2
fi
API="$GITEA_API_URL/repos/$REPOSITORY"

jq -n --arg b "$BRANCH" --arg r "$REASON" \
  '{body:("Stopped before opening a PR.\nBranch: "+$b+"\nReason: "+$r)}' \
| curl -fsS -X POST \
    -H "Authorization: Bearer $GITEA_ACCESS_TOKEN" \
    -H "Content-Type: application/json" \
    -d @- "$API/issues/$ISSUE_NUMBER/comments" \
| jq '{id, html_url}'
