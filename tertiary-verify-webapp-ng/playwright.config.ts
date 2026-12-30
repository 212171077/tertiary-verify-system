import { defineConfig, devices } from '@playwright/test';
import { resolve } from 'node:path';

const ci = Boolean(process.env.CI);
const headless = ci || process.env.E2E_HEADLESS === '1' || (!process.env.DISPLAY && !process.env.WAYLAND_DISPLAY);
const port = Number(process.env.E2E_PORT || 4300);
const slowMo = headless ? 0 : Number(process.env.E2E_SLOWMO || 800);
export default defineConfig({
  testDir: './e2e/specs',
  fullyParallel: true,
  workers: headless ? 2 : 1,
  forbidOnly: ci,
  retries: ci ? 1 : 0,
  timeout: 30000 + slowMo * 150,
  expect: { timeout: 10000 + slowMo * 5 },
  reporter: [['list'], ['html', { outputFolder: '../test-results/reports/html', open: 'never' }], ['json', { outputFile: '../test-results/reports/results.json' }], [require.resolve('./e2e/fixtures/screenshot-gallery'), { outputDir: resolve(__dirname, '../test-results/reports/screenshots') }]],
  outputDir: '../test-results/artifacts',
  use: {
    baseURL: 'http://127.0.0.1:' + port,
    headless,
    serviceWorkers: 'block',
    launchOptions: { slowMo, ...(process.env.E2E_CHROMIUM_EXECUTABLE ? { executablePath: process.env.E2E_CHROMIUM_EXECUTABLE } : {}) },
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
    video: process.env.E2E_CHROMIUM_EXECUTABLE ? 'off' : 'retain-on-failure',
  },
  projects: [
    { name: 'desktop', use: { ...devices['Desktop Chrome'], viewport: { width: 1920, height: 1080 } } },
    { name: 'mobile', use: { ...devices['Pixel 7'] } },
  ],
  webServer: {
    command: 'node e2e/serve.mjs',
    env: { PORT: String(port) },
    url: 'http://127.0.0.1:' + port + '/__e2e_health',
    reuseExistingServer: false,
  },
});
