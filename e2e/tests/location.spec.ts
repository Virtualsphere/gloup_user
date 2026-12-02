// Ticket #6 "Location & permissions": the location picker (saved & nearby),
// add / edit address, GPS off and lookup failed, and the location and
// notification permission prompts.
import { expect, test, type LaunchApp, type Stored } from '../support/launch-app.ts';
import {
  ANNA_NAGAR,
  HOME_ADDRESS,
  KORAMANGALA,
  NEARBY_LOCALITIES,
  PLACES,
  T_NAGAR,
  WORK_ADDRESS,
} from '../support/places.ts';

const PICKER = '/e2e/location-picker';
const PROMPTS = '/e2e/prompts';

/** Opens the location picker the way Home's location header does. The app
 *  location starts at Anna Nagar, which is also where the phone is. */
async function openPicker(app: LaunchApp, stored: Stored = {}) {
  await app.respondPlaces('nearbysearch', NEARBY_LOCALITIES);
  await app.launch({
    firstOpenDone: true,
    ...stored,
    prefs: {
      user_latitude: ANNA_NAGAR.lat,
      user_longitude: ANNA_NAGAR.lng,
      user_area: 'Anna Nagar',
      user_city: 'Chennai',
      ...stored.prefs,
    },
    device: { permission: 'granted', position: ANNA_NAGAR, places: PLACES, ...stored.device },
  });
  await app.open(PICKER);
  await app.button('Open location picker').click();
  await expect(app.shows('Select a location').first()).toBeVisible({ timeout: 10_000 });
}

const picked = (app: LaunchApp) => app.textContaining('Picked: ');

async function savedAddresses(app: LaunchApp) {
  return JSON.parse(((await app.stored('saved_addresses_v1')) as string | null) ?? '[]');
}

test.describe('Select location - saved & nearby', () => {
  test('shows current location, saved addresses and nearby localities', async ({ app }) => {
    await openPicker(app, { savedAddresses: [HOME_ADDRESS, WORK_ADDRESS] });

    await expect(app.textField('Search area, street or locality')).toBeVisible();
    await expect(app.shows('Use current location').first()).toBeVisible();
    await expect(app.shows('Anna Nagar, Chennai, Tamil Nadu - 600040').first()).toBeVisible();
    await expect(app.shows('Add address').first()).toBeVisible();

    await expect(app.shows('SAVED ADDRESSES').first()).toBeVisible();
    await expect(app.shows('Home').first()).toBeVisible();
    await expect(app.shows('Flat 4B, Lotus Apartments, 3rd Main Road, Anna Nagar, Chennai').first()).toBeVisible();
    await expect(app.shows('Work').first()).toBeVisible();
    await expect(app.shows('Switches city to Bengaluru').first(), 'work is in another city').toBeVisible();
    await expect(app.shows('Selected'), 'only the address the app is set to').toHaveCount(1);
    await expect(app.shows('0.0 km').first()).toBeVisible();

    await expect(app.shows('NEARBY LOCALITIES').first()).toBeVisible();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);
  });

  test('nearby localities are listed nearest first', async ({ app }) => {
    await openPicker(app);
    await expect(app.shows('NEARBY LOCALITIES').first()).toBeVisible();
    const shenoy = await app.boxOf(app.shows('Shenoy Nagar').first());
    const tNagar = await app.boxOf(app.shows('T. Nagar').first());
    expect(shenoy!.y, 'Shenoy Nagar (closer) above T. Nagar').toBeLessThan(tNagar!.y);
    await expect(app.shows('km away').first()).toBeVisible();
  });

  test('Use current location picks the GPS spot', async ({ app }) => {
    await openPicker(app);
    await app.tap(app.shows('Use current location'));
    await expect(picked(app)).toHaveText('Picked: Anna Nagar / Chennai');
  });

  test('picking a saved address switches the app location to it', async ({ app }) => {
    await openPicker(app, { savedAddresses: [HOME_ADDRESS, WORK_ADDRESS] });
    await app.tap(app.shows('Floor 3, Prestige Tower'));
    await expect(picked(app)).toHaveText('Picked: Koramangala / Bengaluru');
    await expect(app.shows('App location: Koramangala / Bengaluru').first()).toBeVisible();
  });

  test('picking a nearby locality returns it', async ({ app }) => {
    await openPicker(app);
    await app.tap(app.shows('Shenoy Nagar'));
    await expect(picked(app)).toHaveText(/^Picked: .* \/ Shenoy Nagar$/);
  });

  test('deleting a saved address can be undone', async ({ app }) => {
    await openPicker(app, { savedAddresses: [HOME_ADDRESS, WORK_ADDRESS] });
    await app.button('Delete').first().click();

    await expect(app.shows('Home address deleted').first()).toBeVisible();
    await expect(app.shows('Lotus Apartments')).toHaveCount(0);
    expect((await savedAddresses(app)).map((a: { id: string }) => a.id)).toEqual(['2']);

    await app.button('Undo').click();
    await expect(app.shows('Lotus Apartments').first()).toBeVisible();
    expect(await savedAddresses(app)).toHaveLength(2);
  });

  test('searching shows matches, and picking one returns it', async ({ app }) => {
    await app.respondPlaces('autocomplete', {
      status: 'OK',
      predictions: [
        {
          place_id: 'koramangala',
          description: 'Koramangala, Bengaluru, Karnataka, India',
          structured_formatting: { main_text: 'Koramangala' },
        },
      ],
    });
    await app.respondPlaces('details', {
      status: 'OK',
      result: { geometry: { location: { lat: KORAMANGALA.lat, lng: KORAMANGALA.lng } } },
    });
    await openPicker(app);
    await app.typeInto(app.textField('Search area, street or locality'), 'Koram');

    await expect(app.shows('Koramangala, Bengaluru, Karnataka, India').first()).toBeVisible();
    await app.tap(app.shows('Koramangala'));
    await expect(picked(app)).toHaveText('Picked: Koramangala / Bengaluru');
  });

  test('closing returns nothing', async ({ app }) => {
    await openPicker(app);
    await app.button('Close').click();
    await expect(picked(app)).toHaveText('Picked: nothing');
  });
});

