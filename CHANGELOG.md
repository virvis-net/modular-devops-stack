# Changelog

## 1.4.3 - Workflow and Laravel fixes
- Prevented the issue scheduler workflow from terminating when an issue has no
  comments.
- Added the PHP `intl` extension to the Laravel template Dockerfile.

## 1.4.2 - Devcontainer fixes
- Standardized Laravel, Vue, and Go devcontainers on the same host-user
  approach so files and Git operations use the host user's identity.
- Enabled Vue and Go devcontainers to use host SSH keys for Git operations.
- Made host Git user identity available consistently in all app
  devcontainers without changing the host Git configuration.
- Fixed Vue and Go SSH Git URL handling so Git operations work from the
  devcontainers.

## 1.4.1 - AI Engineering fixes
- Improved Vue AI Engineering workspace startup by installing npm dependencies
  in the dev container and adding a dependency readiness health check.
- Enabled native tool calling for the Qwen 4 profile.

## 1.4.0 - AI Code Review and Remediation
- Added an AI pull-request review and remediation workflow. The AI Engineer
  can review a verified pull request, apply review recommendations in a
  follow-up run, and mark the pull request ready for human review when no
  further changes are needed.
- Added configurable retries for coding phases with the `AI_MAX_ATTEMPTS`
  setting, and improved issue-label handling so retries can resume the active
  phase and exhausted attempts are escalated for human intervention.
- Added Vue template unit tests for the API service and funnel flow, and run
  them in Woodpecker CI before building the frontend image.
- Updated OpenHands workspace preparation to support selecting a base branch
  and checking out an existing pull-request branch for review and remediation.

## 1.3.0 - AI Engineering improvements
- Expanded the issue workflow to support multiple `app` repositories in a
  shared Gitea instance, with repository-aware labels, prompts, and pull
  requests. The scheduler preserves unrelated labels and prevents duplicate
  runs when issues have multiple AI labels.
- Added fresh, persistent per-issue workspaces and repository-specific agent
  guidance for Go, Laravel, and Vue projects.
- Added OpenHands agent memory and iterative refinement, with configurable
  Qwen model profiles.
- Automated Gitea and Woodpecker setup, and bootstrapped issue labels and
  webhooks for every visible `app` repository. Issues receive an immediate
  queue comment when labelled `ai/ready`.
- Added API architecture blueprints for Go and Laravel and a web application
  blueprint for Vue, alongside backend and frontend exercises for evaluating
  AI-assisted changes.
- Improved the Laravel starter with a conventional directory layout,
  standardized API exception handling, and updated development tooling. Added
  Vue API-client and browser telemetry improvements for the cross-stack demo.
- Updated project framing and documentation for the current multi-stack AI
  engineering platform.

## 1.2.0 - AI Engineering capability
- Added n8n workflows that queue labelled Gitea issues and orchestrate AI
  Engineering jobs.
- Added optional OpenHands coding sessions with persistent state and isolated
  application workspaces.
- Added Ollama model hosting through either a containerised provider or native
  host connectivity.
- Added automated issue-to-PR workflows including scripted branch preparation,
  CI validation, pull request creation, persistent agent state, scoped
  workspace mounts and safe Git operations.
- Added SMTP configuration and email notifications for Gitea to improve issue
  and pull-request visibility.
- Enhanced the Laravel template with a Controller, Request, Service and
  Resource architecture pattern, Laravel Pint support, improved Dev Container
  integration and expanded feature-test coverage.

## 1.1.1 - Documentation updates
- Reorganized the README installation walkthrough and clarified setup,
  verification, restart, and project layout guidance.

## 1.1.0 - Multi-stack support
- Added Laravel API and Vue frontend application templates alongside the Go
  template, with CI pipelines, Dev Containers, health checks, metrics, and
  template-specific runtime dashboards.
- Added Laravel GitOps workloads for MariaDB, Redis, database migrations, a
  scheduled task, and a queue worker, plus a helper for creating database and
  cross-stack Collector Secrets.
