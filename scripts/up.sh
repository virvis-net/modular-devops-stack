#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

ENV_FILE="$ROOT_DIR/.env"
SETUP_MARKER="$ROOT_DIR/stack/.state/.setup-complete"
APP_PUBLISHED_MARKER="$ROOT_DIR/stack/.state/.app-published"

info() {
  printf '\033[1;34m[info]\033[0m %s\n' "$*"
}

error() {
  printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2
  exit 1
}

load_environment() {
  if [[ ! -f "$ENV_FILE" ]]; then
    error ".env not found. Copy .env.example to .env and configure it first."
  fi
  chmod 600 "$ENV_FILE"

  set -a
  # shellcheck disable=SC1091
  source "$ENV_FILE"
  set +a

  START_LOCAL_PROVIDERS="${START_LOCAL_PROVIDERS:-true}"
  STACK_APP="${STACK_APP:-go}"
  GITEA_ORG="${GITEA_ORG:-${GITEA_ADMIN_USER:-}}"
  APP_BRANCH="${APP_BRANCH:-main}"
  GITEA_ADMIN_EMAIL="${GITEA_ADMIN_EMAIL:-admin@example.com}"
  GITEA_ADMIN_PASSWORD="${GITEA_ADMIN_PASSWORD:-}"
  WOODPECKER_API_URL="${WOODPECKER_API_URL:-http://localhost:${WOODPECKER_PORT:-8000}/api}"
  WOODPECKER_API_TOKEN="${WOODPECKER_API_TOKEN:-}"
  WOODPECKER_TRUSTED_VOLUMES="${WOODPECKER_TRUSTED_VOLUMES:-true}"
  case "$START_LOCAL_PROVIDERS" in
    true|false) ;;
    *) error "START_LOCAL_PROVIDERS must be true or false." ;;
  esac
  case "$WOODPECKER_TRUSTED_VOLUMES" in
    true|false) ;;
    *) error "WOODPECKER_TRUSTED_VOLUMES must be true or false." ;;
  esac

  SSH_KEY="${FLUX_PRIVATE_KEY:-$ROOT_DIR/stack/.state/ssh/flux_deploy_key}"
}

ensure_shared_network() {
  docker network inspect "$NETWORK_NAME" >/dev/null 2>&1 ||
    docker network create "$NETWORK_NAME" >/dev/null
}

compose_gitea() {
  docker compose -p "$STACK_NAME-providers" \
    -f ./stack/docker-compose.yaml \
    -f ./stack/source-control/provider/gitea/docker-compose.yaml "$@"
}

gitea_is_ready() {
  local url="http://localhost:${GITEA_HTTP_PORT}/"
  if command -v curl >/dev/null 2>&1; then
    curl --fail --silent --output /dev/null "$url"
  else
    python3 -c 'import sys, urllib.request; response = urllib.request.urlopen(sys.argv[1], timeout=3); sys.exit(0 if response.status < 400 else 1)' "$url" >/dev/null 2>&1
  fi
}

ensure_flux_key() {
  if [[ ! -f "$SSH_KEY" ]]; then
    info "Generating Flux deploy key at $SSH_KEY"
    mkdir -p "$(dirname "$SSH_KEY")"
    ssh-keygen -t ed25519 -N "" -f "$SSH_KEY" >/dev/null
    chmod 644 "$SSH_KEY"
  fi

  if [[ ! -s "$SSH_KEY" || ! -s "${SSH_KEY}.pub" ]]; then
    error "Flux deploy key is incomplete. Check $SSH_KEY and ${SSH_KEY}.pub."
  fi
}

validate_first_run_settings() {
  if [[ -z "${GITEA_ADMIN_USER:-}" || "$GITEA_ADMIN_USER" == "your_gitea_username" ]]; then
    info "Set GITEA_ADMIN_USER in .env to the Gitea account username."
    return 1
  fi
  if [[ "$START_LOCAL_PROVIDERS" == true ]]; then
    if [[ -z "${GITEA_ADMIN_PASSWORD:-}" ]]; then
      info "Set GITEA_ADMIN_PASSWORD in .env before first-run provisioning."
      return 1
    fi
  fi
  if [[ -z "${GITOPS_BRANCH:-}" || -z "${GITOPS_REPO_URL:-}" ]]; then
    info "Set GITOPS_BRANCH and GITOPS_REPO_URL in .env."
    return 1
  fi
}

