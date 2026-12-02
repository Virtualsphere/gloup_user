// Ticket #7 "Home & discovery" (Figma 3-2, 5-2, 6-2, 67-2): bottom bar, Home
// header and content, welcome offer, Filters & Sort, Category, Favorites.
// One test per row of Gloup_UserApp_HomeDiscovery_UITestCases_Report.xlsx;
// the title starts with the case ID.
import type { Locator } from '@playwright/test';
import { expect, test, type LaunchApp } from '../support/launch-app.ts';
import {
  BARE, GLAM, LOTUS, PLAIN, FakeBackend, actual, contrastIn, copied, drag, guest, isRed,
  launchHome, near, openIn, pixels, pressBack, pullToRefresh, scrollDown, scrollTo, semanticsDump, share,
  signedIn, spyClipboard, waitForList, welcomeOffer,
} from '../support/discovery.ts';
import { ANNA_NAGAR, NEARBY_LOCALITIES, PLACES, T_NAGAR } from '../support/places.ts';

// Every test launches its own app, so they can run side by side.
test.describe.configure({ mode: 'parallel' });

const HOME_HEADING = 'What are you looking for?';
const T_NAGAR_ADDRESS = {
  id: '9', label: 'other' as const, name: 'Office', flat: 'Floor 2', street: 'Usman Road, T. Nagar', area: 'T. Nagar',
  city: 'Chennai', region: 'Chennai, Tamil Nadu 600017', latitude: T_NAGAR.lat, longitude: T_NAGAR.lng,
};
type Box = { x: number; y: number; width: number; height: number };

const note = (text: string) => test.info().annotations.push(actual(text));
const btn = (app: LaunchApp, name: string | RegExp) => app.page.getByRole('button', { name, exact: typeof name === 'string' });
const card = (app: LaunchApp, name: string) => app.page.locator(`flt-semantics[role="group"][aria-label*=${JSON.stringify(name)}]`).first();
const labelOf = async (l: Locator) => (await l.getAttribute('aria-label')) ?? (await l.textContent()) ?? '';
const salonsCall = (b: FakeBackend) => b.lastCall('/v2/get-all-stores');
const tapBox = (app: LaunchApp, b: Box) => app.page.mouse.click(b.x + b.width / 2, b.y + b.height / 2);
const errorsNow = (app: LaunchApp) => app.flutterErrors();
const inMs = (ms: number) => new Date(Date.now() + ms).toISOString();
const banners3 = () => [1, 2, 3].map((i) => ({ id: String(i), imageUrl: `banners/banner-${i}.png` }));

async function box(l: Locator): Promise<Box> {
  await expect(l.first()).toBeVisible();
  for (let i = 0; i < 5; i++) {
    const b = await l.first().boundingBox({ timeout: 2000 }).catch(() => null);
    if (b) return b;
  }
  throw new Error(`no box for ${l}`);
}

/** The salon list heading ("N salons around you"). */
const heading = (app: LaunchApp) => app.page.getByText(/salons? around you$/).first();

async function home(app: LaunchApp, stored = signedIn(), setup?: (b: FakeBackend) => void) {
  const b = await launchHome(app, stored, setup);
  await waitForList(app);
  return b;
}

async function reopenHome(app: LaunchApp) {
  await app.reload();
  await app.open('/home');
}

/** The unlabelled heart button on a salon card (Home or Favorites). */
async function heartOf(app: LaunchApp, name: string) {
  const c = await box(card(app, name));
  const { width } = app.page.viewportSize()!;
  const all = await semanticsDump(app);
  const heart = all.find((n) => n.role === 'button' && !n.text && n.x > width - 90 && n.y >= c.y - 5 && n.y < c.y + 70);
  if (!heart) throw new Error(`no heart for ${name}`);
  return heart;
}

const heartIsRed = async (app: LaunchApp, name: string) => (await share(app, await heartOf(app, name), isRed)) > 0.04;

/** Is a chip / quick pick drawn as selected (light-blue fill)? */
const looksSelected = async (app: LaunchApp, l: Locator) => (await share(app, await box(l), (p) => near(p, '#E8F3FC', 10))) > 0.25;

/** Is the round radio at the end of a Filters option filled? */
async function radioOn(app: LaunchApp, option: Locator) {
  const b = await box(option);
  return (await share(app, { x: b.x + b.width - 46, y: b.y + 8, width: 30, height: b.height - 16 }, (p) => near(p, '#262A30', 30))) > 0.2;
}

/** Blue dot next to a rail item. */
async function railDot(app: LaunchApp, item: string) {
  const px = await pixels(app, await box(btn(app, item)));
  return px.filter((p) => near(p, '#2E6FA6', 40)).length >= 6;
}

async function openFilters(app: LaunchApp) {
  await app.tap(btn(app, /^Filters/));
  await expect(app.text('Filters and sorting')).toBeVisible();
}

async function pane(app: LaunchApp, name: string) {
  await app.tap(btn(app, name));
  await expect(app.text(name.toUpperCase())).toBeVisible();
}

/** "Show N salons" button. */
const showButton = (app: LaunchApp) => btn(app, /^Show (\d+ )?salons?$/);

/** Taps the X in a sheet or dialog header: the unlabelled button highest on the right. */
async function tapCloseX(app: LaunchApp, below = 0) {
  const { width } = app.page.viewportSize()!;
  const all = await semanticsDump(app);
  const x = all.filter((n) => n.role === 'button' && !n.text && n.x > width * 0.6 && n.y > below).sort((a, b) => a.y - b.y)[0];
  if (!x) throw new Error('no close button');
  await tapBox(app, x);
}

/** The app bar's back arrow (top left). */
async function tapAppBarBack(app: LaunchApp) {
  const all = await semanticsDump(app);
  const back = all.filter((n) => n.role === 'button' && !n.text && n.x < 60 && n.y < 140).sort((a, b) => a.y - b.y)[0];
  if (!back) throw new Error('no back arrow');
  await tapBox(app, back);
}

/** Dark pixels' x centre in the banner dots row (which dot is active). */
async function activeDotX(app: LaunchApp) {
  const h = await box(app.text(HOME_HEADING));
  const { width } = app.page.viewportSize()!;
  const w = Math.round(width);
  const px = await pixels(app, { x: 0, y: h.y - 48, width: w, height: 30 });
  let sum = 0; let n = 0;
  px.forEach((p, i) => { if (near(p, '#262A30', 30)) { sum += i % w; n++; } });
  return n ? sum / n : null;
}

/** A horizontal grey line ≥ 14 px long in the lower part of a card (strikethrough). */
async function strikeRun(app: LaunchApp, b: Box) {
  const area = { x: Math.round(b.x), y: Math.round(b.y + b.height * 0.75), width: Math.round(b.width), height: Math.round(b.height * 0.25) };
  const shot = await pixels(app, area);
  const w = area.width;
  for (let row = 0; row < shot.length / w; row++) {
    let run = 0;
    for (let col = 0; col < w; col++) {
      const p = shot[row * w + col];
      if (p && near(p, '#9AA0A8', 30)) { run++; if (run >= 14) return true; } else run = 0;
    }
  }
  return false;
}

async function pickSavedAddressFromHeader(app: LaunchApp) {
  await app.tap(btn(app, /^Anna Nagar/));
  await expect(app.shows('Select a location').first()).toBeVisible({ timeout: 10_000 });
  await app.tap(app.shows('Floor 2').first());
}

const goTab = (app: LaunchApp, tab: 'Home' | 'Bookings' | 'Favorites' | 'Profile') => app.tap(btn(app, tab));

/** Simulates returning to the app from system settings. */
async function resumeApp(app: LaunchApp) {
  await app.page.evaluate(() => {
    const set = (hidden: boolean) => {
      Object.defineProperty(document, 'visibilityState', { value: hidden ? 'hidden' : 'visible', configurable: true });
      Object.defineProperty(document, 'hidden', { value: hidden, configurable: true });
      document.dispatchEvent(new Event('visibilitychange'));
    };
    window.dispatchEvent(new Event('blur'));
    set(true);
    set(false);
    window.dispatchEvent(new Event('focus'));
  });
}

const indicatorOn = async (app: LaunchApp, tab: string) => {
  const b = await box(btn(app, tab));
  return (await share(app, { x: b.x + b.width / 2 - 20, y: b.y, width: 40, height: 3 }, (p) => near(p, '#262A30', 30))) > 0.5;
};

// =====================================================================
test.describe('Bottom Navigation', () => {
  test('HD001 bar shows exactly 4 tabs with icons and a 1px top border', async ({ app }) => {
    await home(app);
    for (const t of ['Home', 'Bookings', 'Favorites', 'Profile']) await expect(btn(app, t)).toBeVisible();
    await expect(btn(app, 'Explore')).toHaveCount(0);
    const tabs = await Promise.all(['Home', 'Bookings', 'Favorites', 'Profile'].map((t) => box(btn(app, t))));
    for (let i = 1; i < 4; i++) expect(tabs[i].x).toBeGreaterThan(tabs[i - 1].x);
    expect(Math.round(tabs[0].height)).toBe(62);
    const { height, width } = app.page.viewportSize()!;
    expect(tabs[0].y + tabs[0].height).toBeLessThanOrEqual(height - app.device.portrait[2] + 1);
    const border = await pixels(app, { x: 0, y: Math.round(tabs[0].y) - 1, width: Math.round(width), height: 2 });
    expect(border.filter((p) => near(p, '#E4E7EB', 14)).length / border.length).toBeGreaterThan(0.4);
  });

  test('HD002 active tab shows the top indicator line and a dark label', async ({ app }) => {
    await home(app);
    const label = async (t: string) => { const b = await box(btn(app, t)); return share(app, { x: b.x + 10, y: b.y + 38, width: b.width - 20, height: 20 }, (p) => near(p, '#262A30', 40)); };
    expect(await indicatorOn(app, 'Home')).toBe(true);
    const homeLabel = await label('Home');
    for (const t of ['Bookings', 'Favorites', 'Profile']) {
      expect(await indicatorOn(app, t)).toBe(false);
      expect(await label(t)).toBeLessThan(homeLabel);
    }
  });

  test('HD003 tapping each tab opens its screen and moves the indicator', async ({ app }) => {
    await home(app);
    await goTab(app, 'Bookings');
    await expect(app.text('E2E stub bookings')).toBeVisible();
    expect(await indicatorOn(app, 'Bookings')).toBe(true);
    await goTab(app, 'Favorites');
    await expect(app.text('3 saved')).toBeVisible();
    expect(await indicatorOn(app, 'Favorites')).toBe(true);
    await goTab(app, 'Profile');
    await expect(app.text('E2E stub profile')).toBeVisible();
    expect(await indicatorOn(app, 'Profile')).toBe(true);
    await goTab(app, 'Home');
    await expect(app.text(HOME_HEADING)).toBeVisible();
    expect(await indicatorOn(app, 'Home')).toBe(true);
    note('As expected on both phones. Bookings and Profile are placeholders in this harness (their screens are outside ticket #7).');
  });

  test('HD004 each tab keeps its scroll position', async ({ app }) => {
    const b = await home(app);
    const fifth = b.query({ gender: 'male' })[4].salonName;
    const before = await scrollTo(app, card(app, fifth));
    await goTab(app, 'Favorites');
    await expect(app.text('3 saved')).toBeVisible();
    await goTab(app, 'Home');
    const after = await box(card(app, fifth));
    expect(Math.abs(after.y - before.y)).toBeLessThan(4);
  });

  test('HD005 "See all" by categories opens Explore and Back returns to Home', async ({ app }) => {
    await home(app);
    await app.tap(btn(app, 'See all').first());
    await expect(app.page.getByRole('textbox')).toBeVisible();
    await expect(btn(app, 'Bookings')).toHaveCount(0);
    const backArrow = (await semanticsDump(app)).filter((n) => n.role === 'button' && !n.text && n.x < 60 && n.y < 140);
    const handled = await pressBack(app);
    note(`Explore opened full screen without the bottom bar. App bar back arrow: ${backArrow.length ? 'present' : 'none'}. Android Back: ${handled ? 'returned to Home' : 'nothing to go back to, so Android would close the app'}. On iOS there is no back arrow and no screen to swipe back to.`);
    expect((await app.deviceCalls()).includes('appClosed'), 'Android Back closed the app instead of returning to Home').toBe(false);
    await expect(app.text(HOME_HEADING)).toBeVisible();
  });

  test('HD006 bottom bar hidden on Category and back on return', async ({ app }) => {
    await home(app);
    await app.tap(btn(app, 'Haircut').first());
    await expect(app.textContaining('salons · Anna Nagar')).toBeVisible();
    await expect(btn(app, 'Bookings')).toHaveCount(0);
    await tapAppBarBack(app);
    await expect(btn(app, 'Bookings')).toBeVisible();
    await expect(app.text(HOME_HEADING)).toBeVisible();
    expect(await indicatorOn(app, 'Home')).toBe(true);
  });

  test('HD007 a guest can switch to every tab', async ({ app }) => {
    await home(app, guest());
    for (const t of ['Bookings', 'Favorites', 'Profile', 'Home'] as const) await goTab(app, t);
    await goTab(app, 'Favorites');
    await expect(app.text('Login to View Favorites')).toBeVisible();
    await goTab(app, 'Home');
    await expect(app.text(HOME_HEADING)).toBeVisible();
    expect(await errorsNow(app)).toEqual([]);
  });
});

