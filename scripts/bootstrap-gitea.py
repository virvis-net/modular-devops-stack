#!/usr/bin/env python3
"""Provision the first-run Gitea resources using the configured admin account."""

import base64
import json
import os
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path


BASE_URL = os.environ.get(
    "GITEA_BOOTSTRAP_URL",
    f"http://localhost:{os.environ.get('GITEA_HTTP_PORT', '3000')}",
).rstrip("/")
USERNAME = os.environ["GITEA_ADMIN_USER"]
PASSWORD = os.environ["GITEA_ADMIN_PASSWORD"]
OWNER = os.environ.get("GITEA_ORG", USERNAME)
HTTP_PORT = os.environ.get("GITEA_HTTP_PORT", "3000")
WOODPECKER_PORT = os.environ.get("WOODPECKER_PORT", "8000")
WOODPECKER_HOST = os.environ.get("WOODPECKER_HOST", f"http://host.docker.internal:{WOODPECKER_PORT}").rstrip("/")
SSH_KEY_PATH = Path(os.environ["FLUX_PRIVATE_KEY_PATH"] + ".pub")
ENV_FILE = Path(os.environ["ENV_FILE_PATH"])
APP_REPO_ID_FILE = Path(os.environ["GITEA_APP_REPO_ID_PATH"])


class ApiError(RuntimeError):
    def __init__(self, status, message):
        super().__init__(f"Gitea API returned HTTP {status}: {message}")
        self.status = status


def request(method, path, payload=None, allow_missing=False):
    body = None if payload is None else json.dumps(payload).encode()
    token = base64.b64encode(f"{USERNAME}:{PASSWORD}".encode()).decode()
    req = urllib.request.Request(
        f"{BASE_URL}/api/v1{path}",
        data=body,
        method=method,
        headers={
            "Authorization": f"Basic {token}",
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


def wait_for_api():
    print("Waiting for the authenticated Gitea API...")
    for _ in range(60):
        try:
            request("GET", "/user")
            print("Gitea API is ready")
            return
        except ApiError as error:
            if error.status in (401, 403):
                raise RuntimeError("Gitea rejected GITEA_ADMIN_USER/PASSWORD") from error
        except (urllib.error.URLError, TimeoutError):
            pass
        time.sleep(2)
    raise RuntimeError("Timed out waiting for the Gitea API")


def ensure_owner():
    if OWNER.lower() == USERNAME.lower():
        return
    path = f"/orgs/{urllib.parse.quote(OWNER, safe='')}"
    if request("GET", path, allow_missing=True) is None:
        request("POST", "/orgs", {"username": OWNER, "visibility": "private"})
        print(f"Created Gitea organization: {OWNER}")


def ensure_repository(name):
    path = f"/repos/{urllib.parse.quote(OWNER, safe='')}/{name}"
    existing = request("GET", path, allow_missing=True)
    if existing is not None:
        print(f"Gitea repository exists: {OWNER}/{name}")
        return existing
    endpoint = "/user/repos" if OWNER.lower() == USERNAME.lower() else f"/orgs/{urllib.parse.quote(OWNER, safe='')}/repos"
    existing = request("POST", endpoint, {"name": name, "private": True, "auto_init": False})
    print(f"Created Gitea repository: {OWNER}/{name}")
    return existing


def ensure_oauth_application():
    client = os.environ.get("GITEA_CLIENT", "")
    secret = os.environ.get("GITEA_SECRET", "")
    if bool(client) != bool(secret):
        raise RuntimeError("Set both GITEA_CLIENT and GITEA_SECRET, or leave both blank for bootstrap generation")

    redirects = [
        f"http://localhost:{WOODPECKER_PORT}/authorize",
        f"{WOODPECKER_HOST}/authorize",
        "http://ci-server:8000/authorize",
    ]
    if client:
        print("Using configured Woodpecker OAuth application")
        return

    applications = request("GET", "/user/applications/oauth2")
    existing = next((app for app in applications if app.get("name") == "Woodpecker CI"), None)
    if existing:
        if sorted(existing.get("redirect_uris", [])) != sorted(redirects):
            existing = request(
                "PATCH",
                f"/user/applications/oauth2/{existing['id']}",
                {
                    "name": "Woodpecker CI",
                    "confidential_client": True,
                    "redirect_uris": redirects,
                },
            )
        save_environment({"GITEA_CLIENT": existing["client_id"], "GITEA_SECRET": existing["client_secret"]})
        os.environ["GITEA_CLIENT"] = existing["client_id"]
        os.environ["GITEA_SECRET"] = existing["client_secret"]
        print("Found the existing Woodpecker OAuth application and saved its credentials in .env")
        return

    result = request(
        "POST",
        "/user/applications/oauth2",
        {
            "name": "Woodpecker CI",
            "confidential_client": True,
            "redirect_uris": redirects,
        },
    )
    save_environment({"GITEA_CLIENT": result["client_id"], "GITEA_SECRET": result["client_secret"]})
    os.environ["GITEA_CLIENT"] = result["client_id"]
    os.environ["GITEA_SECRET"] = result["client_secret"]
    print("Created Woodpecker OAuth application and saved credentials in .env")


def save_environment(values):
    existing = ENV_FILE.read_text()
    output = []
    written = set()
    for line in existing.splitlines():
        key = line.partition("=")[0]
        if key in values:
            if key not in written:
                output.append(f"{key}={values[key]}")
                written.add(key)
        else:
            output.append(line)
    for key, value in values.items():
        if key not in written:
            output.append(f"{key}={value}")
    descriptor, temporary_path = tempfile.mkstemp(prefix=".env.", dir=ENV_FILE.parent)
    try:
        with os.fdopen(descriptor, "w", encoding="utf-8") as temporary_file:
            temporary_file.write("\n".join(output) + "\n")
        os.chmod(temporary_path, 0o600)
        os.replace(temporary_path, ENV_FILE)
    finally:
        if os.path.exists(temporary_path):
            os.unlink(temporary_path)


def ensure_deploy_key():
    public_key = SSH_KEY_PATH.read_text().strip()
    keys = request("GET", f"/repos/{urllib.parse.quote(OWNER, safe='')}/gitops/keys")
    for key in keys:
        if key.get("key", "").strip() == public_key:
            if not key.get("read_only", True):
                print("Flux deploy key already has write access")
                return
            raise RuntimeError("The Flux key exists as read-only; remove it from Gitea and rerun setup")
    request(
        "POST",
        f"/repos/{urllib.parse.quote(OWNER, safe='')}/gitops/keys",
        {"title": "Flux bootstrap", "key": public_key, "read_only": False},
    )
    print("Added the Flux deploy key to the gitops repository with write access")


def main():
    if not PASSWORD:
        raise RuntimeError("Set GITEA_ADMIN_PASSWORD in .env before running first-run setup")
    if not SSH_KEY_PATH.is_file():
        raise RuntimeError(f"Flux public key not found: {SSH_KEY_PATH}")
    wait_for_api()
    ensure_owner()
    app_repository = ensure_repository("app")
    ensure_repository("gitops")
    APP_REPO_ID_FILE.parent.mkdir(parents=True, exist_ok=True)
    APP_REPO_ID_FILE.write_text(f"{app_repository['id']}\n")
    ensure_oauth_application()
    ensure_deploy_key()
    print(f"Gitea first-run resources are ready for {OWNER}")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:  # noqa: BLE001 - report setup errors without hiding them
        print(f"Gitea bootstrap failed: {error}", file=sys.stderr)
        sys.exit(1)
