import { defineConfig, devices } from '@playwright/test';
import { resolve } from 'node:path';

const ci = Boolean(process.env.CI);
const headless = ci || process.env.E2E_HEADLESS === '1' || (!process.env.DISPLAY && !process.env.WAYLAND_DISPLAY);
const slowMo = headless ? 0 : Number(process.env.E2E_SLOWMO || 800);
const results = resolve(__dirname, '../../test-results/live');
export default defineConfig({
  testDir: './specs',
  // Two projects share the same freshly seeded database; all test data is scoped per project.
  fullyParallel: false,
  workers: 1,
  forbidOnly: ci,
  retries: 0,
  timeout: 90_000 + slowMo * 200,
  expect: { timeout: 15_000 + slowMo * 5 },
  reporter: [['list'], ['html', { outputFolder: results + '/reports/html', open: 'never' }], ['json', { outputFile: results + '/reports/results.json' }], [require.resolve('../e2e/fixtures/screenshot-gallery'), { outputDir: results + '/reports/screenshots' }]],
  outputDir: results + '/artifacts',
  globalSetup: './global-setup.ts',
  use: {
    baseURL: process.env.E2E_LIVE_BASE_URL,
    headless,
    serviceWorkers: 'block',
    launchOptions: { slowMo, ...(process.env.E2E_CHROMIUM_EXECUTABLE ? { executablePath: process.env.E2E_CHROMIUM_EXECUTABLE } : {}) },
    screenshot: 'only-on-failure', trace: 'retain-on-failure',
    video: process.env.E2E_CHROMIUM_EXECUTABLE ? 'off' : 'retain-on-failure',
  },
  projects: [
    { name: 'desktop', use: { ...devices['Desktop Chrome'], viewport: { width: 1920, height: 1080 } } },
    { name: 'mobile', use: { ...devices['Pixel 7'] } },
  ],
});