// =====================================================================
test.describe('Home Header', () => {
  test('HD008 header shows every element', async ({ app }) => {
    await home(app);
    await expect(btn(app, /^Anna Nagar\s+Chennai$/)).toBeVisible();
    await expect(btn(app, /^Wallet balance ₹250/)).toBeVisible();
    await expect(btn(app, 'P')).toBeVisible();
    await expect(btn(app, 'Search "hair spa"')).toBeVisible();
    await expect(app.page.getByRole('switch', { name: /Include unisex salons/ })).toBeVisible();
    await expect(btn(app, /^Male/)).toBeVisible();
    await expect(btn(app, /^Female/)).toBeVisible();
    const [pill, wallet, avatar] = await Promise.all([btn(app, /^Anna Nagar/), btn(app, /^Wallet/), btn(app, 'P')].map(box));
    expect(pill.x).toBeLessThan(wallet.x);
    expect(wallet.x).toBeLessThan(avatar.x);
    const search = await box(btn(app, 'Search "hair spa"'));
    const tabs = await box(btn(app, /^Male/));
    expect(search.y).toBeGreaterThan(pill.y);
    expect(tabs.y).toBeGreaterThan(search.y);
  });

  test('HD009 "Getting location..." while the fix loads, then area and city', async ({ app }) => {
    await launchHome(app, { ...signedIn(), device: { permission: 'denied', onRequest: 'grant', position: ANNA_NAGAR, places: PLACES } });
    await expect(app.shows('Turn on location for salons near you').first()).toBeVisible({ timeout: 15_000 });
    await expect(app.textContaining('Getting location...')).toBeVisible();
    await app.tap(btn(app, 'Turn on location'));
    await expect(btn(app, /^Anna Nagar\s+Chennai$/)).toBeVisible({ timeout: 10_000 });
    note('As expected on both phones. The location prompt held the fix back, which is when "Getting location..." shows.');
  });

  test('HD010 only the city when the area is unknown', async ({ app }) => {
    const stored = signedIn();
    for (const k of ['user_latitude', 'user_longitude', 'user_area', 'user_city']) delete stored.prefs![k];
    await launchHome(app, { ...stored, device: { permission: 'denied', onRequest: 'deny', position: ANNA_NAGAR, places: PLACES } });
    await expect(app.shows('Turn on location for salons near you').first()).toBeVisible({ timeout: 15_000 });
    await pressBack(app); // dismiss the prompt without choosing
    await expect(btn(app, 'Chennai')).toBeVisible({ timeout: 10_000 });
    expect(await errorsNow(app)).toEqual([]);
  });

  test('HD011 picking a new location updates the header and reloads Home', async ({ app }) => {
    await app.respondPlaces('nearbysearch', NEARBY_LOCALITIES);
    const b = await home(app, { ...signedIn(), savedAddresses: [T_NAGAR_ADDRESS] });
    const before = b.callsTo('/v2/get-all-stores').length;
    const bannersBefore = b.callsTo('/v2/getbanner').length;
    await pickSavedAddressFromHeader(app);
    await expect(btn(app, /^T\. Nagar\s+Chennai$/)).toBeVisible({ timeout: 10_000 });
    await expect(app.textContaining('Location updated to Chennai')).toBeVisible();
    await expect.poll(() => b.callsTo('/v2/get-all-stores').length).toBeGreaterThan(before);
    expect(salonsCall(b)!.query.lat).toBe(String(T_NAGAR.lat));
    expect(b.callsTo('/v2/getbanner').length).toBeGreaterThan(bannersBefore);
  });

  test('HD012 leaving the picker without choosing keeps the location', async ({ app }) => {
    await app.respondPlaces('nearbysearch', NEARBY_LOCALITIES);
    const b = await home(app);
    await app.page.waitForTimeout(1000);
    const before = b.callsTo('/v2/get-all-stores').length;
    await app.tap(btn(app, /^Anna Nagar/));
    await expect(app.shows('Select a location').first()).toBeVisible({ timeout: 10_000 });
    await pressBack(app);
    await expect(btn(app, /^Anna Nagar\s+Chennai$/)).toBeVisible();
    await app.page.waitForTimeout(800);
    expect(b.callsTo('/v2/get-all-stores').length).toBe(before);
    await expect(app.textContaining('Location updated')).toHaveCount(0);
  });

  test('HD013 a long area name does not push the wallet chip off screen', async ({ app }) => {
    await app.page.setViewportSize({ width: 360, height: 640 });
    await home(app, signedIn({ user_area: 'Thiruvanmiyur Kalakshetra Colony' }));
    const pill = await box(btn(app, /^Thiruvanmiyur/));
    const wallet = await box(btn(app, /^Wallet/));
    const avatar = await box(btn(app, 'P'));
    expect(pill.x + pill.width).toBeLessThanOrEqual(wallet.x + 1);
    expect(avatar.x + avatar.width).toBeLessThanOrEqual(360);
    expect(await errorsNow(app)).toEqual([]);
    note('As expected on both phones, at 360 dp wide.');
  });

  test('HD014 wallet chip formats the balance', async ({ app }) => {
    const b = await home(app);
    await expect(btn(app, /^Wallet balance ₹250\b/)).toBeVisible();
    for (const [raw, shown] of [['99.5', '₹99\\.50'], ['0', '₹0']]) {
      b.profile = { ...b.profile, wallet: raw };
      await reopenHome(app);
      await expect(btn(app, new RegExp(`^Wallet balance ${shown}\\b`))).toBeVisible({ timeout: 10_000 });
    }
  });

  test('HD015 tapping the wallet chip opens Wallet', async ({ app }) => {
    await home(app);
    await app.tap(btn(app, /^Wallet/));
    await expect(app.text('E2E stub wallet')).toBeVisible();
    await pressBack(app);
    await expect(app.text(HOME_HEADING)).toBeVisible();
    note('As expected on both phones (Wallet itself is a placeholder here).');
  });

  test('HD016 a guest sees no wallet chip', async ({ app }) => {
    await home(app, guest());
    await expect(btn(app, /^Wallet/)).toHaveCount(0);
    await expect(btn(app, 'P')).toHaveCount(0);
    await expect(btn(app, /^Anna Nagar\s+Chennai$/)).toBeVisible();
  });

  test('HD017 tapping the avatar opens the Profile tab', async ({ app }) => {
    await home(app);
    await app.tap(btn(app, 'P'));
    await expect(app.text('E2E stub profile')).toBeVisible();
    expect(await indicatorOn(app, 'Profile')).toBe(true);
  });

  test('HD018 search bar and mic open salon search', async ({ app }) => {
    await home(app);
    const s = await box(btn(app, 'Search "hair spa"'));
    await app.page.mouse.click(s.x + 80, s.y + s.height / 2);
    await expect(app.text('E2E stub salon search')).toBeVisible();
    await pressBack(app);
    await expect(app.text(HOME_HEADING)).toBeVisible();
    await app.page.mouse.click(s.x + s.width - 25, s.y + s.height / 2);
    await expect(app.text('E2E stub salon search')).toBeVisible();
  });

  test('HD019 default gender controls on a fresh install', async ({ app }) => {
    const b = await home(app);
    await expect(app.page.getByRole('switch', { name: /Include unisex/ })).toHaveAttribute('aria-checked', 'true');
    expect(await share(app, await box(btn(app, /^Male/)), (p) => near(p, '#FFFFFF', 4))).toBeGreaterThan(0.6);
    expect(await share(app, await box(btn(app, /^Female/)), (p) => near(p, '#FFFFFF', 4))).toBeLessThan(0.2);
    expect(salonsCall(b)!.query.gender).toBe('male');
  });

  test('HD020 Female reloads popular services and salons for women', async ({ app }) => {
    const b = await home(app);
    await app.tap(btn(app, /^Female/));
    await expect.poll(() => salonsCall(b)?.query.gender).toBe('female');
    expect(b.lastCall('/v2/services/top-categories')!.body).toEqual({ sex: 'female' });
    await expect(btn(app, /^Threading/)).toBeVisible();
    await expect(btn(app, /^Beard Trim/)).toHaveCount(0);
    await expect(heading(app)).toHaveText(`${b.query({ gender: 'female' }).length} salons around you`);
    expect(await share(app, await box(btn(app, /^Female/)), (p) => near(p, '#FFFFFF', 4))).toBeGreaterThan(0.6);
  });

  test('HD021 UNI SEX off hides unisex salons', async ({ app }) => {
    const b = await home(app);
    const sw = app.page.getByRole('switch', { name: /Include unisex/ });
    await app.tap(sw);
    await expect(sw).toHaveAttribute('aria-checked', 'false');
    await expect.poll(() => salonsCall(b)?.query.gender).toBe('male_only');
    await expect(heading(app)).toHaveText(`${b.query({ gender: 'male_only' }).length} salons around you`);
    await app.tap(sw);
    await expect.poll(() => salonsCall(b)?.query.gender).toBe('male');
    await expect(heading(app)).toHaveText(`${b.query({ gender: 'male' }).length} salons around you`);
  });

  test('HD022 gender choice is remembered after restart', async ({ app }) => {
    const b = await home(app);
    await app.tap(btn(app, /^Female/));
    await app.tap(app.page.getByRole('switch', { name: /Include unisex/ }));
    await expect.poll(() => salonsCall(b)?.query.gender).toBe('female_only');
    await reopenHome(app);
    await waitForList(app);
    await expect(app.page.getByRole('switch', { name: /Include unisex/ })).toHaveAttribute('aria-checked', 'false');
    expect(salonsCall(b)!.query.gender).toBe('female_only');
    expect(await share(app, await box(btn(app, /^Female/)), (p) => near(p, '#FFFFFF', 4))).toBeGreaterThan(0.6);
  });

  test('HD023 fast Male/Female switching ends on the last choice', async ({ app }) => {
    const b = await home(app, signedIn(), (be) => { be.delay['/v2/services/top-categories'] = 700; });
    for (const g of ['Male', 'Female', 'Male', 'Female']) {
      await app.tap(btn(app, new RegExp(`^${g}`)));
      await app.page.waitForTimeout(150);
    }
    await app.page.waitForTimeout(2500);
    await expect(btn(app, /^Threading/)).toBeVisible();
    await expect(btn(app, /^Beard Trim/)).toHaveCount(0);
    expect(salonsCall(b)!.query.gender).toBe('female');
  });

  const blocked = () => ({
    ...signedIn({ user_latitude: T_NAGAR.lat, user_longitude: T_NAGAR.lng, user_area: 'T. Nagar', user_city: 'Chennai' }),
    device: { permission: 'blocked' as const, position: ANNA_NAGAR, places: PLACES },
  });

  test('HD024 amber "Location access is blocked" banner', async ({ app }) => {
    await home(app, blocked());
    await expect(app.shows('Location access is blocked').first()).toBeVisible();
    await expect(app.shows('Distances are estimated from T. Nagar').first()).toBeVisible();
    await expect(app.shows('Fix').first()).toBeVisible();
    await expect(btn(app, /^T\. Nagar\s+Chennai \(set manually\)$/)).toBeVisible();
  });

  test('HD025 Fix opens the settings dialog and the banner clears after allowing', async ({ app }) => {
    await home(app, blocked());
    await app.tap(app.shows('Location access is blocked').first());
    await expect(app.shows('Allow location in Settings').first()).toBeVisible();
    await expect(app.shows('Keep using T. Nagar').first()).toBeVisible();
    await app.tap(btn(app, 'Open settings'));
    await expect.poll(() => app.deviceCalls()).toContain('openAppSettings');
    await app.setDevice({ permission: 'granted' });
    await resumeApp(app);
    await expect(app.shows('Location access is blocked')).toHaveCount(0, { timeout: 10_000 });
    await expect(btn(app, /^Anna Nagar\s+Chennai$/)).toBeVisible();
    note('As expected on both phones. System settings were simulated: the app asked to open them, location was then allowed and the app brought back to the foreground.');
  });
});

