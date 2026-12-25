import { verifyReady } from './fixtures/guard';

export default async function globalSetup() {
  // The external runner owns stack lifecycle. Direct Playwright runs fail closed.
  await verifyReady();
}
