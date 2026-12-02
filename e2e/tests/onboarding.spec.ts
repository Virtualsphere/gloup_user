// Ticket #3 "02 Sign-up & onboarding": login → OTP → name & gender → location
// access → confirm location, against a fake backend and a scripted phone.
import { expect, test, type LaunchApp, type Stored } from '../support/launch-app.ts';
import {
  ANNA_NAGAR,
  API,
  NEW_USER,
  OTP,
  OTP_SENT,
  PHONE,
  PLACES,
  RETURNING_USER,
  T_NAGAR,
} from '../support/places.ts';

const AT_HOME = 'E2E stub /home';

/** A fresh install that has seen the splash, sitting on the login screen. */
async function atLogin(app: LaunchApp, stored: Stored = {}) {
  await app.launch({ firstOpenDone: true, ...stored, device: { places: PLACES, ...stored.device } });
  await app.open('/login');
  await expect(app.text('Log in or sign up')).toBeVisible();
}

async function atOtp(app: LaunchApp) {
  await app.respond(API.sendOtp, OTP_SENT);
  await atLogin(app);
  await app.typeInto(phoneField(app), PHONE);
  await app.button('Continue').click();
  await expect(app.text('Enter verification code')).toBeVisible();
}

const phoneField = (app: LaunchApp) => app.page.getByRole('textbox').first();
const otpField = (app: LaunchApp) => app.page.getByRole('textbox').first();
const nameField = (app: LaunchApp) => app.textField('Your name');

async function enterOtp(app: LaunchApp, code: string) {
  await app.typeInto(otpField(app), code);
}

/** Confirm location's address block: Flutter exposes the area, the full
 *  address and "Change" as one button. */
const spotCard = (app: LaunchApp) => app.page.getByRole('button', { name: / Change$/ });

/** The area shown under the pin, once the lookup has finished. */
async function expectSpot(app: LaunchApp, area: string, options?: { timeout?: number }) {
  const escaped = area.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  await expect(spotCard(app)).toHaveAccessibleName(new RegExp(`^${escaped} `), options);
}

/** "Change" is the right end of the address block. */
async function tapChange(app: LaunchApp) {
  const box = (await app.boxOf(spotCard(app)))!;
  await app.page.mouse.click(box.x + box.width - 20, box.y + 12);
}

test.describe('Login page', () => {
  test('shows the designed copy and actions', async ({ app }) => {
    await atLogin(app);
    for (const text of ['Booked today', '12,480+', 'Partner salons', '1,200+', '+91']) {
      await expect.soft(app.text(text)).toBeVisible();
    }
    await expect.soft(app.textContaining('Book in seconds.')).toBeVisible();
    await expect.soft(app.textContaining('Skip')).toBeVisible();
    await expect.soft(app.textContaining('Continue as guest')).toBeVisible();
    await expect.soft(app.textContaining('By continuing, you agree to our')).toBeVisible();
    await expect.soft(app.button('Continue')).toBeEnabled();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);
  });

  test('an empty number is rejected without calling the backend', async ({ app }) => {
    await app.respond(API.sendOtp, OTP_SENT);
    await atLogin(app);
    await app.button('Continue').click();
    await expect(app.text('This field is required')).toBeVisible();
    expect(app.callsTo(API.sendOtp)).toEqual([]);
  });

  test('a number shorter than 10 digits is rejected', async ({ app }) => {
    await app.respond(API.sendOtp, OTP_SENT);
    await atLogin(app);
    await app.typeInto(phoneField(app), '98765432');
    await app.button('Continue').click();
    await expect(app.text('Please enter a valid 10-digit phone number')).toBeVisible();
    expect(app.callsTo(API.sendOtp)).toEqual([]);
  });

  test('the number field keeps only the first 10 digits', async ({ app }) => {
    await app.respond(API.sendOtp, OTP_SENT);
    await atLogin(app);
    await app.typeInto(phoneField(app), '98a76-543 2109999');
    await app.button('Continue').click();
    await expect(app.text('Enter verification code')).toBeVisible();
    expect(JSON.parse(app.callsTo(API.sendOtp)[0].body)).toEqual({ phone: PHONE });
  });

  test('a valid number sends an OTP and opens verification for that number', async ({ app }) => {
    await atOtp(app);
    expect(app.callsTo(API.sendOtp)).toHaveLength(1);
    await expect(app.textContaining("We've sent a 4-digit code to +91 98765 43210")).toBeVisible();
  });

  test('a backend failure keeps the user on login and lets them retry', async ({ app }) => {
    await app.respond(API.sendOtp, { status: 500, message: 'OTP service down' }, { status: 500 });
    await atLogin(app);
    await app.typeInto(phoneField(app), PHONE);
    await app.button('Continue').click();
    await expect.poll(() => app.callsTo(API.sendOtp).length).toBe(1);
    await expect(app.button('Continue')).toBeEnabled();
    await expect(app.text('Enter verification code')).toHaveCount(0);
    await expect(app.text('Log in or sign up')).toBeVisible();
  });

  test('Skip goes to home without logging in', async ({ app }) => {
    await atLogin(app);
    await app.tap(app.text('Skip'));
    await expect(app.text(AT_HOME)).toBeVisible();
    expect(await app.stored('is_logged_in')).not.toBe(true);
  });

  test('Continue as guest goes to home without logging in', async ({ app }) => {
    await atLogin(app);
    await app.tap(app.text('Continue as guest'));
    await expect(app.text(AT_HOME)).toBeVisible();
    expect(await app.stored('is_logged_in')).not.toBe(true);
  });
});