// =====================================================================
test.describe('Home Content', () => {
  test('HD026 banner carousel layout and auto-play', async ({ app }) => {
    await home(app);
    const x0 = await activeDotX(app);
    await app.page.waitForTimeout(4600);
    const x1 = await activeDotX(app);
    await app.page.waitForTimeout(4100);
    const x2 = await activeDotX(app);
    await app.page.waitForTimeout(4100);
    const x3 = await activeDotX(app);
    expect(x0).not.toBeNull();
    expect(x1!).toBeGreaterThan(x0! + 3);
    expect(x2!).toBeGreaterThan(x1! + 3);
    expect(Math.abs(x3! - x0!)).toBeLessThan(4);
    note('As expected on both phones: the active dot moved 1 → 2 → 3 and looped back to 1 about every 4 s; the next card peeks on the right.');
  });

  test('HD027 swiping a banner updates the dots', async ({ app }) => {
    await home(app);
    const h = await box(app.text(HOME_HEADING));
    const { width } = app.page.viewportSize()!;
    const y = h.y - 140;
    const x0 = await activeDotX(app);
    await drag(app, { x: width * 0.8, y }, { x: width * 0.1, y }, 6);
    await app.page.waitForTimeout(700);
    expect((await activeDotX(app))!).toBeGreaterThan(x0! + 3);
    await drag(app, { x: width * 0.1, y }, { x: width * 0.85, y }, 6);
    await app.page.waitForTimeout(700);
    expect(Math.abs((await activeDotX(app))! - x0!)).toBeLessThan(4);
  });

  test('HD028 one banner has no dots; no banners leave no gap; loading shows a placeholder', async ({ app }) => {
    const b = await home(app, signedIn(), (be) => { be.banners = be.banners.slice(0, 1); });
    expect(await activeDotX(app)).toBeNull();
    b.banners = [];
    await reopenHome(app); await waitForList(app);
    const hdr = await box(btn(app, /^Male/));
    const h = await box(app.text(HOME_HEADING));
    expect(h.y - (hdr.y + hdr.height)).toBeLessThan(80);
    b.banners = banners3(); b.delay['/v2/getbanner'] = 3000;
    await reopenHome(app);
    const h2 = await box(app.text(HOME_HEADING));
    const { width } = app.page.viewportSize()!;
    expect(await share(app, { x: 30, y: h2.y - 150, width: width - 60, height: 80 }, (p) => near(p, '#E4E7EB', 8))).toBeGreaterThan(0.8);
  });

  test('HD029 a broken banner image shows a plain dark card', async ({ app }) => {
    await home(app, signedIn(), (be) => { be.brokenImages.add('banners/banner-1.png'); });
    await app.page.waitForTimeout(800);
    const h = await box(app.text(HOME_HEADING));
    expect(await share(app, { x: 40, y: h.y - 160, width: 200, height: 80 }, (p) => near(p, '#262A30', 12))).toBeGreaterThan(0.9);
    expect(await errorsNow(app)).toEqual([]);
  });

  test('HD030 category grid shows up to 8 tiles in rows of 4', async ({ app }) => {
    await home(app);
    await expect(btn(app, 'See all').first()).toBeVisible();
    const names = ['Haircut', 'Facial', 'Spa', 'Waxing', 'Massage', 'Manicure', 'Pedicure', 'Bridal'];
    const boxes = await Promise.all(names.map((n) => box(btn(app, n).first())));
    for (let i = 1; i < 4; i++) expect(Math.abs(boxes[i].y - boxes[0].y)).toBeLessThan(2);
    for (let i = 5; i < 8; i++) expect(Math.abs(boxes[i].y - boxes[4].y)).toBeLessThan(2);
    expect(boxes[4].y).toBeGreaterThan(boxes[0].y + 50);
    await expect(btn(app, 'Threading')).toHaveCount(0);
    await expect(btn(app, 'Hair Color')).toHaveCount(0);
  });

  test('HD031 tapping a category tile opens its Category page', async ({ app }) => {
    const b = await home(app);
    await app.tap(btn(app, 'Spa').first());
    await expect(app.textContaining('· Anna Nagar')).toBeVisible();
    await expect.poll(() => salonsCall(b)?.query.category).toBe('3');
    const spa = await box(btn(app, 'Spa').first());
    expect(await share(app, { x: spa.x + 10, y: spa.y + spa.height - 6, width: spa.width - 20, height: 4 }, (p) => near(p, '#262A30', 40))).toBeGreaterThan(0.3);
    note('As expected on both phones: Category opened for Spa (category id 3), with Spa underlined in the round category row.');
  });

  test('HD032 a failed category load shows Retry and recovers', async ({ app }) => {
    const b = await home(app, signedIn(), (be) => { be.fail['/v2/getallcategory'] = 'error'; });
    await expect(app.text("Couldn't load categories")).toBeVisible();
    delete b.fail['/v2/getallcategory'];
    await app.tap(btn(app, 'Retry'));
    await expect(btn(app, 'Bridal')).toBeVisible();
    note('As expected on both phones (no connection simulated as a server error on the categories request).');
  });

  test('HD033 popular services show price with the struck-through MRP', async ({ app }) => {
    await home(app);
    await expect(app.text('Popular services nearby')).toBeVisible();
    const c = btn(app, /^Haircut\s+₹99\s+₹149$/);
    expect(await strikeRun(app, await scrollTo(app, c))).toBe(true);
  });

  test('HD034 no struck price when MRP missing or not higher', async ({ app }) => {
    await home(app);
    const { width } = app.page.viewportSize()!;
    for (const name of [/^Beard Trim\s+₹199$/, /^Hair Spa\s+₹299$/]) {
      const b = await scrollTo(app, btn(app, name));
      expect(await strikeRun(app, { ...b, width: Math.min(b.width, width - b.x - 1) })).toBe(false);
    }
  });

  test('HD035 service card and See all open the services page', async ({ app }) => {
    const b = await home(app);
    await scrollTo(app, btn(app, /^Haircut\s+₹99/));
    await app.tap(btn(app, /^Haircut\s+₹99/));
    await expect(app.textContaining('Available')).toBeVisible({ timeout: 10_000 });
    const fromCard = b.calls.filter((c) => c.path.endsWith('/v2/stores/by-category')).at(-1)?.body;
    await pressBack(app);
    await expect(app.text('Popular services nearby')).toBeVisible();
    await app.tap(btn(app, 'See all').nth(1));
    await expect(app.textContaining('Available')).toBeVisible({ timeout: 10_000 });
    const fromSeeAll = b.calls.filter((c) => c.path.endsWith('/v2/stores/by-category')).at(-1)?.body;
    note(`Services page opened from the Haircut card (request ${JSON.stringify(fromCard)}) and from See all (request ${JSON.stringify(fromSeeAll)}).`);
  });

  test('HD036 rail hidden when there are no popular services', async ({ app }) => {
    await home(app, signedIn(), (be) => { be.popular = { male: [], female: [] }; });
    await expect(app.text('Popular services nearby')).toHaveCount(0);
  });

  test('HD037 "N salons around you" heading', async ({ app }) => {
    const b = await home(app);
    await expect(heading(app)).toHaveText(`${b.query({ gender: 'male' }).length} salons around you`);
    b.salons = [GLAM];
    await reopenHome(app);
    await expect(heading(app)).toHaveText('1 salon around you');
    b.delay['/v2/get-all-stores'] = 3000;
    await reopenHome(app);
    await expect(app.text('Salons around you')).toBeVisible();
  });

  test('HD038 full salon card', async ({ app }) => {
    await home(app);
    const c = card(app, 'Glam Studio');
    await scrollTo(app, c);
    const label = await labelOf(c);
    for (const part of ['Promoted', '20% OFF', 'Glam Studio', '4.7', 'Haircut · Facial · Spa', '2.1k ratings', '1.2 km · Anna Nagar']) expect(label).toContain(part);
    expect(label).not.toContain('Waxing');
    expect((await heartOf(app, 'Glam Studio')).width).toBeGreaterThan(30);
  });

  test('HD039 plain salon card hides missing parts', async ({ app }) => {
    await home(app);
    const c = card(app, 'Plain Cuts');
    await scrollTo(app, c);
    const label = await labelOf(c);
    expect(label).not.toMatch(/Promoted|OFF|ratings/);
    expect(label).toContain('Beard Trim');
    expect(label).toContain('2.4 km · Anna Nagar West');
    expect(label.split('\n')).toHaveLength(3);
  });

  test('HD040 ratings count is shortened', async ({ app }) => {
    await home(app);
    for (const [name, text] of [['Urban Edge', '950 ratings'], ['Lotus Salon', '1k ratings'], ['Glam Studio', '2.1k ratings'], ['Velvet Spa', '12k ratings']]) {
      const c = card(app, name);
      await scrollTo(app, c);
      expect(await labelOf(c)).toContain(text);
    }
  });

  test('HD041 tapping a salon card opens Salon details', async ({ app }) => {
    await home(app);
    const before = await scrollTo(app, card(app, 'Urban Edge'));
    await tapBox(app, { ...before, height: 60 });
    await expect(app.text('E2E stub salon details: Urban Edge')).toBeVisible();
    await pressBack(app);
    const after = await box(card(app, 'Urban Edge'));
    expect(Math.abs(after.y - before.y)).toBeLessThan(4);
  });

  test('HD042 a guest tapping the heart is asked to log in', async ({ app }) => {
    const b = await home(app, guest());
    await scrollTo(app, card(app, 'Lotus Salon'));
    await tapBox(app, await heartOf(app, 'Lotus Salon'));
    await expect(app.text('Welcome Back!')).toBeVisible();
    expect(b.callsTo('/v2/favourites', 'POST')).toHaveLength(0);
    await expect(app.textContaining('E2E stub salon details')).toHaveCount(0);
  });

  test('HD043 heart saves and unsaves a salon', async ({ app }) => {
    const b = await home(app);
    await scrollTo(app, card(app, 'Lotus Salon'));
    expect(await heartIsRed(app, 'Lotus Salon')).toBe(false);
    await tapBox(app, await heartOf(app, 'Lotus Salon'));
    await expect.poll(() => heartIsRed(app, 'Lotus Salon')).toBe(true);
    expect(b.lastCall('/v2/favourites', 'POST')!.body).toEqual({ store_id: LOTUS.id });
    await goTab(app, 'Favorites');
    await expect(card(app, 'Lotus Salon')).toBeVisible();
    await goTab(app, 'Home');
    await tapBox(app, await heartOf(app, 'Lotus Salon'));
    await expect.poll(() => heartIsRed(app, 'Lotus Salon')).toBe(false);
    await goTab(app, 'Favorites');
    await expect(card(app, 'Lotus Salon')).toHaveCount(0, { timeout: 10_000 });
  });

  test('HD044 failed favourite update reverts the heart and shows an error', async ({ app }) => {
    await home(app);
    await scrollTo(app, card(app, 'Lotus Salon'));
    await app.page.context().setOffline(true);
    await tapBox(app, await heartOf(app, 'Lotus Salon'));
    await expect(app.textContaining('Failed to update favorite')).toBeVisible();
    await expect.poll(() => heartIsRed(app, 'Lotus Salon')).toBe(false);
    note('As expected on both phones (browser offline): heart stayed outlined, toast "Failed to update favorite. Please try again."');
  });

  test('HD045 more salons load at the end of the list', async ({ app }) => {
    const b = await home(app);
    const all = b.query({ gender: 'male' });
    await scrollTo(app, card(app, all.at(-1)!.salonName), 40);
    expect(b.callsTo('/v2/get-all-stores').map((c) => c.query.page)).toContain('2');
    for (let i = 0; i < 4; i++) await scrollDown(app, 0.6);
    await app.page.waitForTimeout(800);
    expect(b.callsTo('/v2/get-all-stores').filter((c) => c.query.page === '3')).toHaveLength(0);
    note(`As expected on both phones: page 1 (10) and page 2 (${all.length - 10}) loaded, the last card "${all.at(-1)!.salonName}" was reached, no page 3 was requested.`);
  });

  test('HD046 loading placeholders on first load', async ({ app }) => {
    await launchHome(app, signedIn(), (be) => { be.delay['/v2/get-all-stores'] = 3500; });
    await expect(app.text('Salons around you')).toBeVisible({ timeout: 10_000 });
    const h = await scrollTo(app, app.text('Salons around you'));
    await expect(card(app, 'Glam Studio')).toHaveCount(0);
    const { width } = app.page.viewportSize()!;
    const px = await pixels(app, { x: 20, y: Math.round(h.y + 80), width: Math.round(width - 40), height: 100 });
    expect(px.filter((p) => !near(p, '#F3F4F6', 3)).length / px.length).toBeGreaterThan(0.3);
    await expect(card(app, 'Glam Studio')).toBeVisible({ timeout: 10_000 });
  });

  test('HD047 empty message when no salons are nearby', async ({ app }) => {
    await home(app, signedIn(), (be) => { be.salons = []; });
    await expect(heading(app)).toHaveText('0 salons around you');
    await scrollTo(app, app.text('No salons found nearby'));
  });

  test('HD048 pull to refresh reloads Home and keeps filters', async ({ app }) => {
    const b = await home(app);
    await scrollTo(app, btn(app, 'Rating 4.0+'));
    await app.tap(btn(app, 'Rating 4.0+'));
    await expect.poll(() => salonsCall(b)?.query.minRating).toBe('4.0');
    const banners = b.callsTo('/v2/getbanner').length;
    const services = b.callsTo('/v2/services/top-categories').length;
    for (let i = 0; i < 4; i++) await drag(app, { x: 200, y: 200 }, { x: 200, y: 700 }, 6);
    await pullToRefresh(app);
    await expect.poll(() => b.callsTo('/v2/getbanner').length).toBeGreaterThan(banners);
    expect(b.callsTo('/v2/services/top-categories').length).toBeGreaterThan(services);
    expect(salonsCall(b)!.query.minRating).toBe('4.0');
    await scrollTo(app, btn(app, 'Rating 4.0+'));
    expect(await looksSelected(app, btn(app, 'Rating 4.0+'))).toBe(true);
  });
});

