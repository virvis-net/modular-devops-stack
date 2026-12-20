import { createApp } from 'vue';
import App from './App.vue';
import router from './router.js';
import {
  recordApplicationError,
  recordApplicationInitialization,
  recordPageLoad,
} from './telemetry.js';
import './style.css';

const app = createApp(App);
app.config.errorHandler = (error, _instance, info) => {
  recordApplicationError(error, { 'error.source': 'vue', 'error.handler': info });
};
app.use(router);
app.mount('#app');
recordApplicationInitialization();

window.addEventListener('error', (event) => {
  recordApplicationError(event.error ?? event.message, { 'error.source': 'window' });
});
window.addEventListener('unhandledrejection', (event) => {
  recordApplicationError(event.reason, { 'error.source': 'unhandled_rejection' });
});
window.addEventListener('load', recordPageLoad, { once: true });
