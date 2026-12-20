# API Architectural Blueprint

Future API development should follow the conventions described here.

## Go Conventions

When the Go standard library or established Go ecosystem practices provide a suitable solution, prefer them over custom abstractions.

Examples:

- Standard `net/http` request handling instead of custom HTTP frameworks where unnecessary.
- Standard JSON encoding and decoding instead of custom serializers.
- Context propagation using `context.Context`.
- Dependency injection through constructors instead of global state.
- Table-driven tests instead of repetitive test implementations.
- Standard library types and interfaces before introducing custom abstractions.

Avoid introducing custom architectural layers when the standard Go approach is sufficient.

---

## Layer Responsibilities

### Model

Models are responsible for:

- persistent state
- database representation
- persistence mappings
- domain attributes

Models are not responsible for:

- HTTP concerns
- orchestration
- external integrations

---

### Request DTO

Request DTOs are responsible for:

- request payload structure
- request binding
- validation inputs

Request DTOs should not contain business logic.

---

### Handler

Handlers are responsible for:

- HTTP concerns
- request handling
- request validation
- invoking Services
- returning JSON responses

Handlers should remain thin.

---

### Response DTO

Response DTOs are responsible for:

- JSON representation
- API contract
- response shape

Response DTOs should not contain business logic.

---

### Service

Services are responsible for:

- workflows
- business processes
- orchestration
- integrations
- multi-step operations
- operations spanning multiple models

Services should return domain models, collections, DTOs, or simple data structures.

Services should not return HTTP responses.

Handlers are responsible for converting domain data into API responses.

---

### Repository

Repositories are responsible for:

- persistence operations
- data retrieval
- database access
- query encapsulation

Repositories should not contain business workflows.

Repositories should not contain HTTP concerns.

---

### Support

Support packages provide reusable technical utilities that do not naturally belong to another application layer.

Examples:

- metrics helpers
- correlation ID generation
- date formatting
- telemetry helpers

Support code should not contain business workflows.

---

## Patterns

### CRUD Pattern

Simple CRUD resources should generally follow:

```text
Request DTO
→ Handler
→ Service
→ Repository
→ Model
→ Response DTO
```

Use this pattern when implementing standard resource management operations such as:

- listing resources
- retrieving individual resources
- creating resources
- updating resources
- deleting resources

Keep business rules inside Services.

Keep persistence concerns inside Repositories.

---

### Workflow Pattern

Features involving orchestration, business processes, integrations, or multi-step operations should generally follow:

```text
Request DTO
→ Handler
→ Service
→ Repository(ies)
→ External Systems
→ Response DTO
```

Examples include:

- imports
- exports
- deployment workflows
- metrics aggregation
- external API integrations
- notification orchestration

Services coordinate workflows and business processes. Handlers remain responsible for HTTP concerns and Response DTOs remain responsible for JSON representation.

---

## Testing

### Unit Tests

Prefer table-driven tests.

Example structure:

```text
input
expected result
expected error
```

Business logic should generally be tested at the Service layer.

Persistence logic should generally be tested at the Repository layer.

### Integration Tests

Use integration tests for:

- database interactions
- HTTP endpoints
- repository implementations
- external integrations

### API Tests

API tests should verify:

- response status codes
- response contracts
- validation behaviour
- pagination behaviour
- error responses

---

## Error Handling

Use explicit error returns rather than exceptions.

Prefer:

```go
result, err := service.DoSomething(ctx)
if err != nil {
    ...
}
```

Map domain and infrastructure errors to appropriate HTTP responses in Handlers.

Keep error translation at the HTTP boundary.

---

## Dependency Injection

Dependencies should be injected through constructors.

Prefer:

```go
service := NewCategoryService(repository)
```

Avoid:

```go
global variables
service locators
hidden dependencies
```

Dependencies should be explicit and discoverable.
