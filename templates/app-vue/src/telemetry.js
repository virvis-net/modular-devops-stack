import { context, propagation, SpanKind, SpanStatusCode, trace } from '@opentelemetry/api';
import { W3CTraceContextPropagator } from '@opentelemetry/core';
import { OTLPTraceExporter } from '@opentelemetry/exporter-trace-otlp-proto';
import { resourceFromAttributes } from '@opentelemetry/resources';
import { BatchSpanProcessor, TracerProvider } from '@opentelemetry/sdk-trace';

const browserResource = resourceFromAttributes({
  'service.name': 'web-application',
});

const traceExporter = new OTLPTraceExporter({
  url: `${window.location.origin}/_otel/v1/traces`,
});

const tracerProvider = new TracerProvider({
  resource: browserResource,
  spanProcessors: [new BatchSpanProcessor({ exporter: traceExporter })],
});

trace.setGlobalTracerProvider(tracerProvider);
propagation.setGlobalPropagator(new W3CTraceContextPropagator());

const tracer = trace.getTracer('web-application');

export function recordPageLoad() {
  const navigation = performance.getEntriesByType('navigation')[0];
  const span = tracer.startSpan('browser.page.load', {
    attributes: {
      'page.path': window.location.pathname,
      'browser.navigation.type': navigation?.type ?? 'unknown',
      'browser.page.load.duration_ms': Math.round(navigation?.loadEventEnd ?? 0),
    },
  });
  span.end();
}

export function recordApplicationInitialization() {
  const span = tracer.startSpan('application.initialize');
  span.end();
}

export function recordApplicationNavigation(routeName) {
  const span = tracer.startSpan('application.navigation', {
    attributes: {
      'app.route.name': routeName,
    },
  });
  span.end();
}

export function recordApplicationError(error, attributes = {}) {
  const span = tracer.startSpan('application.error', { attributes });
  span.recordException(error instanceof Error ? error : new Error(String(error)));
  span.setStatus({ code: SpanStatusCode.ERROR });
  span.end();
}

export async function withSpan(name, attributes, operation) {
  const parentContext = context.active();
  const span = tracer.startSpan(name, { attributes }, parentContext);
  const spanContext = trace.setSpan(parentContext, span);

  try {
    return await operation(spanContext, span);
  } catch (error) {
    span.recordException(error instanceof Error ? error : new Error(String(error)));
    span.setStatus({ code: SpanStatusCode.ERROR });
    throw error;
  } finally {
    span.end();
  }
}

export async function withClientSpan(url, options = {}, parentContext = context.active()) {
  const endpoint = new URL(url, window.location.origin);
  const method = String(options.method ?? 'GET').toUpperCase();
  const span = tracer.startSpan(
    `${method} ${endpoint.pathname}`,
    {
      kind: SpanKind.CLIENT,
      attributes: {
        'http.request.method': method,
        'server.address': endpoint.hostname,
        'server.port': Number(endpoint.port || (endpoint.protocol === 'https:' ? 443 : 80)),
        'url.path': endpoint.pathname,
      },
    },
    parentContext,
  );
  const clientContext = trace.setSpan(parentContext, span);
  const headers = new Headers(options.headers);
  const propagationHeaders = {};
  propagation.inject(clientContext, propagationHeaders);
  for (const [name, value] of Object.entries(propagationHeaders)) {
    headers.set(name, value);
  }

  try {
    const response = await fetch(endpoint, { ...options, headers });
    span.setAttribute('http.response.status_code', response.status);
    if (!response.ok) {
      span.recordException(new Error(`HTTP request returned ${response.status}`));
      span.setStatus({ code: SpanStatusCode.ERROR });
    }
    return response;
  } catch (error) {
    span.recordException(error instanceof Error ? error : new Error(String(error)));
    span.setStatus({ code: SpanStatusCode.ERROR });
    throw error;
  } finally {
    span.end();
  }
}