test.describe('OTP verification page', () => {
  test('shows the designed copy, and Verify waits for 4 digits', async ({ app }) => {
    await atOtp(app);
    for (const text of [
      'Edit',
      'Waiting to auto-read the code from SMS',
      "Didn't get the code?",
      'Prefer another way?',
      'Get code on WhatsApp',
    ]) {
      await expect.soft(app.textContaining(text)).toBeVisible();
    }
    // The 30 s countdown may already have ticked on a busy machine.
    await expect.soft(app.page.getByText(/Resend in 0:[0-3]\d/)).toBeVisible();
    await expect(app.button('Verify')).toBeDisabled();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);
  });

  test('the 4th digit verifies the code; a new customer goes on to About you', async ({ app }) => {
    await app.respond(API.verifyOtp, NEW_USER);
    await atOtp(app);
    await enterOtp(app, OTP);

    await expect(app.text('Tell us about you')).toBeVisible();
    expect(JSON.parse(app.callsTo(API.verifyOtp)[0].body)).toEqual({ phone: PHONE, otp: OTP });
    expect(await app.stored('is_logged_in')).toBe(true);
  });

  test('a returning customer goes straight to home with their name kept', async ({ app }) => {
    await app.respond(API.verifyOtp, RETURNING_USER);
    await atOtp(app);
    await enterOtp(app, OTP);

    await expect(app.text(AT_HOME)).toBeVisible();
    expect(await app.stored('is_logged_in')).toBe(true);
    expect(await app.stored('selected_gender')).toBe('female');
  });

  test('a wrong code keeps the user on the page, logged out', async ({ app }) => {
    await app.respond(API.verifyOtp, { status: 400, message: 'Invalid OTP' }, { status: 400 });
    await atOtp(app);
    await enterOtp(app, '0000');

    await expect.poll(() => app.callsTo(API.verifyOtp).length).toBe(1);
    await expect(app.text('Enter verification code')).toBeVisible();
    await expect(app.text('Tell us about you')).toHaveCount(0);
    expect(await app.stored('is_logged_in')).not.toBe(true);
  });

  test('Resend unlocks after 30 seconds and sends a new code', async ({ app }) => {
    test.setTimeout(75_000);
    await atOtp(app);
    await expect(app.textContaining('Resend in 0:2')).toBeVisible({ timeout: 5_000 });
    await expect(app.textContaining('Resend OTP')).toBeVisible({ timeout: 35_000 });

    await app.tap(app.text('Resend OTP'));
    await expect.poll(() => app.callsTo(API.sendOtp).length).toBe(2);
    await expect(app.textContaining('Resend in 0:')).toBeVisible();
  });

  test('Get code on WhatsApp asks for a new code right away', async ({ app }) => {
    await atOtp(app);
    await app.tap(app.text('Get code on WhatsApp'));
    await expect.poll(() => app.callsTo(API.sendOtp).length).toBe(2);
  });

  test('Edit goes back to change the number', async ({ app }) => {
    await atOtp(app);
    await app.tap(app.text('Edit'));
    await expect(app.text('Log in or sign up')).toBeVisible();
  });
});

