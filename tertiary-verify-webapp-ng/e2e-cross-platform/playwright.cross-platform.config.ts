import { defineConfig, devices } from '@playwright/test';
import { resolve } from 'node:path';
import { environment } from '../e2e-live/fixtures/guard';

// Separate suite: never run these mutations in the ordinary web-only suite.
const output = process.env.TV_MOBILE_REPORT_DIR;
if (process.env.TV_CROSS_PLATFORM !== '1' || !output) {
  throw Error('Run bash run-mobile-e2e-tests.sh --cross-platform');
}
const { base } = environment();
const results = resolve(output, 'web');
export default defineConfig({
  testDir: './specs',
  fullyParallel: false,
  workers: 1,
  retries: 0,
  forbidOnly: true,
  timeout: 120_000,
  expect: { timeout: 15_000 },
  outputDir: results + '/artifacts',
  reporter: [
    ['list'],
    ['html', { outputFolder: results + '/reports/html', open: 'never' }],
    ['json', { outputFile: results + '/reports/results.json' }],
  ],
  globalSetup: '../e2e-live/global-setup.ts',
  use: {
    ...devices['Desktop Chrome'],
    viewport: { width: 1440, height: 1000 },
    baseURL: base,
    headless: true,
    serviceWorkers: 'block',
    launchOptions: process.env.E2E_CHROMIUM_EXECUTABLE
      ? { executablePath: process.env.E2E_CHROMIUM_EXECUTABLE } : {},
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
    video: 'off',
  },
});
