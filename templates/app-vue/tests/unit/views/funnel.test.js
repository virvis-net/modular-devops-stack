import { flushPromises, mount } from '@vue/test-utils';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { createMemoryHistory, createRouter } from 'vue-router';
import App from '../../../src/App.vue';
import StartView from '../../../src/views/StartView.vue';
import DetailsView from '../../../src/views/DetailsView.vue';
import CompleteView from '../../../src/views/CompleteView.vue';

const { apiRequest, withSpan } = vi.hoisted(() => ({
  apiRequest: vi.fn(),
  withSpan: vi.fn(),
}));

vi.mock('../../../src/services/api.js', () => ({ apiRequest }));
vi.mock('../../../src/telemetry.js', () => ({ withSpan }));

async function mountFunnel() {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      { path: '/', component: StartView },
      { path: '/details', component: DetailsView },
      { path: '/complete', component: CompleteView },
    ],
  });
  await router.push('/');
  await router.isReady();

  return mount(App, { global: { plugins: [router] } });
}

describe('example funnel', () => {
  beforeEach(() => {
    apiRequest.mockReset();
    withSpan.mockReset();
    withSpan.mockImplementation(async (_name, _attributes, operation) => operation({}));
  });

  it('moves from the start page through topic selection to the completion page', async () => {
    const wrapper = await mountFunnel();
    expect(wrapper.text()).toContain('Find a clearer path');

    await wrapper.get('a[href="/details"].button').trigger('click');
    await flushPromises();
    expect(wrapper.text()).toContain('What would you like to improve?');
    expect(wrapper.get('button[disabled]').text()).toContain('Continue');

    await wrapper.get('#interest').setValue('Improve service reliability');
    expect(wrapper.get('a[href="/complete"].button').text()).toContain('Continue');
    await wrapper.get('a[href="/complete"].button').trigger('click');
    await flushPromises();
    expect(wrapper.text()).toContain('Ready to follow the request?');
  });

  it('shows the API response after the demo request succeeds', async () => {
    apiRequest.mockResolvedValue({ message: 'Hello from the demo API' });
    const wrapper = await mountFunnel();
    await wrapper.get('a[href="/complete"].step-link').trigger('click');
    await flushPromises();

    await wrapper.get('button').trigger('click');
    await flushPromises();

    expect(apiRequest).toHaveBeenCalledWith('/api/hello', {}, expect.anything());
    expect(wrapper.get('[role="status"]').text()).toBe('Hello from the demo API');
  });

  it('shows a useful error when the API request fails', async () => {
    apiRequest.mockRejectedValue(new Error('network unavailable'));
    const wrapper = await mountFunnel();
    await wrapper.get('a[href="/complete"].step-link').trigger('click');
    await flushPromises();

    await wrapper.get('button').trigger('click');
    await flushPromises();

    expect(wrapper.get('[role="alert"]').text()).toContain('The API request failed');
  });
});
