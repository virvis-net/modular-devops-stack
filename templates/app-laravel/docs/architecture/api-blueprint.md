# API Architectural Blueprint

Future API development should follow the conventions described here.

## Laravel conventions

When Laravel provides a built-in solution, prefer it over custom abstractions:

- Route model binding instead of manual ID lookup.
- Form Requests instead of inline validation.
- API Resources instead of manual JSON transformation.
- Eloquent Factories instead of custom test builders.
- Laravel pagination instead of custom pagination implementations.

Avoid introducing custom abstractions when Laravel already provides suitable functionality.

## Layer responsibilities

### Model

Models are responsible for:

- persistence
- relationships
- scopes
- attribute casting
- model behaviour

Models are not responsible for:

- HTTP concerns
- orchestration
- external integrations

### Form Request

Form Requests are responsible for:

- validation
- request authorization
- input preparation

### Controller

Controllers are responsible for:

- HTTP concerns
- request handling
- invoking Models or Services
- returning API Resources

Controllers should remain thin.

### Resource

Resources are responsible for:

- JSON representation
- API contract
- response shape

Resources should not contain business logic.

### Service

Services are responsible for:

- workflows
- business processes
- orchestration
- integrations
- multi-step operations
- operations spanning multiple models

Services should return domain models, collections, DTOs, or simple data structures.
Services should not return API Resources; controllers convert domain data into API Resources.

### Support

Support classes provide reusable technical utilities that do not naturally belong to another application layer.

Examples:
- HttpMetrics
- CorrelationId
- DateFormatter

Support classes should not contain business workflows.

### Provider

Providers are responsible for application bootstrapping and service registration.

Examples:
- service container bindings
- singleton registration
- framework integration

Providers should not contain business logic.

## Patterns

### CRUD Pattern

Simple CRUD resources should generally follow:

```text
Form Request
→ Controller
→ Eloquent Model
→ API Resource
```

Use this pattern when implementing standard resource management operations such as:

- listing resources,
- retrieving individual resources,
- creating resources,
- updating resources,
- deleting resources.

Prefer Laravel's built-in capabilities before introducing additional abstractions.

### Workflow Pattern

Features involving orchestration, business processes, integrations, or multi-step operations should generally follow:

```text
Form Request
→ Controller
→ Service
→ Model(s)
→ API Resource
```

Examples include:

- imports,
- exports,
- deployment workflows,
- metrics aggregation,
- external API integrations,
- notification orchestration.

Services coordinate workflows and business processes. Controllers remain responsible for HTTP concerns and API Resources remain responsible for JSON representation.
