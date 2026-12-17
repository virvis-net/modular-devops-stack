import { withClientSpan } from '../telemetry.js';

let backendApiUrlPromise;

async function getBackendApiUrl() {
  backendApiUrlPromise ??= fetch('/runtime-config.json', { cache: 'no-store' })
    .then(async (response) => {
      if (!response.ok) {
        throw new Error('Could not load frontend runtime configuration');
      }
      const config = await response.json();
      if (typeof config.backendApiUrl !== 'string') {
        throw new Error('Frontend runtime configuration is missing backendApiUrl');
      }
      return config.backendApiUrl;
    })
    .catch((error) => {
      backendApiUrlPromise = undefined;
      throw error;
    });
  return backendApiUrlPromise;
}

export async function apiRequest(path, options = {}, parentContext) {
  const baseUrl = await getBackendApiUrl();
  const endpoint = new URL(path, baseUrl);
  const response = await withClientSpan(endpoint, options, parentContext);

  if (!response.ok) {
    throw new Error(`Backend returned HTTP ${response.status}`);
  }
  return response.json();
}