// =====================================================================
test.describe('Welcome Offer', () => {
  const withOffer = (over: Record<string, unknown> = {}) => (be: FakeBackend) => { be.offer = welcomeOffer(over); };
  const popup = (app: LaunchApp) => app.text('WELCOME GIFT');

  test('HD049 pop-up content and layout', async ({ app }) => {
    await launchHome(app, signedIn(), withOffer());
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    for (const t of ['Flat 50% off your first booking', 'Use this code on your first salon booking. Valid on all services.', 'WELCOME50']) await expect(app.text(t)).toBeVisible();
    for (const t of ['Copy', 'Book a salon', 'T&C apply']) await expect(btn(app, t)).toBeVisible();
    await expect(app.textContaining(' left')).toHaveCount(0);
    const { width } = app.page.viewportSize()!;
    expect(await share(app, { x: 2, y: 2, width: Math.round(width - 4), height: 30 }, (p) => p[0] < 130 && p[1] < 130 && p[2] < 130)).toBeGreaterThan(0.9);
  });

  test('HD050 pop-up appears only after the location prompt', async ({ app }) => {
    await launchHome(app, { ...signedIn(), device: { permission: 'denied', onRequest: 'grant', position: ANNA_NAGAR, places: PLACES } }, withOffer());
    await expect(app.shows('Turn on location for salons near you').first()).toBeVisible({ timeout: 15_000 });
    await app.page.waitForTimeout(1500);
    await expect(popup(app)).toHaveCount(0);
    await app.tap(btn(app, 'Turn on location'));
    await expect(popup(app)).toBeVisible({ timeout: 10_000 });
    await expect(app.shows('Turn on location for salons near you')).toHaveCount(0);
    note('Location prompt first, then the welcome pop-up, never on top of each other. The notification prompt cannot run in the browser (it needs Firebase), so its place in the order was not checked.');
  });

  test('HD051 shown only once for the same offer', async ({ app }) => {
    const b = await launchHome(app, signedIn(), withOffer());
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    await tapCloseX(app);
    await expect(popup(app)).toHaveCount(0);
    await reopenHome(app); await waitForList(app);
    await expect.poll(() => b.callsTo('/v2/home/welcome-offer').length).toBeGreaterThan(1);
    await app.page.waitForTimeout(1500);
    await expect(popup(app)).toHaveCount(0);
    await goTab(app, 'Favorites'); await goTab(app, 'Home');
    await app.page.waitForTimeout(1000);
    await expect(popup(app)).toHaveCount(0);
  });

  test('HD052 a new offer window shows it again once', async ({ app }) => {
    const b = await launchHome(app, signedIn(), withOffer());
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    await tapCloseX(app);
    b.offer = welcomeOffer({ validUntil: inMs(5 * 24 * 3600_000) });
    await reopenHome(app);
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    await tapCloseX(app);
    await reopenHome(app); await waitForList(app);
    await app.page.waitForTimeout(1500);
    await expect(popup(app)).toHaveCount(0);
  });

  test('HD053 a guest never sees the pop-up', async ({ app }) => {
    const b = await launchHome(app, guest(), withOffer());
    await waitForList(app);
    await app.page.waitForTimeout(3000);
    await expect(popup(app)).toHaveCount(0);
    expect(b.callsTo('/v2/home/welcome-offer')).toHaveLength(0);
  });

  test('HD054 an expired offer is not shown', async ({ app }) => {
    await launchHome(app, signedIn(), withOffer({ validUntil: inMs(-24 * 3600_000) }));
    await waitForList(app);
    await app.page.waitForTimeout(2500);
    await expect(popup(app)).toHaveCount(0);
  });

  test('HD055 countdown appears only in the last 6 hours', async ({ app }) => {
    test.setTimeout(120_000);
    const b = await launchHome(app, signedIn(), withOffer({ couponId: 1, validUntil: inMs((5 * 60 + 12) * 60_000 + 30_000) }));
    await expect(app.text('5h 12m left')).toBeVisible({ timeout: 15_000 });
    const cases: [number, string | null][] = [[42 * 60_000 + 30_000, '42m left'], [40_000, 'Less than a minute left'], [7 * 3600_000, null], [-1, null]];
    let id = 2;
    for (const [ms, text] of cases) {
      b.offer = welcomeOffer({ couponId: id++, validUntil: ms < 0 ? null : inMs(ms) });
      await reopenHome(app);
      await expect(popup(app)).toBeVisible({ timeout: 15_000 });
      if (text) await expect(app.text(text)).toBeVisible();
      else await expect(app.textContaining(' left')).toHaveCount(0);
    }
  });

  test('HD056 countdown updates while the pop-up stays open', async ({ app }) => {
    test.setTimeout(120_000);
    await launchHome(app, signedIn(), withOffer({ validUntil: inMs(10 * 60_000 + 12_000) }));
    await expect(app.text('10m left')).toBeVisible({ timeout: 15_000 });
    await expect(app.text('9m left')).toBeVisible({ timeout: 50_000 });
  });

  test('HD057 Copy puts the code on the clipboard', async ({ app }) => {
    await spyClipboard(app);
    await launchHome(app, signedIn(), withOffer());
    await app.tap(btn(app, 'Copy'));
    await expect(app.textContaining('Code WELCOME50 copied')).toBeVisible();
    expect(await copied(app)).toEqual(['WELCOME50']);
    await expect(popup(app)).toBeVisible();
  });

  test('HD058 Book a salon closes the pop-up and scrolls to the list', async ({ app }) => {
    await launchHome(app, signedIn(), withOffer());
    await waitForList(app);
    await app.tap(btn(app, 'Book a salon'));
    await expect(popup(app)).toHaveCount(0);
    await app.page.waitForTimeout(700);
    const h = await box(heading(app));
    expect(h.y).toBeLessThan(app.page.viewportSize()!.height * 0.35);
  });

  test('HD059 T&C apply opens Terms and Back returns', async ({ app }) => {
    await launchHome(app, signedIn(), withOffer());
    await app.tap(btn(app, 'T&C apply'));
    await expect(app.textContaining('E2E stub terms')).toBeVisible();
    await pressBack(app);
    await expect(app.textContaining('E2E stub terms')).toHaveCount(0);
    const stillOpen = (await popup(app).count()) > 0;
    if (stillOpen) await tapCloseX(app);
    await expect(app.text(HOME_HEADING)).toBeVisible();
    note(`Terms opened; Back returned to Home with the pop-up ${stillOpen ? 'still open (closed with X)' : 'already closed'}.`);
  });

  test('HD060 closes with X, a tap outside, and Android Back', async ({ app }) => {
    const b = await launchHome(app, signedIn(), withOffer({ couponId: 1 }));
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    await tapCloseX(app);
    await expect(popup(app)).toHaveCount(0);
    b.offer = welcomeOffer({ couponId: 2 });
    await reopenHome(app);
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    await app.page.mouse.click(8, app.page.viewportSize()!.height / 2);
    await expect(popup(app)).toHaveCount(0);
    b.offer = welcomeOffer({ couponId: 3 });
    await reopenHome(app);
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    await pressBack(app);
    await expect(popup(app)).toHaveCount(0);
    await expect(app.text(HOME_HEADING)).toBeVisible();
  });

  test('HD061 missing title and description fall back cleanly', async ({ app }) => {
    await launchHome(app, signedIn(), withOffer({ title: '', description: null }));
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    await expect(app.text('Welcome gift')).toBeVisible();
    await expect(app.textContaining('Use this code')).toHaveCount(0);
  });

  test('HD062 a broken offer API never blocks Home', async ({ app }) => {
    const b = await launchHome(app, signedIn(), (be) => { be.fail['/v2/home/welcome-offer'] = 'error'; });
    await waitForList(app);
    await app.page.waitForTimeout(1500);
    await expect(popup(app)).toHaveCount(0);
    delete b.fail['/v2/home/welcome-offer'];
    for (const offer of [null, { couponId: 7, title: 'No code' }]) {
      b.offer = offer as Record<string, unknown> | null;
      await reopenHome(app); await waitForList(app);
      await app.page.waitForTimeout(1500);
      await expect(popup(app)).toHaveCount(0);
    }
    await expect(app.textContaining('Server error')).toHaveCount(0);
    expect(await errorsNow(app)).toEqual([]);
    note('As expected on both phones for HTTP 500, an empty offer (no data) and an offer with no code.');
  });

  test('HD063 long text fits on a small phone with large text', async ({ app }) => {
    await app.page.setViewportSize({ width: 360, height: 640 });
    const be = new FakeBackend(app);
    be.offer = welcomeOffer({
      title: 'Flat 50% off your very first salon booking with Gloup this week',
      description: 'Use this code on your first salon booking. Valid on haircuts, facials, spa and grooming services at all partner salons near you. Limited period.',
    });
    await be.install();
    await app.launch(signedIn());
    await openIn(app, '/home', { textScale: 2 });
    await expect(popup(app)).toBeVisible({ timeout: 15_000 });
    expect(await errorsNow(app)).toEqual([]);
    await expect(btn(app, 'Copy')).toBeVisible();
    if (!(await btn(app, 'Book a salon').isVisible())) await drag(app, { x: 180, y: 500 }, { x: 180, y: 150 });
    await expect(btn(app, 'Book a salon')).toBeVisible();
    note('As expected on both phones at 360×640 with 2× text: no overflow, all buttons reachable.');
  });
});