test.describe('Add / edit address', () => {
  test('adds an address from the map pin', async ({ app }) => {
    await openPicker(app, { savedAddresses: [WORK_ADDRESS] });
    await app.tap(app.shows('Add address'));

    await expect(app.shows('Your salon visits start here').first()).toBeVisible();
    await expect(app.shows('3rd Main Road, Anna Nagar').first()).toBeVisible();
    await expect(app.shows('Chennai, Tamil Nadu 600040').first()).toBeVisible();
    await expect(app.shows('Locate me').first()).toBeVisible();
    await expect(app.shows('SAVE AS').first()).toBeVisible();
    await expect(app.button('Save address'), 'flat / house no. is required').toBeDisabled();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);

    await app.typeInto(app.textField('Flat / house no. *'), 'Flat 4B');
    await app.typeInto(app.textField('Landmark (optional)'), 'Near Tower Park');
    await app.button('Save address').click();

    await expect(app.shows('Select a location').first()).toBeVisible();
    await expect(app.shows('Flat 4B, Near Tower Park, 3rd Main Road, Anna Nagar, Chennai').first()).toBeVisible();
    const saved = await savedAddresses(app);
    expect(saved).toHaveLength(2);
    expect(saved[0], 'Home sorts before Work').toMatchObject({
      label: 'home',
      flat: 'Flat 4B',
      landmark: 'Near Tower Park',
      area: 'Anna Nagar',
      city: 'Chennai',
    });
  });

  test('an "Other" address needs a name', async ({ app }) => {
    await openPicker(app);
    await app.tap(app.shows('Add address'));
    await app.typeInto(app.textField('Flat / house no. *'), '22');
    await app.tap(app.shows('Other'));

    await expect(app.textField('Name this address *')).toBeVisible();
    await expect(app.button('Save address')).toBeDisabled();
    await app.typeInto(app.textField('Name this address *'), "Mom's place");
    await app.button('Save address').click();

    await expect(app.shows("Mom's place").first()).toBeVisible();
    expect((await savedAddresses(app))[0]).toMatchObject({ label: 'other', name: "Mom's place" });
  });

  test('moving the map changes the address', async ({ app }) => {
    await openPicker(app);
    await app.tap(app.shows('Add address'));
    await expect(app.shows('3rd Main Road, Anna Nagar').first()).toBeVisible();
    await app.panMap(T_NAGAR);
    await expect(app.shows('Usman Road, T. Nagar').first()).toBeVisible();
  });

  test('an address that cannot be looked up is saved as a pinned location', async ({ app }) => {
    await openPicker(app, { device: { lookup: 'fail' } });
    await app.tap(app.shows('Add address'));
    await expect(app.shows('Pinned location').first()).toBeVisible();
    await expect(app.shows("Couldn't look up this address").first()).toBeVisible();
    await app.typeInto(app.textField('Flat / house no. *'), '7');
    await expect(app.button('Save address')).toBeEnabled();
  });

  test('editing keeps the address and updates it in place', async ({ app }) => {
    await openPicker(app, { savedAddresses: [HOME_ADDRESS, WORK_ADDRESS] });
    await app.button('Edit').first().click();

    await expect(app.button('Update address')).toBeEnabled();
    await expect(app.shows('3rd Main Road, Anna Nagar').first()).toBeVisible();
    await app.tap(app.shows('Work'));
    await app.button('Update address').click();

    await expect(app.shows('Select a location').first()).toBeVisible();
    const saved = await savedAddresses(app);
    expect(saved).toHaveLength(2);
    expect(saved.find((a: { id: string }) => a.id === '1')).toMatchObject({ label: 'work', flat: HOME_ADDRESS.flat });
  });

  test('Locate me without permission explains why it cannot', async ({ app }) => {
    await openPicker(app);
    await app.tap(app.shows('Add address'));
    await app.setDevice({ permission: 'blocked' });
    await app.tap(app.shows('Locate me'));
    await expect(app.shows('Turn on location to use Locate me').first()).toBeVisible();
  });
});

