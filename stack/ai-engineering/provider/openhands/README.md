# OpenHands Provider

This provider runs OpenHands Agent Canvas for manually invoked coding tasks.
It is kept separate from the normal stack startup by default and is started
by `./scripts/ai-engineering.sh up`. Conversations are started automatically
only by the n8n scheduler after an issue receives `ai/ready`.

The Compose service joins the same external Docker network as Gitea, mounts
the app checkout at `workspace/app` and a dedicated local work area at
`/projects`. It mounts the host Docker socket for supported development and
test workflows and does not mount the GitOps checkout.
The launcher creates `workspace/openhands` as the invoking host user for that
work area. Browser configuration is stored under `/projects/.config`, which
is writable by the mapped user. Gitea API and Git requests use Gitea's
`scm:3000` service address;
`host.docker.internal` is available for host services such as native Ollama.
The UI is published on loopback only. See the [AI
Engineering guide](../../../../README.md#ai-engineering)
for startup, credentials, and the end-to-end workflow.

The Gitea token is available to agent processes in this container. Use a
dedicated Gitea account with access only to the app repository; agent-run
commands can read the token. Git uses an HTTP authorization header so
credentials are not embedded in the remote URL. The Compose environment
marks `workspace/app` as a safe Git directory and rewrites the host-side
localhost and configured Gitea SSH URLs to the internal HTTP endpoint, so Git
does not need an SSH client in the coding-agent container. The Compose service
runs as the host user's UID and GID, which the launcher detects automatically,
so the mounted checkout and its `.git` directory remain writable without
changing their permissions. Set `OPENHANDS_UID` and `OPENHANDS_GID` in `.env`
only if you need to override the detected IDs. A one-shot initialization
service aligns ownership of the private OpenHands state volume with those IDs;
it does not mount or change the app checkout.

OpenHands state is stored in the `${STACK_NAME}-openhands-data` Docker volume.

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
- `workspaces/app.json` registers `workspace/app` as the coding workspace.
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

## Agent helper scripts

The shared scripts mounted below `/opt` keep repository and CI conventions out
of the issue prompt:

- `agent-tools/agent/prepare.sh` checks repository state, starts the
  application development environment, updates `main`, and creates the issue
  branch.
- `agent-tools/agent/reset.sh` and the framework hooks reset or prepare
  application-specific environments.
- `agent-tools/agent/create-pr.sh` creates a pull request through the approved
  Gitea integration; it takes the repository's `owner/name` as its first
  argument.
- `agent-tools/agent/comment-stop.sh` reports stopped work on the issue and
  also takes the repository's `owner/name` first.
- `agent-tools/ci/ci-status.sh` takes the repository's `owner/name` first and
  reads Gitea status for the current or a specified commit. `ci-details.sh`
  reads the corresponding Woodpecker pipeline.
- `agent-tools/dev/run.sh` executes the supported language tools inside the
  development environment.

The reusable workflow prompt lives in
[`prompts/ai-engineer.md`](../../../../orchestration/provider/n8n/prompts/ai-engineer.md).
Each app template carries its framework-specific command rules in
`docs/prompt/ai-engineer.md` and design guidance in `docs/architecture/`.
Edit those files and the JSON resources above before rerunning the AI
Engineering launcher.
