# n8n Orchestration Provider

n8n polls Gitea and starts OpenHands conversations for issues that use the
AI Engineering labels. It is started together with the AI services by
`./scripts/ai-engineering.sh up`; the n8n data persists in the
`${STACK_NAME}-n8n-data` Docker volume.

## AI workflow

The orchestration provider bootstraps three kinds of resources:

- `labels/ai.json` defines the exclusive `ai/*` labels used to advertise and
  claim work.
- `workflows/issue-submitted.json` receives Gitea webhook events and is ready
  to add immediate queue comments when an issue receives `ai/ready`.
- `workflows/issue-scheduler.json` polls open issues once per minute, allows
  only one issue to be in progress, starts the next issue in queue order, and
  updates labels and issue comments as the conversation progresses.
- `datatables/ai-engineering_jobs.schema.json` defines the job-tracking table.
  Existing data tables are preserved; reruns create the table only when absent.

The scheduler uses the following label lifecycle:

1. `ai/ready` makes an issue eligible for processing.
2. `ai/in-progress` claims it before an OpenHands conversation starts.
3. `ai/review` marks a successful branch and pull-request result.
4. `ai/needs-human` marks a failure or a result that needs manual intervention.
5. `ai/do-not-process` can be added to exclude an issue explicitly.

Labels are exclusive within the `ai` scope, so adding one moves the issue to
the corresponding state instead of accumulating states.

## Bootstrapping

`bootstrap/run.sh` runs both bootstrap programs after n8n starts:

- `deploy_gitea.py` finds every visible Gitea repository named `app`, creates
  or updates the AI labels in each repository, and never deletes unrelated
  labels.
- `deploy_n8n.py` waits for the n8n API, creates missing data tables, deploys
  workflows by name, remaps workflow data-table references to current table
  IDs, and activates workflows when `N8N_ACTIVATE_WORKFLOWS=true`.

Set these values in `.env` before startup:

- `N8N_API_KEY`: API key used by the n8n bootstrap.
- `N8N_GITEA_TOKEN`: Gitea token used by n8n to read issues and labels and to
  leave comments.
- `N8N_OPENHANDS_TOKEN`: OpenHands session API key used to inspect profiles,
  workspaces, conversations, and to start coding conversations.

The scheduler derives repository names from open issues and fetches each
repository's label IDs at runtime. The Compose service receives
`STACK_APP`, and Ollama/OpenHands connection settings
as environment variables.

## Prompts and agent behavior

The prompt sent to OpenHands is assembled from:

- `prompts/ai-engineer.md`: general coding, Git, CI, pull-request, reporting,
  and stop rules.
- `prompts/stacks/<app>.md`: stack-specific test, formatter, generator, and
  dependency rules. `STACK_APP` selects the matching file.

Placeholders such as the issue number, title, body, and branch name are
rendered by the issue-scheduler workflow. The general prompt is separate from
the application prompt on purpose: shared automation rules remain stable while
framework-specific commands can evolve independently.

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
- adjust prompt rules in `prompts/ai-engineer.md`; or
- add or update a file under `prompts/stacks/`.

After changing resources, rerun `./scripts/ai-engineering.sh up`. Workflows are
adopted and updated by name. Existing data tables are not altered by the
bootstrap, so column changes require a deliberate migration or recreation.
