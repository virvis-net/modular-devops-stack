# n8n Orchestration Provider

n8n polls Gitea and starts OpenHands conversations for issues that use the
AI Engineering labels. It is started together with the AI services by
`./scripts/ai-engineering.sh up`; the n8n data persists in the
`${STACK_NAME}-n8n-data` Docker volume.

## AI workflow

The orchestration provider bootstraps the following resources:

- `labels/ai.json` defines the exclusive `ai/*` labels used to advertise and
  claim work.
- `workflows/issue-label-updated.json` handles issue label updates and adds an
  immediate queue comment when an issue receives `ai/ready`.
- `workflows/issue-scheduler.json` polls open issues once per minute, allows
  only one issue to be in progress, starts the next issue in queue order, and
  updates labels and issue comments as the conversation progresses.
- `datatables/ai-engineering_jobs.schema.json` defines the job-tracking table.
  Existing data tables are preserved; reruns create the table only when absent.

The scheduler uses the following label lifecycle:

1. `ai/ready` makes an issue eligible for processing.
2. `ai/in-progress` claims it before an OpenHands conversation starts.
3. `ai/code-review` starts an AI review for a verified pull request.
4. `ai/remediation` starts a follow-up coding pass on the pull request branch.
5. `ai/review` marks a pull request that needs no further AI changes.
6. `ai/needs-human` retries the current phase up to `AI_MAX_ATTEMPTS` runs,
   then marks the issue for manual intervention.
7. `ai/do-not-process` can be added to exclude an issue explicitly.

Coding and remediation require both a verified PR and a valid final report
before the issue enters `ai/code-review`. Code review requires either
`CODE_REVIEW_REQUIRED` or `CODE_REVIEW_CLEAR` in its final response.

Labels are exclusive within the `ai` scope, so adding one moves the issue to
the corresponding state instead of accumulating states.

## Bootstrapping

`bootstrap/run.sh` runs both bootstrap programs after n8n starts:

- `deploy_gitea.py` finds every visible Gitea repository named `app`, creates
  or updates the AI labels and the `AI Engineering issue notifications`
  webhook in each repository. It adopts an existing Gitea hook already
  targeting the n8n endpoint, and never deletes unrelated labels or hooks.
- `deploy_n8n.py` waits for the n8n API, creates missing data tables, deploys
  workflows by name, remaps workflow data-table references to current table
  IDs, and activates workflows when `N8N_ACTIVATE_WORKFLOWS=true`.

Set these values in `.env` before startup:

- `GITEA_API_TOKEN`: token for an account with the **Administrator** role on
  each `app` repository, which is required to manage its labels and webhook.
- `N8N_API_KEY`: API key used by the n8n bootstrap.
- `N8N_GITEA_TOKEN`: Gitea token used by n8n to read issues and labels and to
  leave comments.
- `N8N_OPENHANDS_TOKEN`: OpenHands session API key used to inspect profiles,
  workspaces, conversations, and to start coding conversations.
- `AI_MAX_ATTEMPTS`: maximum number of coding runs for an issue, including the
  first run in each coding phase (defaults to `5`).
Gitea sends issue events to `http://orchestration:5678/webhook/gitea` over the
shared Docker network. Its security allowlist explicitly permits that internal
destination. The bootstrap enables the `issues` event on every visible `app`
repository and updates that hook on reruns. The polling scheduler
continues to process queued issues if an individual webhook delivery fails.

The scheduler derives repository names from open issues and fetches each
repository's label IDs at runtime. The Compose service receives Ollama and
OpenHands connection settings as environment variables.

## Prompts and agent behavior

The scheduler selects a prompt for each agent phase:

- `prompts/ai-engineer.md` handles initial coding from `main`, including tests,
  commits, CI, and pull request creation.
- `prompts/ai-code-review.md` prepares a fresh workspace on the existing PR
  branch, performs a read-only review, and requires a completion marker.
- `prompts/ai-remediation.md` prepares a separate attempt workspace from the
  existing PR branch, applies review feedback, and updates the existing PR.

The scheduler validates the required report fields after coding and
remediation. A missing or malformed report sends the issue through the normal
retry limit.

Coding prompts direct the agent to read application guidance in `docs/prompt/`
and relevant architecture blueprints in `docs/architecture/` from the issue's
repository workspace. Each app template supplies stack-specific test,
formatter, generator, dependency, and code-location rules.

Each app template supplies `docs/prompt/ai-engineer.md` with stack-specific
test, formatter, generator, dependency, and code-location rules.

Placeholders such as the issue number, title, body, review comments, and branch
names are rendered by the issue-scheduler workflow. Stack-specific guidance
lives with each app template, so the orchestrator does not need a stack
selector.

The prompt directs the agent to use the scripts mounted into OpenHands:

- `/opt/agent/prepare.sh` prepares a clean task branch and development
  environment.
- `/opt/ci/ci-status.sh` obtains authoritative Woodpecker status.
- `/opt/agent/create-pr.sh` creates and verifies the pull request.
- `/opt/agent/comment-stop.sh` reports a stopped job on the issue.

## Extending the workflow

Edit the JSON files rather than changing the n8n UI by hand for reproducible
changes:

- add or rename labels in `labels/`;
- add a workflow JSON file under `workflows/`;
- add a `*.schema.json` file under `datatables/` for a new table;
- adjust shared prompt rules in `prompts/ai-engineer.md`; or
- update `docs/prompt/ai-engineer.md` or architecture blueprints in an app
  template.

After changing resources, rerun `./scripts/ai-engineering.sh up`. Workflows are
adopted and updated by name. Existing data tables are not altered by the
bootstrap, so column changes require a deliberate migration or recreation.
