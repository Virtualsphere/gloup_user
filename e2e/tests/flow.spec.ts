// The real launch sequence against a fake backend, in real time: splash, chair
// loader, slow network after 6 s, failure after 15 s. One phone per OS.
import { expect, test } from '../support/launch-app.ts';
import { AREA } from '../support/screens.ts';

const LOADING = `Finding salons near ${AREA}...`;
const SLOW = 'Taking longer than usual';
const FAILED = "We couldn't load GloUp";
const FAILED_HINT = 'Check your mobile data or Wi-Fi and try again. Nothing you booked is lost.';
// The harness runs the real login page.
const AT_LOGIN = 'Log in or sign up';
const AT_HOME = 'E2E stub /home';

const returning = { firstOpenDone: true, area: AREA };

test.describe('normal launch', () => {
  test('first open shows the splash until Get Started, then continues to login', async ({ app }) => {
    await app.launch({ area: AREA });
    await expect(app.text('Best salon deals')).toBeVisible();
    expect(app.serverCalls, 'nothing should load before Get Started').toEqual([]);

    await app.button('Get Started').click();
    await expect(app.text(LOADING)).toBeVisible();
    await expect(app.text(AT_LOGIN)).toBeVisible({ timeout: 10_000 });
    expect(await app.stored('first_open_completed')).toBe(true);
  });

  test('the splash is shown only once', async ({ app }) => {
    await app.launch({ area: AREA });
    await app.button('Get Started').click();
    await expect(app.text(AT_LOGIN)).toBeVisible({ timeout: 10_000 });

    await app.reload();
    await expect(app.text(AT_LOGIN)).toBeVisible({ timeout: 10_000 });
    await expect(app.button('Get Started')).toHaveCount(0);
  });

  test('a logged-in customer lands on home', async ({ app }) => {
    await app.launch({ ...returning, loggedIn: true });
    await expect(app.text(AT_HOME)).toBeVisible({ timeout: 10_000 });
  });

  test('without a known area the loader says "near you"', async ({ app }) => {
    app.server = 'hang';
    await app.launch({ firstOpenDone: true });
    await expect(app.text('Finding salons near you...')).toBeVisible();
  });

  test('recovers on its own when the server fails once', async ({ app }) => {
    app.server = 'error';
    await app.launch(returning);
    await expect.poll(() => app.serverCalls.length).toBeGreaterThan(0);
    app.server = 'ok';
    await expect(app.text(AT_LOGIN)).toBeVisible({ timeout: 8_000 });
  });
});

test.describe('slow network', () => {
  test.beforeEach(({ app }) => {
    app.server = 'hang';
  });

  test('loader, then slow at 6 s, then failure at 15 s', async ({ app }) => {
    await app.launch(returning);
    await expect(app.text(LOADING)).toBeVisible();
    await expect(app.text(SLOW)).toBeVisible({ timeout: 12_000 });
    await expect(app.text(FAILED)).toBeVisible({ timeout: 15_000 });

    const slowAt = await app.secondsUntil('phase slowNetwork');
    const failedAt = await app.secondsUntil('phase failure');
    expect(slowAt, 'slow screen').toBeGreaterThan(5.5);
    expect(slowAt, 'slow screen').toBeLessThan(7.5);
    // 15 s by design, but the app starts no new check after 13 s, so a slow last
    // check can end the launch up to 2 s early.
    expect(failedAt, 'failure screen').toBeGreaterThan(13);
    expect(failedAt, 'failure screen').toBeLessThan(17);
    await expect(app.text(FAILED_HINT)).toBeVisible();
    await expect(app.text("Error GL-503 · server didn't respond")).toBeVisible();
  });

  test('Keep waiting returns to the loader and does not nag again', async ({ app }) => {
    await app.launch(returning);
    await app.button('Keep waiting').click({ timeout: 10_000 });
    await expect(app.text(LOADING)).toBeVisible();

    await app.page.waitForTimeout(3_000);
    await expect(app.text(SLOW)).toHaveCount(0);
    await expect(app.text(FAILED)).toBeVisible({ timeout: 12_000 });
  });

  test('Keep waiting still succeeds when the server comes back', async ({ app }) => {
    await app.launch(returning);
    await app.button('Keep waiting').click({ timeout: 10_000 });
    app.server = 'ok';
    await expect(app.text(AT_LOGIN)).toBeVisible({ timeout: 10_000 });
  });

  test('Browse saved salons continues into the app', async ({ app }) => {
    await app.launch({ ...returning, loggedIn: true });
    await app.button('Browse saved salons').click({ timeout: 10_000 });
    await expect(app.text(AT_HOME)).toBeVisible({ timeout: 5_000 });
  });
});

test.describe('failure', () => {
  test('offline fails straight away and Try again works once online', async ({ app }) => {
    const context = app.page.context();
    await app.launch({ area: AREA });
    await context.setOffline(true);
    await app.button('Get Started').click();

    await expect(app.text(FAILED)).toBeVisible({ timeout: 4_000 });
    await expect(app.text('Error GL-001 · no internet connection')).toBeVisible();

    await context.setOffline(false);
    await app.button('Try again').click();
    await expect(app.text(AT_LOGIN)).toBeVisible({ timeout: 10_000 });
  });

  test('Try again right after a timeout gets a full new attempt', async ({ app }) => {
    app.server = 'hang';
    await app.launch(returning);
    await app.button('Try again').click({ timeout: 25_000 });
    await expect(app.text(LOADING)).toBeVisible();

    // The design allows 6 s before anything but the loader appears.
    await app.page.waitForTimeout(4_000);
    await expect(app.text(FAILED), 'the new attempt was cut short').toHaveCount(0);
    await expect(app.text(LOADING)).toBeVisible();
  });

  test('Open network settings tells the user where to look', async ({ app }) => {
    await app.launch(returning);
    await app.show('/launch/failure');
    await app.button('Open network settings').click();
    await expect(app.text('Please check your Wi-Fi or Mobile Data in your device settings.').first()).toBeVisible();
  });
});
