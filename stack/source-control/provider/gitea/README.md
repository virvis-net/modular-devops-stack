# Gitea Provider (Source Control Layer)

This folder contains the Gitea service used by the current local stack.

## Components
- docker-compose.yaml — runs the Gitea service
- `mds-gitea-data` Docker volume — persistent storage for repositories and
  configuration (the prefix follows `STACK_NAME`)
- The Compose file includes a commented bind-mount alternative under
  `data/` for users who prefer to inspect files directly.

The stack uses Gitea to host the `app` and `gitops` repositories. Woodpecker
uses Gitea OAuth for sign-in. Flux and the app pipeline use the same SSH
deploy key to update the GitOps repository; add its public key as a
write-enabled deploy key during setup. See the [main
README](../../../../README.md) for initial account and repository setup.

When AI Engineering is enabled, its bootstrap adds an issue webhook to every
visible repository named `app`. Gitea delivers events to n8n over the shared
Docker network; the security host allowlist permits the `orchestration:5678`
destination. The Gitea account whose token is used for bootstrap needs the
**Administrator** role on each app repository to create or update its webhook.