// =====================================================================
test.describe('Filters & Sort', () => {
  const chips = async (app: LaunchApp) => { await scrollTo(app, btn(app, 'Nearest')); };

  test('HD064 chip row under the salon heading', async ({ app }) => {
    await home(app);
    await chips(app);
    for (const c of [/^Filters/, /^Sort/, 'Nearest', 'Rating 4.0+']) await expect(btn(app, c)).toBeVisible();
    await expect(btn(app, 'Offers')).toHaveCount(0);
    expect(await looksSelected(app, btn(app, 'Nearest'))).toBe(true);
    expect(await looksSelected(app, btn(app, 'Rating 4.0+'))).toBe(false);
  });

  test('HD065 Filters sheet layout', async ({ app }) => {
    const b = await home(app);
    await chips(app);
    await openFilters(app);
    for (const r of ['Sort by', 'Gender', 'Rating', 'Distance', 'Price', 'Offers']) await expect(btn(app, r)).toBeVisible();
    await expect(app.text('SORT BY')).toBeVisible();
    await expect(app.shows('QUICK PICKS').first()).toBeVisible();
    await expect(btn(app, 'Clear all')).toBeDisabled();
    await expect(showButton(app)).toHaveText(`Show ${b.query({ gender: 'male' }).length} salons`);
    expect((await box(app.text('Filters and sorting'))).y).toBeLessThan(app.page.viewportSize()!.height * 0.3);
  });

  test('HD066 each rail item shows the right options', async ({ app }) => {
    await home(app); await chips(app); await openFilters(app);
    const panes: Record<string, string[]> = {
      'Sort by': ['Relevance', 'Distance: nearest first', 'Rating: high to low', 'Price: low to high', 'Price: high to low'],
      Gender: ['Any', 'Male', 'Female', 'Unisex'],
      Rating: ['Any', '3.0+', '3.5+', '4.0+', '4.5+'],
      Distance: ['Any distance', 'Within 1 km', 'Within 2 km', 'Within 5 km', 'Within 10 km'],
      Price: ['Any price', 'Under ₹300', '₹300 – ₹600', '₹600 – ₹1000', 'Above ₹1000'],
    };
    for (const [name, options] of Object.entries(panes)) {
      await pane(app, name);
      for (const o of options) await expect(btn(app, o).first()).toBeVisible();
    }
    await pane(app, 'Offers');
    await expect(app.shows('Only salons with offers').first()).toBeVisible();
  });

  test('HD067 bullseye radio for the selected option', async ({ app }) => {
    await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Rating');
    await app.tap(btn(app, '4.0+').first());
    expect(await radioOn(app, btn(app, '4.0+').first())).toBe(true);
    await app.tap(btn(app, '3.5+'));
    expect(await radioOn(app, btn(app, '3.5+'))).toBe(true);
    for (const o of ['Any', '3.0+', '4.0+', '4.5+']) expect(await radioOn(app, btn(app, o).first()), o).toBe(false);
  });

  test('HD068 blue dot on rail items that have a filter', async ({ app }) => {
    await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Gender'); await app.tap(btn(app, 'Female'));
    await pane(app, 'Rating'); await app.tap(btn(app, '4.0+').first());
    await pane(app, 'Price'); await app.tap(btn(app, 'Under ₹300').first());
    await pane(app, 'Offers'); await app.tap(app.shows('Only salons with offers').first());
    await pane(app, 'Sort by'); await app.tap(btn(app, 'Rating: high to low'));
    for (const r of ['Gender', 'Rating', 'Price', 'Offers']) expect(await railDot(app, r), r).toBe(true);
    expect(await railDot(app, 'Sort by')).toBe(false);
    expect(await railDot(app, 'Distance')).toBe(false);
    await pane(app, 'Gender'); await app.tap(btn(app, 'Any'));
    expect(await railDot(app, 'Gender')).toBe(false);
  });

  test('HD069 "Show N salons" updates as filters change', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Rating'); await app.tap(btn(app, '4.5+'));
    await expect(showButton(app)).toHaveText(`Show ${b.query({ gender: 'male', minRating: '4.5' }).length} salons`);
    await app.tap(btn(app, 'Any'));
    await pane(app, 'Price'); await app.tap(btn(app, 'Above ₹1000'));
    expect(b.query({ gender: 'male', minPrice: '1000' })).toHaveLength(1);
    await expect(showButton(app)).toHaveText('Show 1 salon');
    await app.tap(showButton(app));
    await expect(heading(app)).toHaveText('1 salon around you');
  });

  test('HD070 button disabled when no salon matches', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Rating'); await app.tap(btn(app, '4.5+'));
    await pane(app, 'Price'); await app.tap(btn(app, 'Above ₹1000'));
    await pane(app, 'Distance'); await app.tap(btn(app, 'Within 1 km'));
    expect(b.query({ gender: 'male', minRating: '4.5', minPrice: '1000', maxDistance: '1' })).toHaveLength(0);
    await expect(showButton(app)).toHaveText('Show 0 salons');
    await expect(showButton(app)).toBeDisabled();
  });

  test('HD071 button still works when the count cannot load', async ({ app }) => {
    await home(app); await chips(app); await openFilters(app);
    await app.page.context().setOffline(true);
    await pane(app, 'Rating'); await app.tap(btn(app, '4.0+').first());
    await expect(btn(app, 'Show salons')).toBeVisible();
    await expect(btn(app, 'Show salons')).toBeEnabled();
    expect(await errorsNow(app)).toEqual([]);
  });

  test('HD072 applying filters reloads the list and shows the badge', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Gender'); await app.tap(btn(app, 'Female'));
    await pane(app, 'Price'); await app.tap(btn(app, 'Under ₹300').first());
    await app.tap(showButton(app));
    await expect(app.text('Filters and sorting')).toHaveCount(0);
    await expect.poll(() => salonsCall(b)?.query.maxPrice).toBe('300');
    expect(salonsCall(b)!.query.gender).toBe('female');
    await expect(btn(app, /^Filters\s*2$/)).toBeVisible();
  });

  test('HD073 sort does not count towards the badge', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await app.tap(btn(app, 'Rating: high to low'));
    await app.tap(showButton(app));
    await expect.poll(() => salonsCall(b)?.query.sort).toBe('rating');
    await expect(btn(app, 'Filters')).toBeVisible();
    await expect(btn(app, 'Sort: Rating')).toBeVisible();
    expect(await looksSelected(app, btn(app, 'Sort: Rating'))).toBe(true);
    expect(await looksSelected(app, btn(app, 'Nearest'))).toBe(false);
  });

  test('HD074 closing without applying discards changes', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Rating'); await app.tap(btn(app, '4.0+').first());
    await app.tap(showButton(app));
    await expect.poll(() => salonsCall(b)?.query.minRating).toBe('4.0');
    const listCalls = () => b.callsTo('/v2/get-all-stores').filter((c) => c.query.limit === '10').length;
    const calls = listCalls();
    await openFilters(app);
    await pane(app, 'Price'); await app.tap(btn(app, 'Under ₹300').first());
    await tapCloseX(app, 80);
    await expect(app.text('Filters and sorting')).toHaveCount(0);
    await openFilters(app);
    await pane(app, 'Price'); await app.tap(btn(app, 'Above ₹1000'));
    const sheet = await box(app.text('Filters and sorting'));
    await drag(app, { x: 200, y: sheet.y + 10 }, { x: 200, y: sheet.y + 600 }, 8);
    await expect(app.text('Filters and sorting')).toHaveCount(0);
    expect(listCalls()).toBe(calls);
    await expect(btn(app, /^Filters\s*1$/)).toBeVisible();
    await openFilters(app);
    expect(await railDot(app, 'Rating')).toBe(true);
    expect(await railDot(app, 'Price')).toBe(false);
  });

  test('HD075 Clear all resets everything including sort', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await app.tap(btn(app, 'Price: low to high'));
    await pane(app, 'Rating'); await app.tap(btn(app, '4.0+').first());
    await pane(app, 'Offers'); await app.tap(app.shows('Only salons with offers').first());
    await app.tap(showButton(app));
    await openFilters(app);
    await app.tap(btn(app, 'Clear all'));
    for (const r of ['Rating', 'Offers']) expect(await railDot(app, r)).toBe(false);
    await expect(btn(app, 'Clear all')).toBeDisabled();
    await expect(showButton(app)).toHaveText(`Show ${b.query({ gender: 'male' }).length} salons`);
    await app.tap(showButton(app));
    await expect.poll(() => salonsCall(b)?.query.sort).toBeUndefined();
    expect(salonsCall(b)!.query.minRating).toBeUndefined();
    await expect(btn(app, 'Filters')).toBeVisible();
    await expect(btn(app, 'Sort')).toBeVisible();
    expect(await looksSelected(app, btn(app, 'Nearest'))).toBe(true);
  });

  test('HD076 QUICK PICKS stay in sync with the panes', async ({ app }) => {
    await home(app); await chips(app); await openFilters(app);
    for (const [chip, paneName, option] of [['Rating 4.0+', 'Rating', '4.0+'], ['Unisex', 'Gender', 'Unisex'], ['Under ₹300', 'Price', 'Under ₹300']]) {
      await app.tap(btn(app, chip).last());
      expect(await looksSelected(app, btn(app, chip).last()), chip).toBe(true);
      await pane(app, paneName);
      expect(await radioOn(app, btn(app, option).first()), option).toBe(true);
      expect(await railDot(app, paneName)).toBe(true);
    }
    for (const [chip, paneName] of [['Rating 4.0+', 'Rating'], ['Unisex', 'Gender'], ['Under ₹300', 'Price']]) {
      await app.tap(btn(app, chip).last());
      expect(await railDot(app, paneName), paneName).toBe(false);
    }
  });

  test('HD077 Rating 4.0+ chip on Home toggles the filter', async ({ app }) => {
    const b = await home(app); await chips(app);
    await app.tap(btn(app, 'Rating 4.0+'));
    await expect.poll(() => salonsCall(b)?.query.minRating).toBe('4.0');
    expect(await looksSelected(app, btn(app, 'Rating 4.0+'))).toBe(true);
    await expect(btn(app, /^Filters\s*1$/)).toBeVisible();
    await openFilters(app);
    await pane(app, 'Rating');
    expect(await radioOn(app, btn(app, '4.0+').first())).toBe(true);
    await tapCloseX(app, 80);
    await app.tap(btn(app, 'Rating 4.0+'));
    await expect.poll(() => salonsCall(b)?.query.minRating).toBeUndefined();
    await expect(btn(app, 'Filters')).toBeVisible();
  });

  test('HD078 Nearest chip and the Sort chip label', async ({ app }) => {
    const b = await home(app); await chips(app);
    await app.tap(btn(app, 'Sort'));
    await app.tap(btn(app, 'Highest rated'));
    await expect(btn(app, 'Sort: Rating')).toBeVisible();
    expect(await looksSelected(app, btn(app, 'Nearest'))).toBe(false);
    await app.tap(btn(app, 'Nearest'));
    await expect(btn(app, 'Sort: Nearest')).toBeVisible();
    expect(await looksSelected(app, btn(app, 'Nearest'))).toBe(true);
    expect(salonsCall(b)!.query.sort).toBe('distance');
  });

  test('HD079 Sort sheet options and chip labels', async ({ app }) => {
    await home(app); await chips(app);
    const options = ['Relevance', 'Nearest first', 'Highest rated', 'Price: low to high', 'Price: high to low'];
    const labels = ['Sort', 'Sort: Nearest', 'Sort: Rating', 'Sort: Price ↑', 'Sort: Price ↓'];
    await app.tap(btn(app, /^Sort/));
    await expect(app.text('Sort by')).toBeVisible();
    for (const o of options) await expect(btn(app, o)).toBeVisible();
    await app.tap(btn(app, 'Relevance'));
    for (let i = 1; i < options.length; i++) {
      await app.tap(btn(app, /^Sort/));
      await app.tap(btn(app, options[i]));
      await expect(btn(app, labels[i])).toBeVisible();
    }
    await app.tap(btn(app, /^Sort/));
    const current = await box(btn(app, 'Price: high to low'));
    const tick = await pixels(app, { x: Math.round(current.x + current.width - 40), y: Math.round(current.y + 8), width: 36, height: Math.round(current.height - 16) });
    expect(tick.filter((p) => near(p, '#2E6FA6', 40)).length).toBeGreaterThan(10);
    note('As expected on both phones. The wording differs from the Filters sheet ("Nearest first" / "Highest rated" here, "Distance: nearest first" / "Rating: high to low" there); needs a decision against Figma 6-2.');
  });

  test('HD080 sort orders', async ({ app }) => {
    const b = await home(app); await chips(app);
    for (const [option, key] of [['Price: low to high', 'price_asc'], ['Highest rated', 'rating'], ['Nearest first', 'distance']]) {
      await app.tap(btn(app, /^Sort/));
      await app.tap(btn(app, option));
      await expect.poll(() => salonsCall(b)?.query.sort).toBe(key);
      const [first, second] = b.query({ gender: 'male', sort: key }).slice(0, 2).map((s) => s.salonName);
      const y1 = (await scrollTo(app, card(app, first))).y;
      const y2 = (await box(card(app, second)).catch(async () => scrollTo(app, card(app, second)))).y;
      expect(y1).toBeLessThan(y2);
      await scrollTo(app, btn(app, /^Sort/)).catch(async () => { for (let i = 0; i < 4; i++) await drag(app, { x: 200, y: 300 }, { x: 200, y: 700 }, 6); await scrollTo(app, btn(app, /^Sort/)); });
    }
    note('The app sent sort=price_asc / rating / distance and showed salons in the order the server returned. The ordering itself is the backend\'s job (checked here against the fake backend).');
  });

  test('HD081 filter results match the filter', async ({ app }) => {
    const b = await home(app); await chips(app);
    await app.tap(btn(app, 'Rating 4.0+'));
    await expect.poll(() => salonsCall(b)?.query.minRating).toBe('4.0');
    await expect(heading(app)).toHaveText(`${b.query({ gender: 'male', minRating: '4.0' }).length} salons around you`);
    await app.tap(btn(app, 'Rating 4.0+'));
    await openFilters(app);
    await pane(app, 'Offers'); await app.tap(app.shows('Only salons with offers').first());
    await app.tap(showButton(app));
    await expect.poll(() => salonsCall(b)?.query.hasOffers).toBe('true');
    await expect(heading(app)).toHaveText(`${b.query({ gender: 'male', hasOffers: 'true' }).length} salons around you`);
    await openFilters(app);
    await app.tap(btn(app, 'Clear all'));
    await pane(app, 'Gender'); await app.tap(btn(app, 'Female'));
    await app.tap(showButton(app));
    await expect.poll(() => salonsCall(b)?.query.gender).toBe('female');
    note('The app sent minRating=4.0, hasOffers=true and gender=female and showed exactly what the server returned. Which salons match is the backend\'s job (checked against the fake backend).');
  });

  test('HD082 Distance filter limits results', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Distance'); await app.tap(btn(app, 'Within 2 km'));
    const n = b.query({ gender: 'male', maxDistance: '2' }).length;
    await expect(showButton(app)).toHaveText(`Show ${n} salons`);
    await app.tap(showButton(app));
    await expect.poll(() => salonsCall(b)?.query.maxDistance).toBe('2.0');
    await expect(heading(app)).toHaveText(`${n} salons around you`);
    note('App side works: it sends maxDistance=2.0 and shows what comes back. Not tested: whether the real backend applies maxDistance (filter_state.dart says it is ignored for now), so check on UAT.');
  });

  test('HD083 Filters gender overrides the Male/Female tabs', async ({ app }) => {
    const b = await home(app); await chips(app); await openFilters(app);
    await pane(app, 'Gender'); await app.tap(btn(app, 'Female'));
    await app.tap(showButton(app));
    await expect.poll(() => salonsCall(b)?.query.gender).toBe('female');
    await expect(heading(app)).toHaveText(`${b.query({ gender: 'female' }).length} salons around you`);
    note('The app sends one gender=female (the Filters choice replaces the header tab in the request), so women\'s salons are listed while the header still says Male.');
  });

  test('HD084 empty message when filters remove every salon', async ({ app }) => {
    await home(app, signedIn(), (be) => { be.salons = [PLAIN, BARE]; });
    await chips(app);
    await app.tap(btn(app, 'Rating 4.0+'));
    await scrollTo(app, app.text('No salons match these filters'));
    await expect(btn(app, 'Rating 4.0+')).toBeVisible();
    await expect(app.text('No salons found nearby')).toHaveCount(0);
  });

  test('HD085 filters survive tab switches and gender changes, reset on restart', async ({ app }) => {
    const b = await home(app); await chips(app);
    await app.tap(btn(app, 'Rating 4.0+'));
    await expect.poll(() => salonsCall(b)?.query.minRating).toBe('4.0');
    await goTab(app, 'Favorites'); await goTab(app, 'Home');
    expect(await looksSelected(app, btn(app, 'Rating 4.0+'))).toBe(true);
    for (let i = 0; i < 4; i++) await drag(app, { x: 200, y: 250 }, { x: 200, y: 750 }, 6);
    await app.tap(btn(app, /^Female/));
    await expect.poll(() => salonsCall(b)?.query.gender).toBe('female');
    expect(salonsCall(b)!.query.minRating).toBe('4.0');
    await reopenHome(app); await waitForList(app);
    expect(salonsCall(b)!.query.minRating).toBeUndefined();
    await chips(app);
    await expect(btn(app, 'Sort')).toBeVisible();
    await expect(btn(app, 'Filters')).toBeVisible();
  });

  test('HD086 sheet on a small phone with large text', async ({ app }) => {
    await app.page.setViewportSize({ width: 360, height: 640 });
    const be = new FakeBackend(app); await be.install();
    await app.launch(signedIn());
    await openIn(app, '/home', { textScale: 1.6 });
    await waitForList(app);
    await scrollTo(app, btn(app, /^Filters/));
    await openFilters(app);
    for (const r of ['Sort by', 'Gender', 'Rating', 'Distance', 'Price', 'Offers']) await app.tap(btn(app, r));
    const show = await box(showButton(app));
    expect(show.y + show.height).toBeLessThanOrEqual(640);
    expect(await errorsNow(app)).toEqual([]);
    note('As expected on both phones at 360×640 with 1.6× text.');
  });
});