persist_app_template() {
  python3 - "$ENV_FILE" "$STACK_APP" <<'PY'
import os
import pathlib
import sys
import tempfile

path = pathlib.Path(sys.argv[1])
value = sys.argv[2]
lines = path.read_text().splitlines()
updated = False
for index, line in enumerate(lines):
    if line.startswith("STACK_APP="):
        lines[index] = f"STACK_APP={value}"
        updated = True
        break
if not updated:
    lines.append(f"STACK_APP={value}")
descriptor, temporary = tempfile.mkstemp(prefix=".env.", dir=path.parent)
try:
    with os.fdopen(descriptor, "w", encoding="utf-8") as target:
        target.write("\n".join(lines) + "\n")
    os.chmod(temporary, 0o600)
    os.replace(temporary, path)
finally:
    if os.path.exists(temporary):
        os.unlink(temporary)
PY
}

select_app_template() {
  local selection
  local go_default=""
  local laravel_default=""
  local vue_default=""
  case "$STACK_APP" in
    go) go_default=" (default)" ;;
    laravel) laravel_default=" (default)" ;;
    vue) vue_default=" (default)" ;;
    *) error "STACK_APP must be go, laravel, or vue." ;;
  esac
  while true; do
    printf '\nChoose the application template to render:\n'
    printf '  1) Go%s\n' "$go_default"
    printf '  2) Laravel%s\n' "$laravel_default"
    printf '  3) Vue%s\n' "$vue_default"
    if ! read -r -p "Template [${STACK_APP}]: " selection; then
      error "Template selection requires an interactive terminal. Set STACK_APP in .env and rerun ./scripts/up.sh."
    fi
    case "${selection,,}" in
      "") selection="$STACK_APP" ;;
      1|go) selection=go ;;
      2|laravel) selection=laravel ;;
      3|vue) selection=vue ;;
      *) info "Choose 1/Go, 2/Laravel, or 3/Vue."; continue ;;
    esac
    STACK_APP="${selection,,}"
    persist_app_template
    return
  done
}

ensure_gitea_admin_user() {
  local users
  users="$(compose_gitea exec -T scm gitea admin user list --admin 2>/dev/null || true)"
  if awk -v username="$GITEA_ADMIN_USER" '$2 == username { found=1 } END { exit !found }' <<<"$users"; then
    info "Gitea admin account already exists: $GITEA_ADMIN_USER"
    return
  fi

  info "Creating Gitea admin account: $GITEA_ADMIN_USER"
  compose_gitea exec -T scm gitea admin user create \
    --username "$GITEA_ADMIN_USER" \
    --password "$GITEA_ADMIN_PASSWORD" \
    --email "$GITEA_ADMIN_EMAIL" \
    --admin \
    --must-change-password=false
}

with_gitea_git_credentials() {
  local askpass_dir
  askpass_dir="$(mktemp -d)"
  cat >"$askpass_dir/askpass" <<'ASKPASS'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\n' "$GITEA_GIT_USERNAME" ;;
  *Password*) printf '%s\n' "$GITEA_GIT_PASSWORD" ;;
  *) exit 1 ;;
esac
ASKPASS
  chmod 700 "$askpass_dir/askpass"
  export GIT_ASKPASS="$askpass_dir/askpass"
  export GIT_TERMINAL_PROMPT=0
  export GITEA_GIT_USERNAME="$GITEA_ADMIN_USER"
  export GITEA_GIT_PASSWORD="$GITEA_ADMIN_PASSWORD"
  local result=0
  if "$@"; then
    result=0
  else
    result=$?
  fi
  unset GIT_ASKPASS GIT_TERMINAL_PROMPT GITEA_GIT_USERNAME GITEA_GIT_PASSWORD
  rm -f "$askpass_dir/askpass"
  rmdir "$askpass_dir"
  return "$result"
}

prepare_initial_repositories() {
  local app_url="http://localhost:${GITEA_HTTP_PORT}/${GITEA_ORG}/app.git"
  local gitops_url="http://localhost:${GITEA_HTTP_PORT}/${GITEA_ORG}/gitops.git"
  mkdir -p "$ROOT_DIR/workspace"

  if [[ ! -d "$ROOT_DIR/workspace/app/.git" ]]; then
    with_gitea_git_credentials git clone "$app_url" "$ROOT_DIR/workspace/app"
  fi
  if [[ ! -d "$ROOT_DIR/workspace/gitops/.git" ]]; then
    with_gitea_git_credentials git clone "$gitops_url" "$ROOT_DIR/workspace/gitops"
  fi

  "$ROOT_DIR/scripts/copy-templates.sh" "$STACK_APP"

  for repository in gitops app; do
    git -C "$ROOT_DIR/workspace/$repository" config user.name "$GITEA_ADMIN_USER"
    git -C "$ROOT_DIR/workspace/$repository" config user.email "$GITEA_ADMIN_EMAIL"
    if [[ -n "$(git -C "$ROOT_DIR/workspace/$repository" status --porcelain)" ]]; then
      git -C "$ROOT_DIR/workspace/$repository" add .
      git -C "$ROOT_DIR/workspace/$repository" commit -m "Add initial ${repository} configuration"
    fi
  done

  if [[ "$(git -C "$ROOT_DIR/workspace/gitops" rev-parse --abbrev-ref HEAD)" == "HEAD" ]]; then
    git -C "$ROOT_DIR/workspace/gitops" checkout -B "$GITOPS_BRANCH"
  fi
  with_gitea_git_credentials git -C "$ROOT_DIR/workspace/gitops" push -u origin "HEAD:${GITOPS_BRANCH}"
  info "Rendered and pushed the initial GitOps repository."
}