test.describe('About you (name & gender)', () => {
  test.beforeEach(async ({ app }) => {
    await app.launch({ firstOpenDone: true, loggedIn: true, device: { places: PLACES } });
    await app.open('/about-you');
    await expect(app.text('Tell us about you')).toBeVisible();
  });

  test('shows the designed copy, and Continue starts disabled', async ({ app }) => {
    for (const text of [
      'STEP 1 OF 2',
      'So we can show salons and services made for you',
      "I'm looking for services for",
      'Men',
      'Women',
      'You can switch anytime from Home or your profile.',
    ]) {
      await expect.soft(app.text(text)).toBeVisible();
    }
    await expect(app.button('Continue')).toBeDisabled();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);
  });

  test('Continue needs both a name and a gender', async ({ app }) => {
    await app.typeInto(nameField(app), '   ');
    await app.tap(app.text('Men'));
    await expect(app.button('Continue'), 'blank name').toBeDisabled();

    await app.typeInto(nameField(app), 'Arjun');
    await expect(app.button('Continue')).toBeEnabled();
  });

  test('a gender alone does not enable Continue', async ({ app }) => {
    await app.tap(app.text('Women'));
    await expect(app.button('Continue')).toBeDisabled();
  });

  test('saves name and gender to the profile, then asks for location', async ({ app }) => {
    await app.respond(API.profile, { success: true });
    await app.typeInto(nameField(app), 'Priya Raman');
    await app.tap(app.text('Men'));
    await app.tap(app.text('Women'));
    await app.button('Continue').click();

    await expect(app.text('Find salons around you')).toBeVisible();
    const [call] = app.callsTo(API.profile);
    expect(call.method).toBe('PATCH');
    for (const [field, value] of Object.entries({
      firstname: 'Priya',
      lastname: 'Raman',
      name: 'Priya Raman',
      gender: 'female',
    })) {
      expect(call.body, field).toMatch(new RegExp(`name="${field}"\\r\\n\\r\\n${value}\\r\\n`));
    }
    expect(await app.stored('selected_gender')).toBe('female');
  });

  test('a backend failure still keeps the answers and moves on', async ({ app }) => {
    await app.respond(API.profile, { success: false }, { status: 500 });
    await app.typeInto(nameField(app), 'Arjun');
    await app.tap(app.text('Men'));
    await app.button('Continue').click();

    await expect(app.text('Find salons around you')).toBeVisible();
    expect(await app.stored('selected_gender')).toBe('male');
  });
});

test.describe('Location access', () => {
  /** Opens the step with the app's stored location at T. Nagar. */
  async function atLocationAccess(app: LaunchApp, device: Stored['device']) {
    await app.launch({
      firstOpenDone: true,
      loggedIn: true,
      prefs: { user_latitude: T_NAGAR.lat, user_longitude: T_NAGAR.lng },
      device: { places: PLACES, position: ANNA_NAGAR, ...device },
    });
    await app.open('/location-access');
    await expect(app.text('Find salons around you')).toBeVisible();
  }

  test('shows the designed copy and both choices', async ({ app }) => {
    await atLocationAccess(app, {});
    for (const text of [
      'STEP 2 OF 2',
      "Allow location access to see salons nearby, real travel distance and today's open slots.",
      "Used only while you're using GloUp",
      'Never shared with salons',
    ]) {
      await expect.soft(app.text(text)).toBeVisible();
    }
    await expect(app.button('Allow location access')).toBeEnabled();
    await expect(app.button('Enter location manually')).toBeEnabled();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);
  });

  test('Allow asks the OS, and a grant confirms the GPS spot', async ({ app }) => {
    await atLocationAccess(app, { onRequest: 'grant' });
    await app.button('Allow location access').click();

    await expectSpot(app, 'Anna Nagar');
    expect(await app.deviceCalls()).toContain('requestPermission');
  });

  test('a denial still continues, from the stored location', async ({ app }) => {
    await atLocationAccess(app, { onRequest: 'deny' });
    await app.button('Allow location access').click();

    await expectSpot(app, 'T. Nagar');
  });

  test('an earlier grant is not asked again', async ({ app }) => {
    await atLocationAccess(app, { permission: 'granted' });
    await app.button('Allow location access').click();

    await expectSpot(app, 'Anna Nagar');
    expect(await app.deviceCalls()).not.toContain('requestPermission');
  });

  test('no GPS fix falls back to the stored location', async ({ app }) => {
    await atLocationAccess(app, { permission: 'granted', position: null });
    await app.button('Allow location access').click();

    await expectSpot(app, 'T. Nagar', { timeout: 10_000 });
  });

  test('Enter location manually skips the permission request', async ({ app }) => {
    await atLocationAccess(app, {});
    await app.button('Enter location manually').click();

    await expectSpot(app, 'T. Nagar');
    expect(await app.deviceCalls()).not.toContain('requestPermission');
  });
});

