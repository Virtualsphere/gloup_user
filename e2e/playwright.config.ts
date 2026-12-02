// Launch-flow UI tests. These run the app's real Dart screens compiled for the
// web, in Chromium for Android profiles and WebKit for iOS profiles.
//
//   npm install && npx playwright install chromium webkit   (once)
//   npm run build     rebuild after any Dart change (set FLUTTER_ROOT if needed)
//   npm test          everything; or test:android / test:ios
//   npm run report    HTML report with a screenshot of every device and mode
//
// Not covered, because no browser can: the native splash drawable/storyboard,
// lib/main.dart startup, plugins, and real device performance.
import { defineConfig } from '@playwright/test';
import { DEVICES, ORIGIN, REFERENCE_DEVICES, contextOptions, type Device } from './support/devices.ts';

const projectFor = (device: Device) => ({
  metadata: { device: device.name },
  use: {
    browserName: device.os === 'ios' ? ('webkit' as const) : ('chromium' as const),
    ...contextOptions(device),
  },
});

export default defineConfig({
  testDir: './tests',
  forbidOnly: !!process.env.CI,
  workers: 4,
  timeout: 60_000,
  expect: {
    timeout: 5_000,
    toHaveScreenshot: { scale: 'css', maxDiffPixelRatio: 0.01 },
  },
  snapshotPathTemplate: '{testDir}/__screenshots__/{platform}/{projectName}/{arg}{ext}',
  reporter: [['list'], ['html', { open: 'never' }]],
  projects: [
    ...DEVICES.map((device) => ({
      ...projectFor(device),
      name: device.name,
      testMatch: ['screens.spec.ts', 'modes.spec.ts'],
    })),
    // Timed flows: one phone per OS, one test at a time.
    ...DEVICES.filter(({ name }) => REFERENCE_DEVICES.includes(name)).map((device) => ({
      ...projectFor(device),
      name: `flow-${device.name}`,
      testMatch: ['flow.spec.ts'],
      workers: 1,
    })),
    // Sign-up, location and permission journeys: one phone per OS.
    ...DEVICES.filter(({ name }) => REFERENCE_DEVICES.includes(name)).map((device) => ({
      ...projectFor(device),
      name: `journey-${device.name}`,
      testMatch: ['onboarding.spec.ts', 'location.spec.ts'],
    })),
    // Home & discovery (ticket #7): bottom bar, Home, filters, Category,
    // Favorites. One phone per OS.
    ...DEVICES.filter(({ name }) => REFERENCE_DEVICES.includes(name)).map((device) => ({
      ...projectFor(device),
      name: `discovery-${device.name}`,
      testMatch: ['discovery.spec.ts'],
    })),
  ],
  webServer: {
    command: 'node support/serve.mjs ../build/e2e_web 4590',
    url: `${ORIGIN}/version.json`,
    reuseExistingServer: false,
  },
});