// =====================================================================
test.describe('Category Page', () => {
  async function category(app: LaunchApp, name = 'Haircut', setup?: (b: FakeBackend) => void) {
    const b = await home(app, signedIn(), setup);
    await app.tap(btn(app, name).first());
    await expect(app.textContaining('Anna Nagar').first()).toBeVisible();
    await app.page.waitForTimeout(600);
    return b;
  }

  test('HD087 app bar and page layout', async ({ app }) => {
    const b = await category(app);
    const total = b.query({ category: '1' }).length;
    await expect(app.text(`${total} salons · Anna Nagar`)).toBeVisible();
    for (const c of [/^Filters/, /^Sort/, 'Nearest', 'Rating 4.0+']) await expect(btn(app, c)).toBeVisible();
    await expect(heading(app)).toHaveCount(0);
    await expect(btn(app, 'Bookings')).toHaveCount(0);
    const icons = (await semanticsDump(app)).filter((n) => n.role === 'button' && !n.text && n.y < 140);
    expect(icons.length).toBeGreaterThanOrEqual(2);
    const sub = await box(app.text(`${total} salons · Anna Nagar`));
    note(`As expected on both phones. Observation: the title block renders small and centred (subtitle line ${Math.round(sub.height)} px high); compare with Figma 5-2.`);
  });

  test('HD088 subtitle wording', async ({ app }) => {
    const b = await category(app, 'Waxing');
    await expect(app.text('1 salon · Anna Nagar')).toBeVisible();
    b.delay['/v2/get-all-stores'] = 3000;
    await app.tap(btn(app, 'Haircut').first());
    await expect(app.text('Anna Nagar').or(app.text('1 salon · Anna Nagar'))).toBeVisible();
    await expect(app.text(`${b.query({ category: '1' }).length} salons · Anna Nagar`)).toBeVisible({ timeout: 10_000 });
    note('"1 salon · Anna Nagar" for Waxing; Haircut shows its count once loaded. While a new category loads, the previous count stays until the new one arrives.');
  });

  test('HD089 category row highlights the chosen category and stays pinned', async ({ app }) => {
    await category(app);
    const all = await box(btn(app, 'All'));
    const hair = await box(btn(app, 'Haircut').first());
    expect(all.x).toBeLessThan(hair.x);
    const underline = (b: Box) => share(app, { x: b.x + 10, y: b.y + b.height - 6, width: b.width - 20, height: 4 }, (p) => near(p, '#262A30', 40));
    expect(await underline(hair)).toBeGreaterThan(0.3);
    expect(await underline(all)).toBeLessThan(0.05);
    await scrollDown(app, 0.5);
    await app.page.waitForTimeout(300);
    expect(Math.abs((await box(btn(app, 'All'))).y - all.y)).toBeLessThan(2);
  });

  test('HD090 switching category from the row', async ({ app }) => {
    const b = await category(app);
    await app.tap(btn(app, 'Rating 4.0+'));
    await expect.poll(() => salonsCall(b)?.query.minRating).toBe('4.0');
    await app.tap(btn(app, 'Facial'));
    await expect.poll(() => salonsCall(b)?.query.category).toBe('2');
    expect(salonsCall(b)!.query.minRating).toBe('4.0');
    await expect(app.textContaining('offers on Facial today')).toBeVisible();
    expect(await looksSelected(app, btn(app, 'Rating 4.0+'))).toBe(true);
  });

  test('HD091 "All" shows salons from every category', async ({ app }) => {
    const b = await category(app);
    await app.tap(btn(app, 'All'));
    await expect.poll(() => salonsCall(b)?.query.category).toBe('all');
    await expect(app.text(`${b.salons.length} salons · Anna Nagar`)).toBeVisible();
    await expect(card(app, 'Glam Studio')).toBeVisible();
    note('The app sends category=all, which the fake backend treats as every category. Check on UAT whether the real backend supports "all".');
  });

  test('HD092 offers strip text', async ({ app }) => {
    const b = await category(app);
    const n = b.query({ category: '1', hasOffers: 'true' }).length;
    await expect(app.textContaining(`${n} salons have offers on Haircut today`).or(app.shows(`${n} salons`).first())).toBeVisible();
    await expect(app.textContaining('have offers on Haircut today')).toBeVisible();
    await app.tap(btn(app, 'Waxing'));
    await expect(app.textContaining('has offers on Waxing today')).toBeVisible();
    await app.tap(btn(app, 'Pedicure'));
    await expect(app.text('No salons offer Pedicure nearby')).toBeVisible();
    await expect(app.textContaining('offers on Pedicure')).toHaveCount(0);
  });

  test('HD093 tapping the offers strip toggles the offers filter', async ({ app }) => {
    const b = await category(app);
    const strip = app.textContaining('have offers on Haircut today').first();
    await app.tap(strip);
    await expect.poll(() => salonsCall(b)?.query.hasOffers).toBe('true');
    await expect(btn(app, /^Filters\s*1$/)).toBeVisible();
    await expect(strip).toBeVisible();
    await app.tap(strip);
    await expect.poll(() => salonsCall(b)?.query.hasOffers).toBeUndefined();
    await expect(btn(app, 'Filters')).toBeVisible();
  });

  test('HD094 full CategorySalonRow', async ({ app }) => {
    await category(app);
    const label = await labelOf(card(app, 'Glam Studio'));
    for (const part of ['20% OFF', 'Glam Studio', '4.7', '2100 reviews · 1.2 km', 'Anna Nagar', 'Haircut from ₹99', '₹149']) expect(label).toContain(part);
    await expect(btn(app, 'Book').first()).toBeVisible();
    note('As expected on both phones. Note: rows say "2100 reviews" (not shortened) while Home and Favorites say "2.1k ratings"; needs a decision against Figma 5-2.');
  });

  test('HD095 price line picks the cheapest matching service', async ({ app }) => {
    await category(app);
    await scrollTo(app, card(app, 'Lotus Salon'));
    const label = await labelOf(card(app, 'Lotus Salon'));
    expect(label).toContain('Kids Haircut from ₹99');
    expect(label).toContain('₹149');
    expect(label).not.toContain("Men's Haircut");
  });

  test('HD096 row without reviews, offer or matching price', async ({ app }) => {
    await category(app);
    const row = await scrollTo(app, card(app, 'Plain Cuts'));
    const label = await labelOf(card(app, 'Plain Cuts'));
    expect(label).not.toMatch(/reviews|OFF/);
    expect(label).toContain('Beard Trim from ₹149');
    const books = await app.page.getByRole('button', { name: 'Book', exact: true }).all();
    let found = false;
    for (const bk of books) { const bb = await bk.boundingBox(); if (bb && bb.y > row.y && bb.y < row.y + row.height + 10) found = true; }
    expect(found).toBe(true);
    note('As expected on both phones: no rating, reviews or offer badge; the headline service price shows; Book is present. A salon with no price at all is covered by the widget tests.');
  });

  test('HD097 Book and row tap open Salon details', async ({ app }) => {
    await category(app);
    await app.tap(btn(app, 'Book').first());
    await expect(app.text('E2E stub salon details: Glam Studio')).toBeVisible();
    await pressBack(app);
    const row = await box(card(app, 'Glam Studio'));
    await app.page.mouse.click(row.x + row.width * 0.5, row.y + 20);
    await expect(app.text('E2E stub salon details: Glam Studio')).toBeVisible();
  });

  test('HD098 Filters on the Category page count only this category', async ({ app }) => {
    const b = await category(app);
    const total = b.query({ category: '1' }).length;
    await openFilters(app);
    await expect(showButton(app)).toHaveText(`Show ${total} salons`);
    await pane(app, 'Rating'); await app.tap(btn(app, '4.0+').first());
    const n = b.query({ category: '1', minRating: '4.0' }).length;
    await expect(showButton(app)).toHaveText(`Show ${n} salons`);
    await app.tap(showButton(app));
    await expect(app.text(`${n} salons · Anna Nagar`)).toBeVisible();
  });

  test('HD099 empty messages', async ({ app }) => {
    await category(app, 'Pedicure');
    await expect(app.text('No salons offer Pedicure nearby')).toBeVisible();
    await app.tap(btn(app, 'Waxing'));
    await expect(app.text('1 salon · Anna Nagar')).toBeVisible();
    await app.tap(app.textContaining('has offers on Waxing today'));
    await expect(btn(app, /^Filters\s*1$/)).toBeVisible();
    await openFilters(app);
    await pane(app, 'Rating'); await app.tap(btn(app, '4.5+'));
    await expect(showButton(app)).toHaveText('Show 1 salon');
    await tapCloseX(app, 80);
    note('"No salons offer Pedicure nearby" shows for an empty category. The filtered-empty message cannot be reached on the Category page: "Show 0 salons" is disabled, and every quick chip still matched a salon. The same message is covered on Home by HD084.');
  });

  test('HD100 error state and Retry', async ({ app }) => {
    const b = await home(app);
    b.fail['/v2/get-all-stores'] = 'error';
    await app.tap(btn(app, 'Haircut').first());
    await expect(btn(app, 'Retry')).toBeVisible({ timeout: 10_000 });
    const err = (await semanticsDump(app)).find((n) => /error|fail/i.test(n.own) && n.role !== 'button');
    delete b.fail['/v2/get-all-stores'];
    await app.tap(btn(app, 'Retry'));
    await expect(card(app, 'Glam Studio')).toBeVisible();
    note(`Error shown as "${err?.own ?? '(message)'}" with Retry; Retry loaded the salons. Lost connection was simulated as a server error.`);
  });

  test('HD101 more rows load at the end of the list', async ({ app }) => {
    const b = await category(app);
    const list = b.query({ category: '1' });
    await scrollTo(app, card(app, list.at(-1)!.salonName), 60);
    const pages = b.callsTo('/v2/get-all-stores').filter((c) => c.query.category === '1' && c.query.limit === '10');
    expect(pages.length).toBeGreaterThanOrEqual(3);
    note(`As expected on both phones: ${list.length} salons loaded 10 at a time, down to "${list.at(-1)!.salonName}".`);
  });

  test('HD102 search and Back', async ({ app }) => {
    const b = await home(app);
    const homeCalls = () => b.callsTo('/v2/get-all-stores').filter((c) => !c.query.category && c.query.limit === '10').length;
    const before = homeCalls();
    const hb = await box(app.text(HOME_HEADING));
    await app.tap(btn(app, 'Haircut').first());
    await expect(app.textContaining('salons · Anna Nagar')).toBeVisible();
    const { width } = app.page.viewportSize()!;
    const search = (await semanticsDump(app)).filter((n) => n.role === 'button' && !n.text && n.x > width - 70 && n.y < 140)[0];
    await tapBox(app, search);
    await expect(app.text('E2E stub salon search')).toBeVisible();
    await pressBack(app);
    await app.tap(btn(app, 'Rating 4.0+'));
    await tapAppBarBack(app);
    await expect(app.text(HOME_HEADING)).toBeVisible();
    expect(Math.abs((await box(app.text(HOME_HEADING))).y - hb.y)).toBeLessThan(4);
    expect(homeCalls()).toBe(before);
    expect(await looksSelected(app, btn(app, 'Nearest')).catch(() => true)).toBe(true);
  });

  test('HD103 Category page uses the Home location', async ({ app }) => {
    await app.respondPlaces('nearbysearch', NEARBY_LOCALITIES);
    const b = await home(app, { ...signedIn(), savedAddresses: [T_NAGAR_ADDRESS] });
    await pickSavedAddressFromHeader(app);
    await expect(btn(app, /^T\. Nagar\s+Chennai$/)).toBeVisible({ timeout: 10_000 });
    await app.tap(btn(app, 'Haircut').first());
    await expect(app.textContaining('salons · T. Nagar')).toBeVisible();
    expect(salonsCall(b)!.query.lat).toBe(String(T_NAGAR.lat));
  });
});