test.describe('Confirm location page', () => {
  async function atConfirm(app: LaunchApp, device: Stored['device'] = {}) {
    await app.launch({ firstOpenDone: true, loggedIn: true, device: { places: PLACES, ...device } });
    await app.open('/confirm-location', { latitude: ANNA_NAGAR.lat, longitude: ANNA_NAGAR.lng });
  }

  test('shows the spot under the pin with its address', async ({ app }) => {
    await atConfirm(app);
    await expectSpot(app, 'Anna Nagar');
    await expect(spotCard(app)).toHaveAccessibleName('Anna Nagar 12, 3rd Main Road, Anna Nagar, Chennai 600040 Change');
    for (const text of ['Salons near this spot', 'Move the map to adjust', 'Save as']) {
      await expect.soft(app.textContaining(text)).toBeVisible();
    }
    for (const button of ['Home', 'Work', 'Other', 'Use current location', 'Search area, street or landmark']) {
      await expect.soft(app.button(button)).toBeVisible();
    }
    await expect(app.textField('Flat / house no. / landmark (optional)')).toBeVisible();
    await expect(app.button('Confirm & save location')).toBeEnabled();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);
  });

  test('moving the map looks up the new spot', async ({ app }) => {
    await atConfirm(app);
    await expectSpot(app, 'Anna Nagar');
    await app.panMap(T_NAGAR);
    await expectSpot(app, 'T. Nagar');
    await expect(spotCard(app)).toHaveAccessibleName(/5, Usman Road, T. Nagar, Chennai 600017/);
  });

  test('a failed lookup can still be saved as a pinned location', async ({ app }) => {
    await atConfirm(app, { lookup: 'fail' });
    await expectSpot(app, 'Pinned location');
    await expect(spotCard(app)).toHaveAccessibleName(/Couldn't look up this address. You can still save it./);
    await expect(app.button('Confirm & save location')).toBeEnabled();
  });

  test('confirming saves the address, sets the app location and opens home', async ({ app }) => {
    await atConfirm(app);
    await expectSpot(app, 'Anna Nagar');
    await app.typeInto(app.textField('Flat / house no. / landmark (optional)'), 'Flat 4B');
    await app.tap(app.text('Work'));
    await app.button('Confirm & save location').click();

    await expect(app.text(AT_HOME)).toBeVisible();
    const saved = JSON.parse((await app.stored('saved_addresses_v1')) as string);
    expect(saved).toHaveLength(1);
    expect(saved[0]).toMatchObject({ label: 'work', flat: 'Flat 4B', area: 'Anna Nagar', city: 'Chennai' });
    expect(await app.stored('user_area')).toBe('Anna Nagar');
    expect(await app.stored('user_latitude')).toBeCloseTo(ANNA_NAGAR.lat, 4);
  });

  test('Use current location moves the map to the GPS spot', async ({ app }) => {
    await atConfirm(app, { permission: 'granted', position: T_NAGAR });
    await expectSpot(app, 'Anna Nagar');
    await app.tap(app.text('Use current location'));
    await expectSpot(app, 'T. Nagar');
  });

  test('Use current location with GPS off offers to turn it on', async ({ app }) => {
    await atConfirm(app, { gps: false });
    await app.tap(app.text('Use current location'));
    await expect(app.text('Device location is off')).toBeVisible();
    await app.button('Turn on GPS').click();
    await expect.poll(() => app.deviceCalls()).toContain('openLocationSettings');
  });

  test('Use current location when blocked sends the user to settings', async ({ app }) => {
    await atConfirm(app, { permission: 'blocked' });
    await app.tap(app.text('Use current location'));
    await expect(app.text('Allow location in Settings')).toBeVisible();
    await app.button('Open settings').click();
    await expect.poll(() => app.deviceCalls()).toContain('openAppSettings');
  });

  test('Change opens the location search', async ({ app }) => {
    await atConfirm(app);
    await tapChange(app);
    await expect(app.text('Select a location')).toBeVisible();
  });
});

test('the whole sign-up, from a new number to home', async ({ app }) => {
  await app.respond(API.sendOtp, OTP_SENT);
  await app.respond(API.verifyOtp, NEW_USER);
  await app.respond(API.profile, { success: true });
  await atLogin(app, { device: { onRequest: 'grant', position: ANNA_NAGAR } });

  await app.typeInto(phoneField(app), PHONE);
  await app.button('Continue').click();
  await expect(app.text('Enter verification code')).toBeVisible();
  await enterOtp(app, OTP);
  await expect(app.text('Tell us about you')).toBeVisible();
  await app.typeInto(nameField(app), 'Priya Raman');
  await app.tap(app.text('Women'));
  await app.button('Continue').click();
  await expect(app.text('Find salons around you')).toBeVisible();
  await app.button('Allow location access').click();
  await expectSpot(app, 'Anna Nagar');
  await app.button('Confirm & save location').click();

  await expect(app.text(AT_HOME)).toBeVisible();
  expect(await app.stored('is_logged_in')).toBe(true);
  expect(await app.stored('user_area')).toBe('Anna Nagar');
});
