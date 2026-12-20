# Web Application Blueprint

Use these conventions when extending an application rendered from the Vue
template. The current starter is intentionally small; add structure when a
feature needs it, rather than creating empty layers in advance. Follow Vue 3
and Vue Router patterns and keep dependencies proportionate to the application.

## Application structure

The starter keeps its entry point, router, root shell, views, styles, and
technical integrations under `src/`. Organize future code by responsibility:

- `views/` contains route-level screens. A view composes components and
  application behavior for one route.
- `components/` contains reusable interface pieces. Keep components focused
  and driven by props and emitted events where practical.
- `composables/` contains reusable Vue behavior that uses Composition API
  state or lifecycle hooks. Keep one-off view logic in the view.
- `services/` contains communication with APIs and other external systems.
  Services return data or throw errors; they do not render interface elements.
- `router.js` declares route paths, names, view components, and navigation
  behavior.
- `telemetry.js` provides the shared browser tracing setup and instrumentation.

These are responsibilities, not mandatory directories. Add a directory when
it has code to own. Keep domain-specific features out of platform integrations.

## Component design

Use views to coordinate a screen, components to present reusable interface
elements, composables to share reactive behavior, and services to perform
external operations. Prefer Vue props, events, slots, and composables to custom
component frameworks or global registries. Keep presentation components
independent of API URLs, fetch details, and telemetry exporter configuration.

## State management

Use component-local `ref` or `reactive` state for state owned by one screen.
Lift state to a common parent when multiple related components need it. Use
router state for navigation and URL-addressable state. Add shared stores only
when multiple distant parts of the application need coordinated state; do not
introduce a state library for state that Vue already handles simply. Keep
transient user input in the browser unless the feature explicitly requires
persistence or submission.

## API integration

Keep HTTP requests and response handling in `services/`, and call services
from views or composables. Components should express user intent and display
loading, success, and failure states without knowing endpoint details. Use the
runtime API configuration where provided; do not hard-code deployment-specific
hostnames. Preserve the service's trace propagation so browser requests can
continue traces through backend services. Avoid sending personal or sensitive
values in telemetry attributes.

## Routing

Declare named routes in `router.js` and use `RouterLink` for internal
navigation. Keep route records readable and map route-level screens to views.
Use navigation guards only for cross-route rules such as access control or
unsaved changes. Keep route-specific display and data behavior in the view or
its composables. Preserve the router's navigation telemetry when changing the
route organization.

## Error handling

Handle expected request failures near the user action so the screen can show a
useful recovery message, and always restore loading state. Keep API errors
consistent in services and translate them into user-facing language at the
view boundary. Let unexpected Vue and browser errors reach the shared error
instrumentation. Do not expose stack traces, secrets, or raw server details in
the interface.

## Observability

The template's `telemetry.js` configures the OpenTelemetry browser provider,
OTLP exporter, W3C trace context propagation, page-load and navigation spans,
application error recording, client spans, and custom spans. Keep this
platform integration available when replacing example screens or workflows.
Use the exported helpers for errors and meaningful custom operations, and
preserve propagated trace context on API requests. Use stable, low-cardinality
attributes such as route names; do not attach form values, credentials, or
other personal data. The same-origin telemetry relay and Collector export
configuration are part of the deployment integration.

## Testing

Test observable behavior: rendered states, user interactions, navigation, and
service outcomes. Keep tests close to the code or in the repository's existing
test directory, following its test runner and established style. Test API
services with controlled responses rather than depending on a live backend.
Use focused component or composable tests where they clarify behavior, and
reserve broader tests for important user flows. This template does not require
a particular testing library; follow the application's configured tooling.
