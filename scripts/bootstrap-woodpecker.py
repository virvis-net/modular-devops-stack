#!/usr/bin/env python3
"""Activate the example app and provision its Woodpecker settings."""

import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path


API_URL = os.environ.get("WOODPECKER_API_URL", "http://localhost:8000/api").rstrip("/")
TOKEN = os.environ.get("WOODPECKER_API_TOKEN", "")
GITEA_OWNER = os.environ["GITEA_ORG"]
GITEA_REPO_ID = os.environ["GITEA_APP_REPO_ID"]
TRUSTED_VOLUMES = os.environ.get("WOODPECKER_TRUSTED_VOLUMES", "true").lower() == "true"
SSH_KEY_PATH = Path(os.environ["FLUX_PRIVATE_KEY_PATH"])


class ApiError(RuntimeError):
    def __init__(self, status, message):
        super().__init__(f"Woodpecker API returned HTTP {status}: {message}")
        self.status = status


def request(method, path, payload=None, allow_missing=False, params=None):
    query = urllib.parse.urlencode(params or {})
    url = f"{API_URL}{path}" + (f"?{query}" if query else "")
    body = None if payload is None else json.dumps(payload).encode()
    req = urllib.request.Request(
        url,
        data=body,
        method=method,
        headers={
            "Authorization": f"Bearer {TOKEN}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            data = response.read()
            return json.loads(data) if data else None
    except urllib.error.HTTPError as error:
        message = error.read().decode(errors="replace")
        if allow_missing and error.code == 404:
            return None
        raise ApiError(error.code, message) from error


def ensure_active_repository():
    full_name = f"{GITEA_OWNER}/app"
    escaped_name = urllib.parse.quote(full_name, safe="")
    repo = request("GET", f"/repos/lookup/{escaped_name}", allow_missing=True)
    if repo is None:
        repo = request("POST", "/repos", params={"forge_remote_id": GITEA_REPO_ID})
        print(f"Activated Woodpecker repository: {full_name}")
    else:
        print(f"Woodpecker repository is already active: {full_name}")
    return repo


def ensure_trusted_volumes(repo_id):
    request("PATCH", f"/repos/{repo_id}", {"trusted": {"volumes": TRUSTED_VOLUMES}})
    state = "enabled" if TRUSTED_VOLUMES else "disabled"
    print(f"Woodpecker trusted volumes are {state} for {GITEA_OWNER}/app")


def ensure_secret(repo_id):
    key = SSH_KEY_PATH.read_text()
    path = f"/repos/{repo_id}/secrets/GIT_SSH_KEY"
    secret = {"name": "GIT_SSH_KEY", "value": key, "events": ["push"]}
    existing = request("GET", path, allow_missing=True)
    if existing is None:
        request("POST", f"/repos/{repo_id}/secrets", secret)
        print("Created Woodpecker repository secret GIT_SSH_KEY")
    else:
        request("PATCH", path, secret)
        print("Updated Woodpecker repository secret GIT_SSH_KEY")


def main():
    if not TOKEN:
        print("Set WOODPECKER_API_TOKEN in .env to finish CI provisioning.")
        print("Sign in to Woodpecker through Gitea, create an API token, save it in .env, then rerun ./scripts/up.sh.")
        return 2
    if not SSH_KEY_PATH.is_file():
        raise RuntimeError(f"Flux private key not found: {SSH_KEY_PATH}")
    try:
        repo = ensure_active_repository()
        ensure_trusted_volumes(repo["id"])
        ensure_secret(repo["id"])
    except ApiError as error:
        if error.status in (401, 403):
            raise RuntimeError("Woodpecker rejected the API token or it lacks repository admin access") from error
        raise
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:  # noqa: BLE001 - report setup errors without hiding them
        print(f"Woodpecker bootstrap failed: {error}", file=sys.stderr)
        sys.exit(1)
