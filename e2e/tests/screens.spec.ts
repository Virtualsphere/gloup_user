// Every launch screen, on every device, in portrait with the light theme.
import { MIN_TAP_TARGET } from '../support/devices.ts';
import { expect, test } from '../support/launch-app.ts';
import { SCREENS, SCREEN_NAMES, itemsOf } from '../support/screens.ts';

test('runs as the right platform and stays offline', async ({ preview }) => {
  expect(await preview.platform()).toBe(preview.device.os === 'ios' ? 'iOS' : 'android');
  // Only the Google sign-in web SDK tries to load, and it is blocked.
  expect(preview.blocked.filter((url) => !url.startsWith('https://accounts.google.com/'))).toEqual([]);
});

for (const name of SCREEN_NAMES) {
  const screen = SCREENS[name];

  test.describe(`${name} (${screen.figma})`, () => {
    test.beforeEach(({ preview }) => preview.show(screen.path));

    test('shows the designed copy and actions', async ({ preview }) => {
      for (const text of screen.texts) await expect.soft(preview.text(text)).toBeVisible({ timeout: 1_000 });
      for (const button of screen.buttons) await expect.soft(preview.button(button)).toBeVisible({ timeout: 1_000 });
    });

    test('fits the screen', async ({ preview }) => {
      await preview.expectNoFlutterErrors(screen);
      const items = itemsOf(preview, screen);
      for (const [label, locator] of items) {
        if (await locator.count()) await preview.expectInSafeArea(label, locator);
      }
      await preview.expectNoOverlap(items);
    });

    test('matches the baseline', async ({ preview }) => {
      await expect(preview.page).toHaveScreenshot(`${name}.png`);
    });

    if (screen.buttons.length > 0) {
      test('has buttons big enough to tap', async ({ preview }) => {
        const min = MIN_TAP_TARGET[preview.device.os];
        for (const label of screen.buttons) {
          const box = await preview.boxOf(preview.button(label));
          expect.soft(box?.height, `"${label}" height`).toBeGreaterThanOrEqual(min);
        }
      });
    }
  });
}