- Added browser telemetry for the Vue template and cross-stack trace/log
  forwarding through an authenticated central OpenTelemetry Collector.
- Extended template rendering to select an app template, render one
  repository at a time, and include app-specific GitOps components and
  environment configuration.
- Added support for sharing Gitea, Woodpecker, and the registry across stack
  checkouts, with per-stack cluster settings and setup.
- Added `scripts/stop.sh` to pause a stack without deleting its cluster, and
  made `scripts/down.sh` require confirmation before deleting the cluster.
- Expanded setup, app-template, database, multi-stack, observability, and
  troubleshooting documentation.

## 1.0.0 - First stable release
- Added resumable first-run setup that starts Gitea first and continues after
  account, OAuth, and GitOps configuration.
- Storing generated Flux SSH key and `known_hosts` file in ignored local
  stack state instead of the home `.ssh` directory.
- Grouped runtime providers under `stack/` while keeping provider
  implementations modular.
- Switched Gitea, Woodpecker, registry, and k3d local-path storage to named
  Docker volumes by default, with bind-mount alternatives for host-visible
  data.
- Completed installation, storage, and provider documentation for the local
  end-to-end learning stack.

## 0.10.0 - Events and alerts
- Added a Kubernetes event exporter that ships cluster events to Loki
- Added Prometheus alerts for target outages, high app 5xx rates, image-pull failures, and crash loops
- Added Alertmanager and a local Mailpit inbox for testing firing and resolved notifications
- Exposed the local alert inbox at the tool-agnostic `notifications.localhost` host

## 0.9.0 - Logs and traces
- Added Loki and Tempo backends with local persistent storage and retention
- Routed Collector logs and traces to Loki and Tempo, and exposed OTLP metrics to Prometheus
- Added trace-aware structured request logs and Grafana log/trace/exemplar correlation
- Added an OTel HTTP request-duration dashboard panel

## 0.8.0 - OpenTelemetry collection
- Added an OpenTelemetry Collector with OTLP/gRPC and OTLP/HTTP receivers
- Instrumented the example Go HTTP server to export traces and metrics over OTLP
- Added a debug exporter so received telemetry can be inspected in Collector logs

## 0.7.1 - Cluster and ingress metrics (live)
- Added live node and staging/production container CPU and memory utilization from kubelet resource metrics

## 0.7.0 - Cluster and ingress metrics
- Added kube-state-metrics for Kubernetes workload state and resource requests
- Enabled ingress-nginx metrics scraping and added infrastructure dashboard panels
- Made Prometheus configuration changes trigger an automatic rollout

## 0.6.1 - Application metrics (runtime)
- Added Go runtime metrics for goroutines, memory use, stack use, and GC cycles
- Configured Grafana provisioning changes to trigger automatic pod rollouts

## 0.6.0 - Application metrics
- Added monitoring deployment configuration as a provider, rendered into the GitOps repository during setup for Flux to apply
- Exposed application request counters and duration histograms for Prometheus
- Added GitOps-managed Prometheus scraping and a provisioned Grafana dashboard
- Exposed the local Grafana dashboard through ingress-nginx

## 0.5.0 - Application health checks
- Added `/healthz` and `/readyz` endpoints to the example app
- Configured Kubernetes liveness and readiness probes for staging and production

## 0.4.0 - Staging and Production environments
- CD deploys to staging environment on main branch
- Optional image promotion to deploy on production environment

## 0.3.0 - CI test step
- Added test step to CI pipeline
- Container image is built if tests pass

## 0.2.2 - Bug fixes
- Fix hard coded network reference
- Connect Woodpecker as Gitea admin
- Improved first run experience

## 0.2.1 - Ingress provider
- Separate provider for nginx ingress
- Script idempotency improvements

## 0.2.0 – Basic working devops stack
- Added a working local CI/CD and GitOps flow using Gitea, Woodpecker, a local container registry, k3d, Flux, and ingress-nginx.
- Added example Go app and GitOps repository templates, with CI image publishing and Flux-based deployment.

## 0.1.0 – Project initialized
- Repository created
- Added README and .gitignore