provision_woodpecker() {
  local result=0
  export FLUX_PRIVATE_KEY_PATH="$SSH_KEY"
  export WOODPECKER_API_URL WOODPECKER_API_TOKEN WOODPECKER_TRUSTED_VOLUMES
  export GITEA_ORG
  export GITEA_APP_REPO_ID
  if [[ -s "$ROOT_DIR/stack/.state/gitea-app-repository-id" ]]; then
    GITEA_APP_REPO_ID="$(<"$ROOT_DIR/stack/.state/gitea-app-repository-id")"
  else
    # Existing installations may predate automated Gitea provisioning. An
    # already-active Woodpecker repository can still be reconciled by name.
    GITEA_APP_REPO_ID="0"
  fi
  python3 "$ROOT_DIR/scripts/bootstrap-woodpecker.py" || result=$?
  if [[ "$result" -eq 2 ]]; then
    return 2
  elif [[ "$result" -ne 0 ]]; then
    return "$result"
  fi

  if [[ ! -f "$APP_PUBLISHED_MARKER" ]]; then
    with_gitea_git_credentials git -C "$ROOT_DIR/workspace/app" push -u origin "HEAD:${APP_BRANCH:-main}"
    touch "$APP_PUBLISHED_MARKER"
    info "Published the initial app repository; Woodpecker will run its pipeline."
  fi
}

wait_for_gitops_repository() {
  local known_hosts
  local host_key
  local gitops_path
  known_hosts="$(mktemp)"
  host_key="$(mktemp)"
  chmod 600 "$known_hosts"
  chmod 600 "$host_key"

  info "Checking the GitOps repository and Flux deploy-key access..."
  if ! cp "$SSH_KEY" "$host_key"; then
    rm -f "$known_hosts" "$host_key"
    return 1
  fi

  if ! ssh-keyscan -p "$GITEA_SSH_PORT" localhost >"$known_hosts" 2>/dev/null ||
    [[ ! -s "$known_hosts" ]]; then
    rm -f "$known_hosts" "$host_key"
    return 1
  fi

  if [[ "$GITOPS_REPO_URL" != "ssh://git@${GITEA_SSH_DOMAIN}:${GITEA_SSH_PORT}/"* ]]; then
    info "GITOPS_REPO_URL must use GITEA_SSH_DOMAIN and GITEA_SSH_PORT."
    rm -f "$known_hosts" "$host_key"
    return 1
  fi
  gitops_path="${GITOPS_REPO_URL#ssh://git@${GITEA_SSH_DOMAIN}:${GITEA_SSH_PORT}/}"
  local local_gitops_url="ssh://git@localhost:${GITEA_SSH_PORT}/${gitops_path}"
  local ssh_command
  printf -v ssh_command \
    'ssh -i "%s" -o IdentitiesOnly=yes -o UserKnownHostsFile="%s" -o StrictHostKeyChecking=yes -p %s' \
    "$host_key" "$known_hosts" "$GITEA_SSH_PORT"

  local result=0
  GIT_SSH_COMMAND="$ssh_command" git ls-remote --exit-code "$local_gitops_url" \
    "refs/heads/${GITOPS_BRANCH}" >/dev/null || result=$?
  rm -f "$known_hosts" "$host_key"
  return "$result"
}