// =====================================================================
test.describe('Favorites', () => {
  async function favorites(app: LaunchApp, setup?: (b: FakeBackend) => void) {
    const b = await home(app, signedIn(), setup);
    await goTab(app, 'Favorites');
    return b;
  }
  const saved = (app: LaunchApp) => app.page.getByText(/^\d+ saved$/);

  /** Heart on a favourites card: right end of the name row. */
  async function favHeart(app: LaunchApp, name: string) {
    const c = await box(card(app, name));
    const { width } = app.page.viewportSize()!;
    const all = await semanticsDump(app);
    const h = all.find((n) => n.role === 'button' && !n.text && n.x > width - 90 && n.y >= c.y - 4 && n.y < c.y + 60);
    if (!h) throw new Error(`no heart for ${name}`);
    return h;
  }

  test('HD104 a guest sees the login-required screen', async ({ app }) => {
    await home(app, guest());
    await goTab(app, 'Favorites');
    await expect(app.text('Login to View Favorites')).toBeVisible();
    await expect(app.text('Please login to save and view your favorite salons.')).toBeVisible();
    await expect(btn(app, 'Login to Continue')).toBeVisible();
    await expect(app.textContaining('guest')).toHaveCount(0);
  });

  test('HD105 logging in from Favorites loads the list', async ({ app }) => {
    await app.respond('/user/auth/sendOTP', { status: 200, data: 'OTP sent to your phone' });
    await app.respond('/user/auth/verifyOTP', { status: 200, message: 'OTP Verified', data: { token: 'e2e-token', name: 'Priya Raman', gender: 'female', is_details_found: true } });
    await home(app, guest());
    await goTab(app, 'Favorites');
    await app.tap(btn(app, 'Login to Continue'));
    await expect(app.text('Welcome Back!')).toBeVisible();
    await app.typeInto(app.page.getByRole('textbox').first(), '9876543210');
    await app.tap(btn(app, 'Login'));
    await expect(app.textContaining('Enter the 4-digit code')).toBeVisible();
    await app.typeInto(app.page.getByRole('textbox').first(), '1234');
    if (await btn(app, 'Verify OTP').count()) await app.tap(btn(app, 'Verify OTP')).catch(() => {});
    await expect(app.text('3 saved')).toBeVisible({ timeout: 15_000 });
    await expect(card(app, 'Glam Studio')).toBeVisible();
  });

  test('HD106 header', async ({ app }) => {
    await favorites(app);
    await expect(app.text('Favorites').first()).toBeVisible();
    await expect(app.text('3 saved')).toBeVisible();
    await expect(app.text('Salons · 3')).toBeVisible();
    await expect(app.textContaining('Services')).toHaveCount(0);
  });

  test('HD107 full favourite card', async ({ app }) => {
    await favorites(app);
    const label = await labelOf(card(app, 'Glam Studio'));
    for (const part of ['Glam Studio', '4.7', '2.1k ratings', 'Haircut · Facial · Spa · 1.2 km', 'Anna Nagar', '20% OFF']) expect(label).toContain(part);
    const c = await box(card(app, 'Glam Studio'));
    const px = await pixels(app, { x: Math.round(c.x), y: Math.round(c.y + c.height - 34), width: Math.round(c.width), height: 30 });
    expect(px.filter((p) => near(p, '#2E6FA6', 40)).length, 'blue area text').toBeGreaterThan(20);
    expect(px.filter((p) => near(p, '#3B956B', 40)).length, 'green offer text').toBeGreaterThan(20);
    expect(await share(app, await favHeart(app, 'Glam Studio'), (p) => near(p, '#E8F3FC', 10))).toBeGreaterThan(0.2);
  });

  test('HD108 favourite card with missing data', async ({ app }) => {
    await favorites(app);
    const label = await labelOf(card(app, 'Bare Basics'));
    expect(label).not.toMatch(/ratings|OFF/);
    expect(label).toContain('Hair · Skin · 1.2 km');
    expect(label).toContain('Shenoy Nagar');
  });

  test('HD109 removing a favourite animates out and updates the count', async ({ app }) => {
    const b = await favorites(app);
    const bare0 = await box(card(app, 'Bare Basics'));
    await tapBox(app, await favHeart(app, 'Glam Studio'));
    await expect(app.textContaining('Removed Glam Studio')).toBeVisible();
    await expect(btn(app, 'Undo')).toBeVisible();
    await expect(app.text('2 saved')).toBeVisible();
    await expect(app.text('Salons · 2')).toBeVisible();
    await expect(card(app, 'Glam Studio')).toHaveCount(0);
    await expect.poll(async () => (await box(card(app, 'Bare Basics'))).y).toBeLessThan(bare0.y - 50);
    await expect.poll(() => b.favorites.has(GLAM.id)).toBe(false);
  });

  test('HD110 Undo brings the favourite back', async ({ app }) => {
    const b = await favorites(app);
    await tapBox(app, await favHeart(app, 'Glam Studio'));
    await app.tap(btn(app, 'Undo'));
    await expect(card(app, 'Glam Studio')).toBeVisible();
    await expect(app.text('3 saved')).toBeVisible();
    await pullToRefresh(app);
    await app.page.waitForTimeout(1000);
    await expect(card(app, 'Glam Studio')).toBeVisible();
    expect(b.favorites.has(GLAM.id)).toBe(true);
    await goTab(app, 'Home');
    await scrollTo(app, card(app, 'Glam Studio'));
    expect(await heartIsRed(app, 'Glam Studio')).toBe(true);
  });

  test('HD111 a removal without Undo is saved', async ({ app }) => {
    const b = await favorites(app);
    await tapBox(app, await favHeart(app, 'Glam Studio'));
    await app.page.waitForTimeout(4800);
    await pullToRefresh(app);
    await app.page.waitForTimeout(1000);
    await expect(card(app, 'Glam Studio')).toHaveCount(0);
    expect(b.favorites.has(GLAM.id)).toBe(false);
    await goTab(app, 'Home');
    await scrollTo(app, card(app, 'Glam Studio'));
    expect(await heartIsRed(app, 'Glam Studio')).toBe(false);
  });

  test('HD112 removing two favourites quickly', async ({ app }) => {
    const b = await favorites(app);
    await tapBox(app, await favHeart(app, 'Glam Studio'));
    await tapBox(app, await favHeart(app, 'Bare Basics'));
    await expect(app.textContaining('Removed Bare Basics')).toBeVisible();
    await app.tap(btn(app, 'Undo'));
    await expect(card(app, 'Bare Basics')).toBeVisible();
    await app.page.waitForTimeout(1500);
    await expect(card(app, 'Glam Studio')).toHaveCount(0);
    expect(b.favorites.has(BARE.id)).toBe(true);
    expect(b.favorites.has(GLAM.id)).toBe(false);
  });

  test('HD113 a failed removal puts the card back and tells the user', async ({ app }) => {
    const b = await favorites(app);
    await app.page.context().setOffline(true);
    await tapBox(app, await favHeart(app, 'Glam Studio'));
    await app.page.waitForTimeout(2500);
    const toast = (await app.textContaining('Failed to update favorite').count()) > 0;
    const back = (await card(app, 'Glam Studio').count()) > 0;
    const header = await saved(app).textContent().catch(() => '?');
    note(`Offline removal: error toast ${toast ? 'shown' : 'not shown'}; the card ${back ? 'came back' : 'stayed hidden'} and the header said "${header}", although Glam Studio is still a favourite on the server (${b.favorites.has(GLAM.id)}).`);
    expect(toast, 'error toast').toBe(true);
    expect(back, 'card restored after the failure').toBe(true);
  });

  test('HD114 empty state and Explore salons', async ({ app }) => {
    await favorites(app, (be) => { be.favorites.clear(); });
    await expect(app.text('No favorites yet')).toBeVisible();
    await expect(app.text('Tap the heart on a salon to save it here')).toBeVisible();
    await expect(app.text('0 saved')).toBeVisible();
    await app.tap(btn(app, 'Explore salons'));
    await expect(app.text(HOME_HEADING)).toBeVisible();
  });

  test('HD115 load error and Retry', async ({ app }) => {
    const b = await favorites(app, (be) => { be.fail['/v2/favourites:GET'] = 'error'; });
    await expect(btn(app, 'Retry')).toBeVisible();
    delete b.fail['/v2/favourites:GET'];
    await app.tap(btn(app, 'Retry'));
    await expect(app.text('3 saved')).toBeVisible();
    note('Error icon, message and Retry shown (server error simulated); Retry loaded the list.');
  });

  test('HD116 loading placeholders', async ({ app }) => {
    await favorites(app, (be) => { be.delay['/v2/favourites'] = 3000; });
    await expect(saved(app)).toHaveCount(0);
    await expect(card(app, 'Glam Studio')).toHaveCount(0);
    const { width } = app.page.viewportSize()!;
    const px = await pixels(app, { x: 20, y: 200, width: Math.round(width - 40), height: 120 });
    expect(px.filter((p) => !near(p, '#F3F4F6', 3)).length / px.length).toBeGreaterThan(0.2);
    await expect(app.text('3 saved')).toBeVisible({ timeout: 10_000 });
  });

  test('HD117 pull to refresh picks up changes made elsewhere', async ({ app }) => {
    const b = await home(app);
    await goTab(app, 'Favorites');
    await expect(app.text('3 saved')).toBeVisible();
    await goTab(app, 'Home');
    await scrollTo(app, card(app, 'Lotus Salon'));
    await tapBox(app, await heartOf(app, 'Lotus Salon'));
    await expect.poll(() => b.favorites.has(LOTUS.id)).toBe(true);
    await goTab(app, 'Favorites');
    if (!(await card(app, 'Lotus Salon').count())) await pullToRefresh(app);
    await expect(card(app, 'Lotus Salon')).toBeVisible();
    await expect(app.text('4 saved')).toBeVisible();
  });

  test('HD118 tapping a card opens Salon details', async ({ app }) => {
    await favorites(app);
    const c = await box(card(app, 'Urban Edge'));
    await app.page.mouse.click(c.x + 60, c.y + 40);
    await expect(app.text('E2E stub salon details: Urban Edge')).toBeVisible();
    await pressBack(app);
    await expect(app.text('3 saved')).toBeVisible();
  });
});

