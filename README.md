# Modular DevOps Stack

A local-first AI engineering platform for building, delivering, and observing
applications across composable stacks. It combines source control, CI, container
delivery, Kubernetes, GitOps, ingress, observability, and issue-driven AI coding
workflows.

## Overview

Modular DevOps Stack is a local-first **platform for AI-assisted software
engineering**, built on a composable DevOps foundation. It brings together
source control, CI, container delivery, Kubernetes, GitOps, ingress, and
observability, with Go, Laravel, and Vue application stacks and an optional
issue-to-pull-request workflow. Use it to learn, experiment, and extend the
systems that support AI-assisted development. It is not a turnkey,
provider-independent production platform.

The current example is built from Gitea, Woodpecker CI, a local Docker
registry, k3d, Flux, ingress-nginx, and a Kubernetes observability stack. The
delivery flow, described in terms of component responsibilities, is:

1. A change to the application source code triggers automated tests.
2. A change to the release branch triggers the CI system, which builds and
   publishes an application image, records its immutable digest, and updates
   the desired configuration for staging.
3. A GitOps reconciler applies that exact image digest to staging.
4. To promote a validated image, update production's desired configuration to
   use the same digest. The reconciler then applies that image to production.

The observability layer combines telemetry from metrics, logs, and distributed
traces into a unified view. Grafana integrates Prometheus, Loki, and Tempo,
allowing developers to follow requests from ingress through application
services, correlate traces with logs and metrics, and investigate application
behaviour across multiple services, and even across several stacks when running
a multi-stack setup, such as tracing a request from a frontend application to a
backend API and back again.

An optional AI Engineering layer adds n8n issue orchestration, OpenHands coding
sessions, and Ollama models. Gitea issues with AI labels are queued and
processed automatically: the coding agent prepares a branch, implements and
tests the change, checks CI, and opens a pull request. An AI code-review pass
can then inspect the pull request, and an AI remediation pass can apply its
recommendations before the pull request reaches human review and approval.
Containerised Ollama or a native host Ollama instance can provide the model.

The stack is designed for local development and can run multiple application
stacks side by side. Shared Gitea, Woodpecker, and registry services, plus
cross-stack telemetry, support workflows that span a frontend and backend.
Each component and example app can be inspected and adapted independently.

### Key capabilities

- Source control with Gitea
- CI/CD with Woodpecker
- GitOps delivery with Flux
- Local Kubernetes via k3d
- Observability with Grafana, Prometheus, Loki and Tempo
- AI Engineering with n8n, OpenHands and Ollama

## Prerequisites

- Docker Engine/Desktop with Docker Compose
- k3d, kubectl, Git, and OpenSSH client tools
- Python 3
- Available host ports configured by `K3D_CLUSTER_PORT` (default `80`),
  `K3D_CLUSTER_PORT_SSL` (`443`), `GITEA_SSH_PORT` (`2222`),
  `GITEA_HTTP_PORT` (`3000`), `REGISTRY_PORT` (`5000`), and
  `WOODPECKER_PORT` (`8000`)

A repository setup helper script renders the app and GitOps templates using the
relevant stack, registry, Gitea SSH, and cluster settings from `.env`.

## Security considerations

This project is intended for a trusted development environment. The Woodpecker
agent mounts the host Docker socket so pipelines can build images, and the
OpenHands agent mounts it to start repository devcontainers. Code run by either
agent can control the Docker daemon and may gain broad access to the host. Only
run repositories and issue tasks you trust; use dedicated, least-privileged
tokens for the AI workflow.

The OpenHands and n8n Compose port mappings do not specify a host address, so
Docker may publish those services on all host interfaces. The documented
`localhost` URLs work on the host, but do not imply that access is limited to
the host. Bind browser-facing ports to `127.0.0.1` when local-only access is
intended. Before binding OpenHands this way, route n8n's OpenHands API requests
through the internal `coding-agent:8000` Compose address; they currently use
the host gateway and published port. Grafana dashboards and the Mailpit inbox
also have unauthenticated access, as described in the Observability section.

## Initial installation

The core steps below install a single stack with a simple Go app using
default port values. Leave other optional settings unchanged unless a note
specifically asks you to configure them. Alternative app templates,
single-repository rendering, Laravel secrets, and multi-stack telemetry are
marked **Optional** and are not needed for basic functionality.

### 1. Configure the environment and start setup

```sh
cp .env.example .env
```

In `.env`, set `GITEA_ADMIN_PASSWORD`. The default admin user is `mds-admin`,
and `GITEA_ORG` follows that username. During first-run setup, choose the app
template from the prompt; `STACK_APP` sets the setup selection default (Go
unless changed). Keep the default ports if they are available; change only a
port that conflicts with another service on your host.

Start the setup script:

```sh
./scripts/up.sh
```

On a new installation, `up.sh` starts Gitea and provisions the admin account,
the `app` and `gitops` repositories, Woodpecker OAuth, and the Flux deploy key
from `.env` and generated local state. It renders both repositories, pushes the
initial GitOps files, and continues through provider, cluster, and Flux setup.
Generated OAuth credentials are written to `.env`, which is ignored by Git and
restricted to the current user by the setup script.

### 2. Authorize Woodpecker and finish CI setup