test.describe('Select location - GPS off & lookup failed', () => {
  test('GPS off offers to turn it on or search instead', async ({ app }) => {
    await openPicker(app, { savedAddresses: [HOME_ADDRESS], device: { gps: false } });

    await expect(app.shows('Device location is off').first()).toBeVisible();
    await expect(app.shows('Turn on GPS to use your current location').first()).toBeVisible();
    await expect(app.shows('Use current location')).toHaveCount(0);
    await expect(app.shows('Distance unavailable while location is off').first()).toBeVisible();
    await expect(app.shows('Add address').first()).toBeVisible();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);

    await app.button('Turn on GPS').click();
    await expect.poll(() => app.deviceCalls()).toContain('openLocationSettings');
  });

  test('Search instead puts the cursor in the search field', async ({ app }) => {
    await openPicker(app, { device: { gps: false } });
    await app.button('Search instead').click();
    await app.typeWhenFocused('Anna');
    await expect(app.textField('Search area, street or locality')).toHaveValue('Anna');
  });

  test('a failed address lookup offers Retry and Pin on map', async ({ app }) => {
    await openPicker(app, { device: { lookup: 'fail' } });

    await expect(app.shows("Couldn't find your address").first()).toBeVisible();
    await expect(app.shows('GPS is on, but the lookup timed out (weak signal).').first()).toBeVisible();
    await expect(app.button('Retry')).toBeVisible();
    await expect(app.button('Pin on map')).toBeVisible();
  });

  test('no GPS fix shows the same lookup failure', async ({ app }) => {
    await openPicker(app, { device: { position: null } });
    await expect(app.shows("Couldn't find your address").first()).toBeVisible({ timeout: 10_000 });
  });

  test('Retry recovers once the lookup works', async ({ app }) => {
    await openPicker(app, { device: { lookup: 'fail' } });
    await expect(app.shows("Couldn't find your address").first()).toBeVisible();

    await app.setDevice({ lookup: 'ok' });
    await app.button('Retry').click();
    await expect(app.shows('Anna Nagar, Chennai, Tamil Nadu - 600040').first()).toBeVisible();
    await expect(app.shows("Couldn't find your address")).toHaveCount(0);
  });

  test('Pin on map picks a spot by hand', async ({ app }) => {
    await openPicker(app, { device: { lookup: 'fail' } });
    await app.button('Pin on map').click();
    await expect(app.button('Confirm location')).toBeVisible();

    await app.setDevice({ lookup: 'ok' });
    await app.panMap(T_NAGAR);
    await expect(app.shows('Usman Road, T. Nagar').first()).toBeVisible();
    await app.button('Confirm location').click();
    await expect(picked(app)).toHaveText('Picked: T. Nagar / Chennai');
  });
});

