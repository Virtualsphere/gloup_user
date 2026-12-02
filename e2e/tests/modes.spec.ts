// The app locks neither orientation nor text size, and has a dark theme, so
// users can reach every launch screen in all of these modes.
import { REFERENCE_DEVICES } from '../support/devices.ts';
import { expect, test, type Mode } from '../support/launch-app.ts';
import { SCREENS, SCREEN_NAMES, itemsOf, type Screen } from '../support/screens.ts';

const MODES: Record<string, Mode> = {
  dark: { theme: 'dark' },
  landscape: { orientation: 'landscape' },
  'text 130%': { textScale: 1.3 },
  'text 200%': { textScale: 2 },
};

for (const [modeName, mode] of Object.entries(MODES)) {
  test.describe(modeName, () => {
    for (const name of SCREEN_NAMES) {
      const screen: Screen = SCREENS[name];

      test(`${name} is usable`, async ({ preview }, testInfo) => {
        await preview.show(screen.path, mode);

        await preview.expectNoFlutterErrors(screen);
        for (const label of screen.buttons) {
          const button = preview.button(label);
          // A screen that scrolls may start with its button below the fold.
          if (screen.scrolls) await preview.swipeTo(button);
          await preview.expectInSafeArea(label, button);
        }
        await preview.expectNoOverlap(itemsOf(preview, screen));

        // Only record a baseline for a layout that is not broken.
        if (REFERENCE_DEVICES.includes(preview.device.name) && testInfo.errors.length === 0) {
          await expect(preview.page).toHaveScreenshot(`${name}-${modeName.replace(/\W+/g, '')}.png`);
        }
      });
    }
  });
}