After the first run, open Woodpecker at
[http://localhost:8000](http://localhost:8000) (replace the port with
`WOODPECKER_PORT` if you changed it). Sign in through Gitea and authorize the
Woodpecker application. Create a Woodpecker API token and set
`WOODPECKER_API_TOKEN` in `.env`. Use the account named by
`WOODPECKER_ADMIN` so the token can activate the repository and configure its
trusted setting and secret.

Rerun the setup script:

```sh
./scripts/up.sh
```

The script activates `<GITEA_ORG>/app`, adds the Flux private key as the
`GIT_SSH_KEY` repository secret, applies the `WOODPECKER_TRUSTED_VOLUMES`
setting, and pushes the rendered app repository to start its pipeline. The
default enables trusted volumes because the sample pipeline mounts the host
Docker socket. Set `WOODPECKER_TRUSTED_VOLUMES=false` if you do not want that
access; the sample pipeline will then need adjustment.

For `START_LOCAL_PROVIDERS=false`, this checkout uses Gitea, Woodpecker, and
the registry owned by another checkout. It does not create resources in those
shared services: create this stack's organization and repositories, add the
Flux deploy key to `gitops`, and push the initial GitOps files. Repository
activation, trusted-volume configuration, and the `GIT_SSH_KEY` secret also
remain manual in this mode.

With the default storage settings, the first run creates fresh named volumes.

#### Optional: use another app template

The Go template is the default selection. Choose Laravel or Vue at the
first-run prompt, or set `STACK_APP` in `.env` to make either the default.
The renderer can also be run manually with a template name:

```sh
# Laravel
./scripts/copy-templates.sh laravel

# Vue
./scripts/copy-templates.sh vue
```

The Go, Laravel, and Vue Dev Container configurations map
`host.docker.internal` to the Docker host gateway for container-side
development. To run the rendered app locally, open `workspace/app` in VS Code
and choose **Dev Containers: Reopen in Container**. See each template's README
for its runtime and development details. The Vue/Laravel two-stack example
also requires API URL and CORS changes; see the
[Vue template README](./templates/app-vue/README.md) and
[Laravel template README](./templates/app-laravel/README.md).

#### Optional: render one repository separately

For an initial partial render, use `--app-only` or `--gitops-only` and clone
only that repository. Choose one command:

```sh
./scripts/copy-templates.sh --app-only
# or
./scripts/copy-templates.sh --gitops-only
```

Initial render destinations must be empty Git clones. Single-target rendering
can also refresh an existing clone, but it must be clean, including untracked
files. After a template or `.env` change, rendering overwrites generated files
without deleting files left by a previous template; review the resulting diff
before committing.

### 3. Verify the default delivery flow

