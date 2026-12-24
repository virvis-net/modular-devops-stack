import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

vi.mock('../../../src/telemetry.js', () => ({
  withClientSpan: vi.fn((url, options) => fetch(url, options)),
}));

describe('apiRequest', () => {
  beforeEach(() => {
    vi.resetModules();
    vi.stubGlobal('fetch', vi.fn());
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('loads runtime configuration, requests the backend, and returns JSON', async () => {
    fetch
      .mockResolvedValueOnce({
        ok: true,
        json: async () => ({ backendApiUrl: 'https://api.example.test' }),
      })
      .mockResolvedValueOnce({
        ok: true,
        json: async () => ({ message: 'Hello from the API' }),
      });

    const { apiRequest } = await import('../../../src/services/api.js');

    await expect(apiRequest('/api/hello')).resolves.toEqual({ message: 'Hello from the API' });
    expect(fetch).toHaveBeenNthCalledWith(1, '/runtime-config.json', { cache: 'no-store' });
    expect(fetch).toHaveBeenNthCalledWith(
      2,
      new URL('/api/hello', 'https://api.example.test'),
      {},
    );
  });

  it('reuses runtime configuration for subsequent API requests', async () => {
    fetch
      .mockResolvedValueOnce({
        ok: true,
        json: async () => ({ backendApiUrl: 'https://api.example.test' }),
      })
      .mockResolvedValue({ ok: true, json: async () => ({}) });

    const { apiRequest } = await import('../../../src/services/api.js');
    await apiRequest('/api/one');
    await apiRequest('/api/two');

    expect(fetch).toHaveBeenCalledTimes(3);
    expect(fetch.mock.calls.filter(([url]) => url === '/runtime-config.json')).toHaveLength(1);
  });

  it('reports backend HTTP failures with the status code', async () => {
    fetch
      .mockResolvedValueOnce({
        ok: true,
        json: async () => ({ backendApiUrl: 'https://api.example.test' }),
      })
      .mockResolvedValueOnce({ ok: false, status: 503 });

    const { apiRequest } = await import('../../../src/services/api.js');

    await expect(apiRequest('/api/hello')).rejects.toThrow('Backend returned HTTP 503');
  });
});