// =====================================================================
test.describe('Themes & Devices', () => {
  async function darkHome(app: LaunchApp) {
    const be = new FakeBackend(app); await be.install();
    await app.launch(signedIn());
    await openIn(app, '/home', { theme: 'dark' });
    await waitForList(app);
    return be;
  }
  const textBox = async (l: Locator): Promise<Box> => { const b = await box(l); return { x: Math.round(b.x), y: Math.round(b.y), width: Math.round(Math.min(b.width, 240)), height: Math.round(b.height) }; };

  test('HD119 Home is readable in dark mode', async ({ app }) => {
    await darkHome(app);
    const checks: [string, Locator][] = [
      [HOME_HEADING, app.text(HOME_HEADING)],
      ['Popular services nearby', app.text('Popular services nearby')],
      ['N salons around you', heading(app)],
      ['category label "Haircut"', btn(app, 'Haircut').first()],
    ];
    const results: [string, number][] = [];
    for (const [name, l] of checks) {
      await scrollTo(app, l);
      let b = await textBox(l);
      if (name.startsWith('category')) b = { ...b, y: b.y + b.height - 22, height: 20 };
      results.push([name, await contrastIn(app, b)]);
    }
    note(`Dark-mode contrast: ${results.map(([n, c]) => `${n} ${c.toFixed(1)}:1`).join('; ')}. WCAG asks for 4.5:1 (3:1 for large headings).`);
    expect(results.filter(([, c]) => c < 3).map(([n]) => n), 'unreadable text in dark mode').toEqual([]);
  });

  test('HD120 bottom bar in dark mode', async ({ app }) => {
    await darkHome(app);
    const tab = await box(btn(app, 'Home'));
    const bg = (await pixels(app, { x: Math.round(tab.x + 2), y: Math.round(tab.y + 50), width: 4, height: 4 }))[0];
    expect(bg[0] + bg[1] + bg[2]).toBeLessThan(150);
    expect(await share(app, { x: tab.x + tab.width / 2 - 20, y: tab.y, width: 40, height: 3 }, (p) => p[0] > 200 && p[1] > 200 && p[2] > 200)).toBeGreaterThan(0.5);
    expect(await contrastIn(app, { x: Math.round(tab.x + 20), y: Math.round(tab.y + 40), width: Math.round(tab.width - 40), height: 18 })).toBeGreaterThan(4.5);
  });

  test('HD121 Filters / Sort, Category and Favorites in dark mode', async ({ app }) => {
    await darkHome(app);
    await scrollTo(app, btn(app, /^Filters/));
    await openFilters(app);
    const title = await textBox(app.text('Filters and sorting'));
    const sheetBg = (await pixels(app, { x: title.x + title.width + 10, y: title.y + 4, width: 4, height: 4 }))[0];
    const filtersC = await contrastIn(app, title);
    await tapCloseX(app, 80);
    await openIn(app, '/favorites', { theme: 'dark' });
    await expect(app.text('3 saved')).toBeVisible();
    const fav = await box(card(app, 'Glam Studio'));
    const cardBg = (await pixels(app, { x: Math.round(fav.x + fav.width - 30), y: Math.round(fav.y + 60), width: 4, height: 4 }))[0];
    const savedC = await contrastIn(app, await textBox(app.text('3 saved')));
    note(`Dark mode: Filters sheet background rgb(${sheetBg.join(',')}), title contrast ${filtersC.toFixed(1)}:1; Favorites cards rgb(${cardBg.join(',')}); "3 saved" contrast ${savedC.toFixed(1)}:1. Sheets and cards stay white (fixed light colours). Text on them is readable, but they do not switch to dark.`);
    expect(filtersC).toBeGreaterThan(4.5);
    expect(savedC, '"N saved" contrast').toBeGreaterThan(3);
  });

  test('HD122 largest system font size', async ({ app }) => {
    const be = new FakeBackend(app); await be.install();
    await app.launch(signedIn());
    await openIn(app, '/home', { textScale: 2 });
    await waitForList(app);
    for (let i = 0; i < 8; i++) await scrollDown(app, 0.6);
    const homeErrors = await errorsNow(app);
    await openIn(app, '/favorites', { textScale: 2 });
    await expect(app.text('3 saved')).toBeVisible();
    const favErrors = await errorsNow(app);
    const all = [...homeErrors, ...favErrors];
    note(all.length ? `Layout errors at 2× text: ${all.map((e) => e.split('\n')[0]).join(' | ')}` : 'No overflow at 2× text on Home and Favorites.');
    expect(all).toEqual([]);
  });

  test('HD123 small screen', async ({ app }) => {
    await app.page.setViewportSize({ width: 360, height: 640 });
    await home(app);
    const tiles = await Promise.all(['Haircut', 'Facial', 'Spa', 'Waxing'].map((n) => scrollTo(app, btn(app, n).first())));
    for (const t of tiles) { expect(Math.abs(t.y - tiles[0].y)).toBeLessThan(2); expect(t.x + t.width).toBeLessThanOrEqual(361); }
    for (const t of ['Home', 'Bookings', 'Favorites', 'Profile']) { const b = await box(btn(app, t)); expect(b.y + b.height).toBeLessThanOrEqual(640); }
    await scrollTo(app, btn(app, /^Filters/));
    await openFilters(app);
    const show = await box(showButton(app));
    expect(show.y + show.height).toBeLessThanOrEqual(640);
    expect(await errorsNow(app)).toEqual([]);
    note('As expected on both phones at 360×640.');
  });

  test('HD124 spacing and sizes match Figma', async ({ app }) => {
    await home(app);
    const { width, height } = app.page.viewportSize()!;
    const sw = width / 390; const sh = height / 844;
    const search = await box(btn(app, 'Search "hair spa"'));
    const tile = await box(btn(app, 'Haircut').first());
    const tab = await box(btn(app, 'Home'));
    const ind = await pixels(app, { x: Math.round(tab.x), y: Math.round(tab.y), width: Math.round(tab.width), height: 2 });
    const indicatorWidth = ind.filter((p) => near(p, '#262A30', 30)).length / 2;
    const chip = await scrollTo(app, btn(app, 'Rating 4.0+'));
    const measured: Record<string, number> = {
      'search box height (50)': search.height / sh,
      'category tile width (80)': tile.width / sw,
      'chip height (34)': chip.height / sh,
      'bottom bar height (62)': tab.height,
      'nav indicator width (46)': indicatorWidth,
    };
    note(`Measured in Figma dp: ${Object.entries(measured).map(([k, v]) => `${k} → ${v.toFixed(1)}`).join('; ')}. Colours and corner radii were only checked by eye in the screenshots.`);
    for (const [k, v] of Object.entries(measured)) expect(Math.abs(v - Number(k.match(/\((\d+)\)/)![1])), k).toBeLessThan(2.5);
  });

  test('HD125 main flows on Android and iOS', async ({ app }) => {
    await home(app);
    expect((await app.platform()).toLowerCase()).toBe(app.device.os === 'ios' ? 'ios' : 'android');
    await app.tap(btn(app, 'Haircut').first());
    await expect(app.textContaining('salons · Anna Nagar')).toBeVisible();
    await tapAppBarBack(app);
    await goTab(app, 'Favorites');
    await expect(app.text('3 saved')).toBeVisible();
    note('Same behaviour on Android (Pixel 7, Chromium) and iOS (iPhone 15, WebKit). iOS swipe-back gestures cannot be performed in a browser.');
  });
});
