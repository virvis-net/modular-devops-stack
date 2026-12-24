# OpenHands Provider

This provider runs OpenHands Agent Canvas for manually invoked coding tasks.
It is kept separate from the normal stack startup by default and is started
by `./scripts/ai-engineering.sh up`. Conversations are started automatically
by the n8n scheduler after an issue receives `ai/ready`, `ai/code-review`, or
`ai/remediation`.

The Compose service joins the same external Docker network as Gitea and uses a
named Docker volume at `/workspace` for per-issue, per-attempt workspaces. The
scheduler creates one directory for each conversation, and the agent clones
that issue's repository into it before starting the repository's devcontainer.
The devcontainer shares the named volume, so checkouts stay inside Docker
storage without a host checkout bind mount. OpenHands also mounts its local
work area at `/projects` and the host Docker socket so the agent can start app
devcontainers. It does not mount the GitOps checkout.
The launcher creates `workspace/openhands` as the invoking host user for that
work area. Browser configuration is stored under `/projects/.config`, which
is writable by the mapped user. Gitea API and Git requests use Gitea's
`scm:3000` service address;
`host.docker.internal` is available for host services such as native Ollama.
The UI is published on loopback only. See the [AI
Engineering guide](../../../../README.md#ai-engineering)
for startup, credentials, and the end-to-end workflow.

The Gitea token is available to agent processes in this container. Use a
dedicated Gitea account with access to the repositories the agent may work on;
agent-run commands can read the token. Git uses an HTTP authorization header
so credentials are not embedded in the remote URL. The Compose environment
rewrites the host-side localhost and configured Gitea SSH URLs to the internal
HTTP endpoint, so Git does not need an SSH client in the coding-agent
container. The Compose service runs as the host user's UID and GID, which the
launcher detects automatically. Those IDs are also passed to app devcontainers
so the cloned files remain writable. Set `OPENHANDS_UID` and `OPENHANDS_GID`
in `.env` only if you need to override the detected IDs. A one-shot
initialization service aligns volume ownership with those IDs.

OpenHands state is stored in the `${STACK_NAME}-openhands-data` Docker volume.
The configured agent loads saved memory between conversations. The named Ollama
profiles are configured in `config/profiles/`; `settings.json` selects the
active profile.

## Bootstrapped configuration

The one-shot `coding-agent-bootstrap` service deploys JSON resources from
`config/` through the OpenHands API:

- `provider-connections/*.json` define named Ollama provider connections.
  `ollama.json` uses `http://model-host:11434` for the containerized provider;
  `ollama-native.json` uses `http://host.docker.internal:11434`.
- `profiles/*.json` define named LLM profiles. Each profile references a
  provider connection and can select a model, context, temperature, timeout,
  and reasoning settings.
- `agent-profiles/mds-agent.json` defines the agent profile used by n8n.
- `workspaces/ai-engineering.json` registers `/workspace/ai-engineering` as
  the parent directory used by per-conversation workspaces.
- `settings.json` selects the active LLM and agent profiles.

The bootstrap applies resources by name and is safe to rerun. It validates
that deployed profiles use a working provider connection and that the selected
agent profile and workspace settings match the definitions. API keys that
cannot be read back are not treated as a profile change. Existing resources
with names outside this provider's files are left in place.

Set `OPENHANDS_API_KEY` to the key that protects OpenHands API calls. Set
`OLLAMA_PROVIDER=container` or `OLLAMA_PROVIDER=native` to select the matching
provider connection. Set `OPENHANDS_GITEA_TOKEN` and
`OPENHANDS_WOODPECKER_TOKEN` for repository operations and CI status checks.
Set `OPENHANDS_GIT_USER` and `OPENHANDS_GIT_EMAIL` to choose the Git commit
identity used by OpenHands. They default to `GITEA_ADMIN_USER` and
`GITEA_ADMIN_EMAIL`, respectively. `prepare.sh` applies this identity to each
checkout before creating the issue branch.

## Agent helper scripts

The shared scripts mounted below `/opt` keep repository and CI conventions out
of the issue prompt:

- `agent-tools/agent/prepare.sh` clones the issue repository into the current
  conversation workspace, starts the repository's devcontainer, and prepares
  the selected branch. Initial coding starts from `main`; code review and
  remediation check out the existing pull-request branch. Devcontainers should
  use the shared Compose project name `mds-ai-workspace`, since only one issue
  is scheduled at a time and the next preparation stops that project's previous
  containers.
  Compose files named `compose.local.yaml` are reserved for local-only settings
  such as published host ports and are omitted by the AI helpers.
- `agent-tools/agent/reset.sh` and the framework hooks reset or prepare
  application-specific environments.
- `agent-tools/agent/create-pr.sh` creates a pull request through the approved
  Gitea integration; it takes the repository's `owner/name` as its first
  argument.
- `agent-tools/agent/comment-stop.sh` reports stopped work on the issue and
  also takes the repository's `owner/name` first.
- `agent-tools/ci/ci-status.sh` takes the repository's `owner/name` first and
  reads Gitea status for the current checkout or a specified commit.
  `ci-details.sh` reads the corresponding Woodpecker pipeline.
- `agent-tools/dev/run.sh` executes the supported language tools inside the
  development environment.

The reusable workflow prompt lives in
[`prompts/ai-engineer.md`](../../../../orchestration/provider/n8n/prompts/ai-engineer.md).
Each app template carries its framework-specific command rules in
`docs/prompt/ai-engineer.md` and design guidance in `docs/architecture/`.
Edit those files and the JSON resources above before rerunning the AI
Engineering launcher.