> **Laravel only:** Create the database secret using the
> [Laravel database Secret](#laravel-database-secret) instructions before the
> app deployment completes.

The push triggers the CI pipeline, which runs the tests and, on `main`, builds
and pushes the image to the registry. The pipeline records the new image
digest in GitOps, and Flux deploys it to the staging environment.

#### Verify CI pipeline

In Woodpecker confirm that the test step passes. Since the push was to `main`,
Woodpecker also builds and pushes the image, then updates the staging digest
in GitOps. Check Gitea to see a commit with a message similar to
`ci: deploy app digest sha256:... to staging`.

Flux should now deploy that revision to the `staging` namespace. You can check
Flux and staging in this checkout's cluster with:

```sh
source .env
KUBECTL_CONTEXT="k3d-${K3D_CLUSTER_NAME}"
kubectl --context "$KUBECTL_CONTEXT" get kustomizations -n flux-system
kubectl --context "$KUBECTL_CONTEXT" get pods,services,ingress -n staging
```

#### Open the application in the browser

When the staging pod is ready, open the staging URL
[http://staging.localhost](http://staging.localhost) (add the port of
`K3D_CLUSTER_PORT` if you changed it). The sample app should display
its greeting.

#### Monitoring

After Flux reconciles the monitoring resources, generate some app traffic and
open Grafana at [http://monitoring.localhost](http://monitoring.localhost).
Prometheus scrapes every 15 seconds; the request-rate and latency panels need
traffic to show meaningful values.

#### Notifications

Finally, open Mailpit at
[http://notifications.localhost](http://notifications.localhost).
On a fresh install, expect to see 'FIRING' notifications followed by their
corresponding 'RESOLVED' notifications. These startup alerts are reassuring:
they show that Prometheus detected temporary conditions while services were
starting, and that Alertmanager delivered both the alert and its resolution
to Mailpit. If an alert remains firing after startup, investigate it.

### Optional: Prepare Laravel or multi-stack secrets

#### Laravel database Secret

The default Go stack does not need an application Secret. If you selected the
Laravel template, create its `app-database` Secret after Flux has created the
`staging` namespace and before verifying the deployment below. From the
framework checkout, the helper can generate it without putting credentials in
Git.

```sh
source .env
./scripts/setup-stack-secrets.sh --database-only \
  --database-context "k3d-${K3D_CLUSTER_NAME}"
```

The namespace defaults to `staging`. Create the production Secret only after
the production namespace exists, adding `--database-namespace production`.
The helper preserves an existing database Secret; if one is missing while a
MariaDB PVC exists, it asks before creating new credentials. See the
[Laravel template README](./templates/app-laravel/README.md) for manual secret
creation and database access.

#### Cross-stack Collector authentication

For multiple stacks, set the `OTEL_CENTRAL_*` values in each stack's `.env`
before rendering its GitOps repository. Once Flux has created the central
ingest Ingress and the Collector Deployments, run the helper replacing the
context value for the forwarder cluster. You can list contexts using
`kubectl config get-contexts`.

```sh
source .env
./scripts/setup-stack-secrets.sh \
  --central-context "k3d-${K3D_CLUSTER_NAME}" \
  --forwarder-context k3d-mds-forwarder-cluster \
  --collector-scheme http \
  --central-port 80 \
  --collector-only
```

Use the central stack's actual published port for both `--central-port` and
`OTEL_CENTRAL_COLLECTOR_ENDPOINT`. Add a `--forwarder-context` for each
application stack sending telemetry. For one Laravel forwarder, omit
`--collector-only` to also create its staging database Secret; with multiple
forwarders, pass `--database-context` for each Laravel stack that needs one.
Use `--database-only` when setting up database credentials without Collector
authentication. The helper uses temporary containers for `htpasswd` and
mkcert, so neither utility needs to be installed on the host. HTTP matches the
`.env.example` endpoint and sends credentials and telemetry without
encryption, so use it only on a trusted local network. HTTPS is an
alternative; change the endpoint and `--collector-scheme` to `https` and use
the central HTTPS port.

This helper manages Kubernetes Secrets and restarts forwarding Collectors so
they reload client auth; it does not edit GitOps. See the [Collector setup
guide](stack/monitoring/provider/kubernetes/README.md) for per-stack settings,
the multi-stack flow, and manual commands. Re-render and push changed GitOps
settings separately. The central receiver Secret is updated on each run:
enter the existing shared forwarder password to keep other clients working,
or choose a new password and update every forwarder's client Secret. After
deleting and recreating a k3d cluster, local-path data may remain in the
Docker storage volume but its Kubernetes PVC metadata is not restored
automatically.

## Normal usage

After installation, push app changes to a branch to run tests. Push or merge
to `main` to build and publish an image and update the staging digest. Check
the Woodpecker pipeline and wait for Flux to deploy the image before testing
the staging app. Generate traffic to populate the metrics dashboard and use
Grafana Explore to inspect logs, traces, and Kubernetes events.

> Grafana dashboards are available without signing in. To use Explore, sign
> in with the default username and password (`admin` / `admin`). Grafana may
> ask you to change the password on first login.

### Release to production

Production is opt-in and is not reconciled until enabled in GitOps. To promote
the tested staging image:

1. In `workspace/gitops`, pull the latest `main`.
2. Copy the complete `digest: sha256:...` value from
   `apps/app/overlays/staging/kustomization.yaml` into the `images` section of
   `apps/app/overlays/production/kustomization.yaml`, replacing its initial
   `newTag: "latest"` entry with `digest`.
   If you selected Laravel, follow its README to prepare the production
   namespace and `app-database` Secret, then set the migration image digest,
   release-specific Job suffix, and Flux dependency before enabling production.
3. Add `- environments/production` to the `resources` list in
   `clusters/${K3D_CLUSTER_NAME}/kustomization.yaml`.
4. Confirm that the staging and production overlays specify the same digest,
   then commit and push the changes to GitOps `main`. Flux will deploy the
   already-tested image to the `production` namespace; no image rebuild occurs.

For an additional review or approval gate, make these changes on a separate
branch and open a pull request to `main` instead. Flux deploys the image after
the promotion reaches `main`.

After reconciliation, verify production in this checkout's cluster:

```sh
source .env
kubectl --context "k3d-${K3D_CLUSTER_NAME}" \
  get pods,services,ingress -n production
```

Then open [http://production.localhost](http://production.localhost) (add the
port of `K3D_CLUSTER_PORT` if you changed it).

> Staging and production each run in a separate Kubernetes namespace, with
> their own app Deployments, Services, Ingresses, and configuration. The Laravel
> template also provisions a MariaDB database and Redis cache independently in
> each environment; its application README describes the required Kubernetes
> Secret setup and database migration. It also deploys a separate Redis-backed
> queue worker, configured through the template's GitOps component. Other app
> templates can add environment-specific dependencies and workloads the same
> way. In Kubernetes, a PersistentVolumeClaim (PVC) is a request for storage
> that a workload can use; stateful services should have a separate claim for
> each environment. The environments still share one local k3d cluster and
> host, so namespaces provide logical separation, not a strong security
> boundary. Use separate clusters where stronger isolation is required.

### Pausing or tearing down the stack

To pause the lab and resume it later with its Kubernetes resources intact, run:

```sh
./scripts/stop.sh
```

This stops the k3d cluster and, when this checkout owns them, the Gitea,
Woodpecker, and registry containers. It does not delete containers, the
cluster, volumes, or network. If `START_LOCAL_PROVIDERS=false`, shared
providers are left running. Run `./scripts/up.sh` to start the stopped
providers and cluster again.

Use `./scripts/down.sh` only when you intend to **delete and recreate the k3d
cluster**, for example to discard its Kubernetes configuration, rebuild it
from scratch, or apply a changed cluster definition. It prompts you to type
the configured cluster name. Use `./scripts/down.sh --yes` only when an
unattended teardown is intentional.
The script deletes the cluster and its Kubernetes metadata, then removes this
checkout's local provider containers. It does not delete Docker data volumes.
When using shared providers (`START_LOCAL_PROVIDERS=false`), it leaves those
providers and their network running.

After teardown, `./scripts/up.sh` creates a new cluster and Flux reapplies the
GitOps-managed resources. Kubernetes-only state, including manually created
Secrets, is deleted and must be recreated. The `<K3D_CLUSTER_NAME>-storage`
Docker volume remains, but Kubernetes PVC metadata is not restored and its
data is not automatically reattached to the new cluster. Do not treat that
leftover volume as a backup or assume its contents will be recovered.

Gitea, Woodpecker, and registry data are in the named volumes
`<STACK_NAME>-gitea-data`, `<STACK_NAME>-woodpecker-data`, and
`<STACK_NAME>-registry-data` (`mds` is the default stack name). The
`<K3D_CLUSTER_NAME>-storage` volume is mounted on every k3d node. These
volumes persist across both stop and teardown. Remove a volume with
`docker volume rm` only when you explicitly intend to delete its contents.

The Compose files show a commented bind-mount alternative for each provider.
k3d's `cluster.yaml` also includes a commented host-folder alternative. To make
data visible in the repository, replace the named-volume entry with the
corresponding bind-mount entry. Each storage option has its own data; changing
between them does not copy or migrate existing data.

### Restarting after a host or Docker restart

Run `./scripts/up.sh` to resume the stack. It starts the Compose providers,
starts the existing k3d cluster if needed, selects its kubectl context, and
waits for all cluster nodes to become Ready before applying ingress and
bootstrapping Flux.

## Sharing providers across stacks

Each checkout starts its own Gitea, Woodpecker, and registry by default. To use
one set of these services for multiple stacks, choose one checkout to own them
and configure the other checkout(s) as clients:

1. In every checkout, use a unique `STACK_NAME` and `K3D_CLUSTER_NAME`, but set
   `NETWORK_NAME` to the same Docker network name. The provider-owning checkout
   keeps `START_LOCAL_PROVIDERS=true`; set it to `false` in each client.
2. Set `GITEA_HTTP_PORT`, `GITEA_SSH_PORT`, `WOODPECKER_PORT`, and
   `REGISTRY_PORT` to the provider owner's port values in every checkout.
   Only the owner publishes those ports; clients use them to reach the shared
   services. Keep each cluster's ingress ports unique.
3. Start the owner and complete its normal Gitea, Woodpecker OAuth, and
   registry setup first. In the shared Gitea instance, create a distinct
   organization for each stack, with `app` and `gitops` repositories in each.
   Set each checkout's `GITEA_ORG` and `GITOPS_REPO_URL` to its own
   organization and GitOps repository, add that stack's Flux deploy key to
   that repository, and activate each app repository in Woodpecker.
4. Start each client checkout. Its setup waits for the owner's Gitea and
   bootstraps that cluster's Flux against the shared Docker network. The shared
   registry receives the sample pipelines' `app` images, tagged by commit SHA;
   each stack's GitOps repository is updated independently.

The shared Docker network lets both k3d clusters reach Gitea and the registry
directly. Keep the provider owner running while client clusters use it. Run
`down.sh` for clients before shutting down the owner; client shutdown leaves
the shared providers and network alone. If other containers remain attached,
the owner's shutdown also leaves the network in place. This shared network and
the Woodpecker agent's Docker socket are appropriate only for this trusted
local lab.

## Observability

The Kubernetes monitoring provider deploys Prometheus, Grafana, Loki, Tempo,
an OpenTelemetry Collector, kube-state-metrics, a Kubernetes event exporter,
Alertmanager, and Mailpit. The server templates expose `/healthz` and `/readyz`
for Kubernetes probes, export request and runtime metrics, and send traces over
OTLP. The Go and Laravel templates also export logs written by the application;
the Laravel starter writes a fixed info log for each successful `/api/hello`
request. Prometheus collects app, cluster, node, ingress, and Collector
metrics; emitted app logs and Kubernetes events go to Loki, while traces go to
Tempo. Grafana connects these signals so requests can be investigated across
metrics, logs, and traces. The Vue template adds browser spans through its
local Collector and can be paired with a Laravel API in another stack. When
adapting the Vue template, replace example screens and workflows as needed
while preserving its shared platform integrations. Its [web application
blueprint](templates/app-vue/docs/architecture/web-blueprint.md) documents
the architecture and conventions.

After rendering the provider into GitOps and allowing Flux to reconcile:

- Open the provisioned dashboards and Explore at
  `http://monitoring.localhost:<K3D_CLUSTER_PORT>/`.
- Open the local alert notification inbox at
  `http://notifications.localhost:<K3D_CLUSTER_PORT>/`.
- Use Grafana Explore with Loki query
  `{service_name="app"} | trace_id != ""` for app request logs, or
  `{job="kubernetes-events"}` for Kubernetes events. Follow trace links to
  Tempo and metric exemplars back to traces.
- Prometheus remains internal. To inspect its alert rules or query metrics,
  forward its Service in this checkout's cluster:

  ```sh
  source .env
  kubectl --context "k3d-${K3D_CLUSTER_NAME}" \
    port-forward -n monitoring service/prometheus 9090:9090
  ```

  Then open `http://localhost:9090/alerts`. Use a different local port when
  forwarding Prometheus from multiple stacks at once.

Prometheus alerts on scrape targets remaining down, elevated app 5xx rates,
image-pull failures, and crash loops. Alertmanager sends firing and resolved
notifications to the local Mailpit inbox. The [monitoring provider
documentation](stack/monitoring/provider/kubernetes/README.md) includes alert
testing steps, Loki queries, retention, storage, and configuration details.

This single-replica local setup is intended for a trusted development
environment, not production. Grafana dashboards are viewable without signing
in, but Explore requires a login; the Mailpit inbox has no authentication.
Loki and Tempo use local PVCs with finite retention, and those volumes are not
backups. Prometheus data uses ephemeral pod storage.

## AI Engineering

The optional AI Engineering setup watches Gitea issues, starts an OpenHands
coding agent through n8n, and runs the model in Ollama. Bootstrap jobs
configure labels and issue webhooks for every visible Gitea repository named
`app`, n8n workflows and data tables, and OpenHands provider connections,
profiles, and workspaces. The scheduler resolves each issue's repository, so
one shared Gitea instance can serve multiple app repositories. Dedicated agent
scripts handle repository preparation, CI checks, pull-request creation, and
stopped-work reporting.

Before starting, generate or retrieve these values:

- a Gitea API token for an account with the **Administrator** role on every
  app repository, so bootstrap can manage its labels and webhook;
- an OpenHands API key for n8n and the OpenHands bootstrap;
- a Woodpecker API token for CI status checks by the coding agent; and
- an n8n API key for the n8n bootstrap.

Add the values to `.env` as `GITEA_API_TOKEN`, `OPENHANDS_API_KEY`, `OPENHANDS_WOODPECKER_TOKEN`, and `N8N_API_KEY`. `N8N_GITEA_TOKEN` and `N8N_OPENHANDS_TOKEN` can use the Gitea and OpenHands values respectively. Use dedicated accounts and tokens with the required repository roles. The containerised Ollama provider is selected by `OLLAMA_PROVIDER=container`; native Ollama remains available with `OLLAMA_PROVIDER=native`.

Build and start the AI Engineering services:

```sh
./scripts/ai-engineering.sh up
```

The script starts OpenHands and n8n, pulls the configured Ollama model when
needed, and waits for the model host and writable workspace. The one-shot
bootstrap jobs run asynchronously and may still be running when the command
returns. Check `./scripts/ai-engineering.sh logs` for successful bootstrap
completion before submitting work. OpenHands is available at
[http://localhost:8001/canvas](http://localhost:8001/canvas) (replace the port
with `OPENHANDS_PORT` if you changed it) and n8n at
[http://localhost:5678](http://localhost:5678) (replace the port with
`N8N_PORT` if you changed it).

To submit work, create or edit an issue in any bootstrapped `app` repository
with clear, specific instructions and assign the `ai/ready` label. A Gitea
webhook posts an immediate queue comment; the scheduler polls open issues every
minute and processes the oldest queued issue when no AI job is already in
progress. It changes the AI label through `ai/in-progress`, `ai/code-review`,
`ai/remediation`, `ai/review`, or `ai/needs-human` as work progresses while
preserving unrelated issue labels. Initial coding and remediation attempt
workspaces are persistent and separate; code review uses a fresh workspace on
the existing pull-request branch. The agent can refine its implementation
iteratively and load its saved memory. A successful initial coding run creates
the pull request; remediation updates the existing pull request, and a
successful code-review pass marks it ready for human review; human approval
and merge are still required.

Stop the AI services without deleting their data:

```sh
./scripts/ai-engineering.sh down
```

Use `./scripts/ai-engineering.sh status` or `logs` to inspect them.

### Component details

The bootstrapped resources and extension points are documented with their providers:

- [n8n orchestration](stack/orchestration/provider/n8n/README.md): workflows, labels, data-table schema, issue prompt, scheduling, and customization;
- [OpenHands coding agent](stack/ai-engineering/provider/openhands/README.md): provider connections, profiles, workspace settings, agent tools, and prompt-independent helper scripts;
- [Ollama model host](stack/model-host/provider/ollama/README.md): containerised and native model hosting;
- [Gitea source control](stack/source-control/provider/gitea/README.md): repository, account, token, and webhook integration;
- [Woodpecker CI](stack/ci/provider/woodpecker/README.md): pipeline execution and the CI status helpers used by the agent.

To adapt the system, edit the JSON resources and prompt files documented in those guides, then rerun `./scripts/ai-engineering.sh up`. The bootstraps adopt resources by name and leave unrelated resources alone. Existing n8n data tables and OpenHands state are preserved, while workflow, label, profile, and workspace definitions can be redeployed as files change.

## Guided exercises

Try these after the initial installation to follow a request through the
stack, see alerting in action, and practice promoting an image.

### Trace a request

Generate a few requests to staging:

```sh
source .env
for i in 1 2 3 4 5; do
  curl -sS -o /dev/null "http://staging.localhost:${K3D_CLUSTER_PORT}/"
done
```

In Grafana, sign in and open Explore. Select Loki and run
`{service_name="app"} | trace_id != ""`. With the Go template, open a result
and follow its trace link to Tempo. The Laravel `/api/hello` route also writes
a correlated info log, which you can open and follow to its trace.

### Trace a frontend-to-backend request across two stacks

Run the [cross-stack frontend/backend exercise](stack/monitoring/provider/kubernetes/README.md#cross-stack-frontend-backend-exercise)
to connect a Vue frontend in one local k3d stack directly to a Laravel API in
another, then inspect their combined trace and any correlated logs in the
frontend stack's Grafana, which acts as the central receiver.

### Trigger and resolve an alert

Create a temporary staging pod with an invalid image:

```sh
source .env
KUBECTL_CONTEXT="k3d-${K3D_CLUSTER_NAME}"
kubectl --context "$KUBECTL_CONTEXT" run observability-alert-test -n staging \
  --image=example.invalid/observability-alert-test:missing --restart=Never
```

After the pod has been unable to pull its image for at least two minutes,
check Prometheus at `http://localhost:9090/alerts` (use the
`kubectl port-forward` command in the Observability section) and look for the
`KubernetesPodImagePullBackOff` alert. Check Mailpit for the firing
notification. Then remove the test pod:

```sh
kubectl --context "$KUBECTL_CONTEXT" delete pod observability-alert-test -n staging
```

After Prometheus observes that the condition has cleared, check Mailpit for
the resolved notification. The [monitoring provider
guide](stack/monitoring/provider/kubernetes/README.md) has more detail on this
exercise and the related Kubernetes events.

### Promote an image by digest

Follow the [Release to production](#release-to-production) steps to promote
the staging image. Compare the staging and production `digest` values and
confirm that production uses the already-tested image rather than rebuilding
it.

### Test the AI Engineer

The AI Engineering workflow can be exercised by creating issues in any
bootstrapped app repository and assigning the `ai/ready` label. The scheduler
automatically picks up the oldest queued issue, starts an OpenHands session,
and attempts to implement the requested change. Successful runs create a
branch and open a pull request, after which the scheduler queues an AI code
review. If the review finds recommendations, the scheduler queues an AI
remediation pass on the existing pull-request branch. A clean review marks the
pull request ready for human review.

#### Backend example exercises

The examples below are intended for backend/API templates. They provide a progression from simple tasks to more challenging implementation work. Create a new Gitea issue, copy the title and description, and add the `ai/ready` label.

All API-related exercises should follow the repository conventions documented in:

```text
docs/architecture/api-blueprint.md
```

When implementing new resources, prefer existing repository patterns and Laravel conventions over inventing new architectural approaches.

**Very easy: Build information endpoint**

*Title*

```text
Add build information endpoint
```

*Description*

```markdown
Create an endpoint exposing runtime and build information.

Endpoint:

GET /api/build-info

Response example:

{
  "application": "app",
  "version": "1.0.0",
  "environment": "production",
  "php_version": "...",
  "laravel_version": "...",
  "git_commit": "..."
}

Requirements:

- Read values from environment variables.
- Return JSON.
- Include tests.
```

---

**Easy: Application settings API**

*Title*

```text
Add application settings API
```

*Description*

```markdown
Implement a simple application settings API.

Requirements:

- Follow repository conventions documented under `docs/architecture/`.
- Create a settings table.
- Add a Setting Eloquent model.
- Add migration.
- Add SettingController.
- Add routes under /api/settings.

Endpoints:

GET /api/settings
GET /api/settings/{key}
PUT /api/settings/{key}

A setting contains:

- key
- value
- description

Validation:

- key must be unique.

Tests:

- Add feature tests covering all endpoints.

Acceptance Criteria:

- Migration runs successfully.
- Feature tests pass.
- API returns JSON responses.
```

---

**Medium: Task management API**

*Title*

```text
Create task management API
```

*Description*

```markdown
Create CRUD endpoints for tasks.

Task fields:

- id
- title
- description
- completed
- created_at
- updated_at

Endpoints:

GET /api/tasks
GET /api/tasks/{id}
POST /api/tasks
PUT /api/tasks/{id}
DELETE /api/tasks/{id}

Requirements:

- Follow repository conventions documented under `docs/architecture/`.
- Migration
- Model
- Controller
- Validation
- Feature tests

Acceptance Criteria:

- Full CRUD functionality.
- Tests pass.
- JSON responses.
```

---

**Hard: Expose failed jobs through the API**

*Title*

```text
Expose failed jobs through the API
```

*Description*

```markdown
Create API endpoints for inspecting failed jobs.

Endpoints:

GET /api/failed-jobs
GET /api/failed-jobs/{id}

Requirements:

- Follow repository conventions documented under `docs/architecture/`.
- Return failed Laravel queue jobs.
- Support pagination.
- Return JSON resources.
- Add feature tests.

Acceptance Criteria:

- API can list failed jobs.
- Individual jobs can be retrieved.
- Tests pass.
```

---

**Very hard: API key management**

*Title*

```text
Implement API key management
```

*Description*

```markdown
Create API key management functionality.

Requirements:

- Follow repository conventions documented under `docs/architecture/`.
- Migration for api_keys table.
- ApiKey model.
- Generate random API keys.
- Hash stored keys.

Endpoints:

POST /api/api-keys
GET /api/api-keys
DELETE /api/api-keys/{id}

Tests required.

Acceptance Criteria:

- Plain-text key returned only during creation.
- Database stores hashed values.
- Tests pass.
```

---

**Advanced exercise: Laravel Sanctum authentication**

For a more realistic feature request, create an issue that requires integrating Laravel Sanctum into an existing application rather than implementing a standalone feature from scratch.

A good AI-ready issue should:

- Follow repository conventions documented under `docs/architecture/`.
- Clearly state that Laravel Sanctum must be installed and configured.
- Specify one or more API endpoints that require authentication.
- Define the expected behaviour for authenticated and unauthenticated requests.
- Require automated tests covering both successful and failed authentication scenarios.
- Request any necessary updates to project documentation and configuration examples.
- Include explicit acceptance criteria and a requirement that the CI pipeline passes.

This exercise is particularly useful because it requires the agent to understand and extend existing framework infrastructure, configure middleware, update tests, and document the resulting authentication workflow.

#### Frontend example exercises

The following issues can be created in the Vue application repository to evaluate AI-assisted development workflows. They intentionally increase in complexity and exercise different aspects of the repository.

Follow the [Vue web application blueprint](templates/app-vue/docs/architecture/web-blueprint.md)
when implementing frontend exercises. Workflow screens are examples and may
be replaced; preserve the template's API configuration, telemetry, trace
propagation, and deployment integrations.

**Easy: Application version in footer**

*Title*

Display application version in footer

*Description*

```markdown
## Context

Users should be able to identify which version of the application they are currently using.

## Requirements

- Display the version from `package.json` in the application UI.
- The version should be visible on every page.
- Use Vue idioms and avoid duplicating version information.
- Style the version information unobtrusively.

## Acceptance Criteria

- The version displayed matches the value from `package.json`.
- The version is visible from all routes.
- Changing the version in `package.json` automatically updates the displayed version.
- The application builds successfully.
```

---

**Medium: Current step in page title**

*Title*

Display current workflow step in page title

*Description*

```markdown
## Context

The application consists of multiple workflow screens.

Users should be able to identify their current location in the workflow, even when the browser tab is not in focus.

## Requirements

- Display the current workflow step in the browser page title.
- Expected workflow steps:
  - Start
  - Details
  - Complete
- The page title should update automatically as users navigate through the workflow.
- Follow repository documentation and Vue architecture guidance.

## Acceptance Criteria

- The browser page title reflects the current workflow step.
- Navigation updates the title automatically.
- No page refresh is required.
- The implementation is integrated with the existing routing structure.
- The application builds successfully.
```

---

**Hard: Refactor views to use a shared component**

*Title*

Refactor workflow views to use a shared layout component

*Description*

```markdown
## Context

The workflow views share common structure and presentation concerns.

To improve maintainability and reduce duplication, extract the shared structure into a reusable component.

## Requirements

- Identify common structure shared by `StartView`, `DetailsView`, and `CompleteView`.
- Create a reusable layout component.
- Refactor the workflow views to use the shared component.
- Preserve existing behaviour and appearance.
- Avoid unnecessary abstraction.
- Follow repository architecture guidance.

## Acceptance Criteria

- Common workflow structure exists in a reusable component.
- Existing functionality is unchanged.
- Duplicate markup is reduced.
- The implementation remains easy to understand.
- The application builds successfully.
- No build or runtime errors are introduced.
```

## Troubleshooting commands

These checks are optional during a clean install, but can help diagnose common
local setup problems. Run commands from the repository root.

### Remove a stale Gitea SSH host key

If Git reports that the Gitea host key has changed, remove only the known-host
entry for the hostname and port used by this stack, then retry the Git
operation. OpenSSH stores nonstandard ports in `[hostname]:port` form:

```sh
source .env
ssh-keygen -R "[$GITEA_SSH_DOMAIN]:$GITEA_SSH_PORT"
ssh-keygen -R "[localhost]:$GITEA_SSH_PORT"
```

The first command covers the configured Gitea SSH domain (the default is
`host.docker.internal`); the second covers clones made through `localhost`.
For port `22`, OpenSSH may store the hostname without a port, so remove those
entries with `ssh-keygen -R "$GITEA_SSH_DOMAIN"` and `ssh-keygen -R localhost`
instead. These commands affect your user-level `~/.ssh/known_hosts`; Flux uses
its own file at `stack/.state/ssh/known_hosts.flux`.
When Git reconnects, verify the newly presented host fingerprint before
accepting it; do not disable SSH host-key checking.

### Check provider availability and logs

Check whether the configured Gitea SSH port is accepting connections:

```sh
source .env
nc -vz localhost "$GITEA_SSH_PORT"
```

Inspect provider status and recent logs if Gitea or CI does not start. For
shared providers, run these commands from the provider-owning checkout:

```sh
source .env
docker compose -p "${STACK_NAME}-providers" \
  -f stack/docker-compose.yaml \
  -f stack/registry/provider/local/docker-compose.yaml \
  -f stack/source-control/provider/gitea/docker-compose.yaml \
  -f stack/ci/provider/woodpecker/docker-compose.yaml \
  ps
docker compose -p "${STACK_NAME}-providers" \
  -f stack/docker-compose.yaml \
  -f stack/registry/provider/local/docker-compose.yaml \
  -f stack/source-control/provider/gitea/docker-compose.yaml \
  -f stack/ci/provider/woodpecker/docker-compose.yaml \
  logs --tail=100 scm ci-server registry
```

To confirm Gitea is responding over HTTP:

```sh
source .env
curl --fail --show-error "http://localhost:${GITEA_HTTP_PORT}/"
```

After correcting configuration or starting a stopped provider, rerun
`./scripts/up.sh`.

### Diagnose a staging or production 503

`-n staging` selects a namespace, not a cluster. `kubectl` otherwise uses the
current context in the shared kubeconfig; starting another checkout with
`./scripts/up.sh` changes that context. Run these commands from the checkout
whose cluster you want to inspect. Its `.env` determines the k3d context:

```sh
source .env
KUBECTL_CONTEXT="k3d-${K3D_CLUSTER_NAME}"
NAMESPACE=staging

kubectl --context "$KUBECTL_CONTEXT" \
  get kustomizations -n flux-system
kubectl --context "$KUBECTL_CONTEXT" \
  describe kustomization "${NAMESPACE}-app-workload" -n flux-system
kubectl --context "$KUBECTL_CONTEXT" \
  get pods,services,ingress,endpoints -n "$NAMESPACE" -o wide
kubectl --context "$KUBECTL_CONTEXT" \
  get events -n "$NAMESPACE" --sort-by=.lastTimestamp
```

The `flux-system` Kustomization can be Ready while a child app Kustomization
is failing; check `${NAMESPACE}-app-workload` for the application-specific
reconciliation status. For production, set `NAMESPACE=production`. If the app
Service has no endpoints, check why its pod is not Ready; if the pod is
running, inspect its logs and the Ingress backend:

```sh
kubectl --context "$KUBECTL_CONTEXT" \
  describe service app -n "$NAMESPACE"
kubectl --context "$KUBECTL_CONTEXT" \
  describe ingress app -n "$NAMESPACE"
kubectl --context "$KUBECTL_CONTEXT" \
  logs deployment/app -n "$NAMESPACE" --all-containers=true --tail=100
```

Confirm the request is going to this stack's published ingress port:

```sh
curl -v "http://staging.localhost:${K3D_CLUSTER_PORT}/"
```

Use `production.localhost` if debugging production. In a multi-stack setup,
run the commands from that stack's checkout so both its `.env` context and
`K3D_CLUSTER_PORT` are used.

## Extendibility

The framework is organised around providers so infrastructure implementations
can be replaced or added as the lab grows. The current template-rendering
workflow includes the example app, GitOps repository, and Kubernetes
observability manifests. Edit the source templates and provider manifests in
this repository, then render them into the Gitea repositories; Flux applies
the rendered Kubernetes state from GitOps.

Application-specific Kubernetes resources and workload configuration live in
each app template's `gitops/` directory. The renderer copies these into the
generated GitOps repository as a Kustomize Component, keeping optional app
dependencies and implementation-specific patches separate from the shared
delivery flow.

Useful extension points include:

- Add app dependencies such as a database or cache, with separate resources
  and configuration for staging and production.
- Add CI steps, deployment environments, or approval gates to the example
  pipeline and GitOps flow.
- Add or replace infrastructure providers and their configuration while
  preserving the end-to-end workflow.
- Extend dashboards, telemetry, event collection, and alert rules for the
  services added to the lab.

Before using the stack beyond a trusted local lab, define provider-selection
interfaces and review authentication, network exposure, availability, and
persistent storage. Add backup and migration procedures for any data that
must survive container or cluster recreation.

## Planned improvements

- Define provider interfaces and configuration so components can be selected
  or replaced without rewriting the end-to-end workflow.
- Define a durable, portable backup and restore workflow for the Compose
  provider volumes and k3d cluster storage.
- Consider running the Python-based setup and Kubernetes helper scripts in a
  container, removing the host Python 3 prerequisite while accounting for the
  additional image, bind mounts, and generated-file ownership.
- Investigate whether local NPUs could accelerate planning, retrieval,
  embeddings, classification, and repository analysis workloads while
  GPUs remain focused on code-generation tasks.

## Project layout

- `.env.example` — default configuration for a local stack
- `scripts/` — setup, lifecycle, secret-management, and template-rendering
  scripts
  - `scripts/up.sh` — start or resume the stack, including configured local
    providers, the k3d cluster, ingress, and Flux bootstrap
  - `scripts/stop.sh` — pause this stack without deleting the k3d cluster or
    provider containers
  - `scripts/down.sh` — delete the k3d cluster and remove local provider
    containers after confirmation; use `--yes` only for intentional
    non-interactive teardown
  - `scripts/setup-stack-secrets.sh` — create application database and
    cross-stack Collector authentication Secrets in Kubernetes
  - `scripts/copy-templates.sh` — render app and/or GitOps templates from `.env`
    into empty initial clones or clean existing clones for a single-target refresh
  - `scripts/render-templates.py` — renderer used by `copy-templates.sh`
  - `scripts/ai-engineering.sh` — start, stop, and inspect the optional AI Engineering services
- `stack/` — runtime components and provider-specific configuration
  - `stack/docker-compose.yaml` — shared Docker Compose network configuration
  - `stack/source-control/provider/gitea/` — Gitea
  - `stack/ci/provider/woodpecker/` — Woodpecker server and agent
  - `stack/registry/provider/local/` — local container registry
  - `stack/cluster/provider/k3d/` — k3d cluster and registry configuration
  - `stack/ingress/provider/nginx/` — ingress-nginx install, readiness, and teardown
  - `stack/gitops/provider/flux/` — Flux bootstrap and teardown
  - `stack/monitoring/provider/kubernetes/` — observability provider configuration
    and manifests, rendered into GitOps for Flux to apply
  - `stack/orchestration/provider/n8n/` — n8n workflow orchestrator
  - `stack/ai-engineering/provider/openhands/` — OpenHands coding agent
  - `stack/model-host/provider/ollama/` — Ollama model host
- `templates/` — source files rendered into the application and GitOps
  repositories
  - `templates/app-go/`, `templates/app-laravel/`, and `templates/app-vue/` —
    application templates
  - `templates/gitops/` — GitOps repository template rendered into Gitea
- `tools/` — supporting utility images used by setup scripts
  - `tools/mkcert/` — helper image used to generate certificates for HTTPS
    Collector authentication
- `workspace/` — directory for local clones of the Gitea `app` and `gitops`
  repositories