test.describe('Permission off - location (soft prompt)', () => {
  test('the soft prompt explains why and offers Turn on location or Not now', async ({ app }) => {
    await app.launch({ firstOpenDone: true });
    await app.open(PROMPTS);
    await app.button('Show location soft prompt').click();

    await expect(app.shows('Turn on location for salons near you').first()).toBeVisible();
    await expect(
      app.shows("We use it to show distance, open salons and travel time. It's never shared with salons.").first(),
    ).toBeVisible();
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);

    await app.button('Turn on location').click();
    await expect(app.shows('Result: allow').first()).toBeVisible();

    await app.button('Show location soft prompt').click();
    await app.button('Not now').click();
    await expect(app.shows('Result: deny').first()).toBeVisible();
  });

  test('with manual entry, the second choice is Enter area manually', async ({ app }) => {
    await app.launch({ firstOpenDone: true });
    await app.open(PROMPTS);
    await app.button('Show location soft prompt with manual entry').click();

    await expect(app.button('Not now')).toHaveCount(0);
    await app.button('Enter area manually').click();
    await expect(app.shows('Result: manual').first()).toBeVisible();
  });

  test('the prompt stays until the user chooses', async ({ app }) => {
    await app.launch({ firstOpenDone: true });
    await app.open(PROMPTS);
    await app.button('Show location soft prompt').click();
    await app.page.mouse.click(10, 60);
    await expect(app.shows('Turn on location for salons near you').first()).toBeVisible();
  });

  test('a denied permission in the picker can be asked for again', async ({ app }) => {
    await openPicker(app, { device: { permission: 'denied', onRequest: 'deny' } });

    await expect(app.shows('Location permission denied').first()).toBeVisible();
    await expect(app.shows('You can still search for your area.').first()).toBeVisible();

    await app.setDevice({ onRequest: 'grant' });
    await app.button('Allow').click();
    await expect(app.shows('Use current location').first()).toBeVisible();
    await expect(app.shows('Anna Nagar, Chennai, Tamil Nadu - 600040').first()).toBeVisible();
  });

  test('with saved addresses, the denied card points to them', async ({ app }) => {
    await openPicker(app, { savedAddresses: [HOME_ADDRESS], device: { permission: 'denied', onRequest: 'deny' } });
    await expect(app.shows('You can still pick a saved address or search.').first()).toBeVisible();
  });
});

test.describe('Permission - location blocked (open settings)', () => {
  test('the picker sends the user to settings with 3 steps', async ({ app }) => {
    await openPicker(app, { device: { permission: 'blocked' } });
    await expect(app.shows('Location permission denied').first()).toBeVisible();
    await app.button('Allow').click();

    await expect(app.shows('Allow location in Settings').first()).toBeVisible();
    await expect(app.shows("You've blocked location for GloUp. Turn it on in 3 quick steps:").first()).toBeVisible();
    for (const step of ['Tap Open settings below', 'Go to Permissions → Location', 'Choose Allow only while using the app']) {
      await expect.soft(app.shows(step).first()).toBeVisible();
    }
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);

    await app.button('Open settings').click();
    await expect.poll(() => app.deviceCalls()).toContain('openAppSettings');
  });

  test('Not now closes without opening settings', async ({ app }) => {
    await openPicker(app, { device: { permission: 'blocked' } });
    await app.button('Allow').click();
    await app.button('Not now').click();

    await expect(app.shows('Allow location in Settings')).toHaveCount(0);
    expect(await app.deviceCalls()).not.toContain('openAppSettings');
  });

  test('a blocked user is never shown the OS prompt', async ({ app }) => {
    await openPicker(app, { device: { permission: 'blocked' } });
    await expect(app.shows('Location permission denied').first()).toBeVisible();
    expect(await app.deviceCalls()).not.toContain('requestPermission');
  });

  test('from Home, the secondary action keeps the current area', async ({ app }) => {
    await app.launch({ firstOpenDone: true, area: 'Anna Nagar' });
    await app.open(PROMPTS);
    await app.button('Show location blocked sheet').click();
    await app.button('Keep using Anna Nagar').click();
    await expect(app.shows('Result: dismissed').first()).toBeVisible();
  });
});

test.describe('Permission - notifications off', () => {
  test('the prompt previews reminders and deals', async ({ app }) => {
    await app.launch({ firstOpenDone: true });
    await app.open(PROMPTS);
    await app.button('Show notification sheet').click();

    for (const text of [
      'Never miss your appointment',
      'Get a reminder before each slot, booking updates and Flash deals. Change this any time in Profile.',
      'Your slot is in 2 hours',
      'Glamour Studio · 11:30 AM · PIN 8347',
      'Flash: 45% off massages till 6:30 PM',
      '3 salons near you',
    ]) {
      await expect.soft(app.shows(text).first()).toBeVisible();
    }
    expect(await app.flutterErrors(), 'layout errors').toEqual([]);
  });

  test('Allow notifications reports yes', async ({ app }) => {
    await app.launch({ firstOpenDone: true });
    await app.open(PROMPTS);
    await app.button('Show notification sheet').click();
    await app.button('Allow notifications').click();
    await expect(app.shows('Result: allow').first()).toBeVisible();
  });

  test('Not now reports no', async ({ app }) => {
    await app.launch({ firstOpenDone: true });
    await app.open(PROMPTS);
    await app.button('Show notification sheet').click();
    await app.button('Not now').click();
    await expect(app.shows('Result: not now').first()).toBeVisible();
  });

  test('the prompt cannot be dismissed by tapping outside', async ({ app }) => {
    await app.launch({ firstOpenDone: true });
    await app.open(PROMPTS);
    await app.button('Show notification sheet').click();
    await app.page.mouse.click(10, 60);
    await expect(app.shows('Never miss your appointment').first()).toBeVisible();
  });
});