first_run_setup() {
  if ! validate_first_run_settings; then
    error "Complete the required .env settings, then rerun ./scripts/up.sh."
  fi
  if [[ "$START_LOCAL_PROVIDERS" == true ]]; then
    select_app_template
  fi

  ensure_shared_network
  if [[ "$START_LOCAL_PROVIDERS" == true ]]; then
    info "First-run setup: starting Gitea only."
    compose_gitea up -d scm
  else
    info "First-run setup: using Gitea from the shared provider network."
  fi
  ensure_flux_key

  info "Waiting for Gitea at http://localhost:${GITEA_HTTP_PORT}..."
  local attempt
  for attempt in {1..60}; do
    if gitea_is_ready; then
      break
    fi
    if [[ "$attempt" -eq 60 ]]; then
      if [[ "$START_LOCAL_PROVIDERS" == true ]]; then
        compose_gitea logs --tail=50 scm >&2 || true
      fi
      error "Gitea did not become ready. Check its container logs and try again."
    fi
    sleep 2
  done

  printf '\n'
  info "Gitea is ready."
  if [[ "$START_LOCAL_PROVIDERS" == true ]]; then
    ensure_gitea_admin_user
    export FLUX_PRIVATE_KEY_PATH="$SSH_KEY"
    export ENV_FILE_PATH="$ENV_FILE"
    export GITEA_APP_REPO_ID_PATH="$ROOT_DIR/stack/.state/gitea-app-repository-id"
    python3 "$ROOT_DIR/scripts/bootstrap-gitea.py"
    load_environment
    prepare_initial_repositories
  else
    info "Add this public key to the configured GitOps repository as a write-enabled deploy key:"
    cat "${SSH_KEY}.pub"
    info "Create a distinct Gitea organization for this stack, with 'app' and 'gitops' repositories."
    info "Create and push the initial GitOps files before continuing."
  fi

  if [[ "$START_LOCAL_PROVIDERS" == false ]]; then
    while true; do
      printf '\n'
      if ! read -r -p "When the shared Gitea and GitOps repository are ready, press Enter to continue (Ctrl-C to stop): "; then
        error "Setup paused. Rerun ./scripts/up.sh when you are ready to continue."
      fi
      load_environment
      if ! validate_first_run_settings; then
        info "Update .env, then press Enter to retry."
        continue
      fi
      if wait_for_gitops_repository; then
        break
      fi
      info "The configured GitOps branch is not accessible yet. Confirm the repository, deploy key, and branch, then press Enter to retry."
    done
  else
    if ! wait_for_gitops_repository; then
      error "The bootstrapped GitOps repository is not reachable with the Flux deploy key."
    fi
  fi

  mkdir -p "$(dirname "$SETUP_MARKER")"
  touch "$SETUP_MARKER"
  info "First-run setup verified. Starting the remaining stack components."
}

load_environment

if [[ ! -f "$SETUP_MARKER" ]]; then
  first_run_setup
fi

ensure_shared_network

# Start local providers after first-run Gitea setup is complete.
if [[ "$START_LOCAL_PROVIDERS" == true ]]; then
  docker compose -p "$STACK_NAME-providers" \
    -f ./stack/docker-compose.yaml \
    -f ./stack/registry/provider/local/docker-compose.yaml \
    -f ./stack/source-control/provider/gitea/docker-compose.yaml \
    -f ./stack/ci/provider/woodpecker/docker-compose.yaml \
    up -d
else
  info "Using shared Gitea, Woodpecker, and registry; local providers were not started."
fi

# Create or start the k3d cluster using its configured definition.
if ! k3d cluster list "$K3D_CLUSTER_NAME" >/dev/null 2>&1; then
  k3d cluster create --config ./stack/cluster/provider/k3d/cluster.yaml
else
  info "Starting k3d cluster \"$K3D_CLUSTER_NAME\"..."
  # k3d v5.9.0 can time out waiting for its CoreDNS log marker after the
  # nodes are ready. Keep that wait bounded and verify readiness below.
  if ! k3d cluster start --timeout 15s "$K3D_CLUSTER_NAME"; then
    info "k3d post-start preparation did not complete; checking node readiness..."
  fi
fi

kubectl config use-context "k3d-${K3D_CLUSTER_NAME}" >/dev/null
info "Waiting for all k3d nodes to become Ready..."
kubectl wait --for=condition=Ready nodes --all --timeout=120s

# Install and configure ingress-nginx for the k3d cluster
./stack/ingress/provider/nginx/install.sh
./stack/cluster/provider/k3d/configure-ingress-nginx.sh
./stack/ingress/provider/nginx/wait-ready.sh
./stack/ingress/provider/nginx/enable-metrics.sh

# Bootstrap Flux (idempotent)
./stack/gitops/provider/flux/bootstrap.sh

if [[ "$START_LOCAL_PROVIDERS" == true ]]; then
  if provision_woodpecker; then
    :
  else
    result=$?
    if [[ "$result" -eq 2 ]]; then
      info "Stack is running. Complete Woodpecker sign-in and token setup, then rerun ./scripts/up.sh."
      exit 0
    fi
    error "Woodpecker first-run provisioning failed. Correct the reported issue and rerun ./scripts/up.sh."
  fi
fi
