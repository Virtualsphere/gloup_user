import { mkdir, readFile, rename, writeFile } from 'node:fs/promises';
import { createHash, randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { test as base, expect, type Browser, type BrowserContext, type Locator, type Page, type TestInfo } from '@playwright/test';
import { DEVICES, ORIGIN, contextOptions, type Device, type Insets } from './devices.ts';
import { SCREENS, type Screen } from './screens.ts';

const LAUNCH_VIEWS: readonly string[] = Object.values(SCREENS).map((screen) => screen.view);
const FONT_CACHE = join(import.meta.dirname, '../.font-cache');

export interface Mode {
  theme?: 'light' | 'dark';
  orientation?: 'portrait' | 'landscape';
  textScale?: number;
}

/** What the app has stored on the device from earlier sessions. */
export interface Stored {
  firstOpenDone?: boolean;
  loggedIn?: boolean;
  area?: string;
  /** Saved addresses, in the app's own JSON shape (SavedAddress.toJson). */
  savedAddresses?: readonly SavedAddressJson[];
  /** Any other SharedPreferences key, without the "flutter." prefix. */
  prefs?: Record<string, unknown>;
  /** GPS, permission and geocoder state; see DEFAULT_DEVICE. */
  device?: Partial<DeviceState>;
}

export interface SavedAddressJson {
  id: string;
  label: 'home' | 'work' | 'other';
  name?: string | null;
  flat: string;
  landmark?: string | null;
  street: string;
  area: string;
  city: string;
  region: string;
  latitude: number;
  longitude: number;
}

export interface LatLng {
  lat: number;
  lng: number;
}

/** A reverse-geocoding answer the fake device gives near `lat`/`lng`. */
export interface Place extends LatLng {
  name?: string;
  street?: string;
  thoroughfare?: string;
  subLocality?: string;
  locality?: string;
  administrativeArea?: string;
  postalCode?: string;
}

/** What the phone tells the app about location. Read by e2e/harness/fake_device.dart. */
export interface DeviceState {
  /** Device location services (GPS) switched on. */
  gps: boolean;
  /** `denied` means not granted yet, so the app may still ask. */
  permission: 'granted' | 'denied' | 'blocked';
  /** How the user answers the OS permission dialog. */
  onRequest: 'grant' | 'deny' | 'block';
  /** The GPS fix; null never gets one (weak signal, times out). */
  position: LatLng | null;
  /** Reverse geocoding answers; the nearest one wins. */
  places: Place[];
  /** `fail` makes every address lookup time out. */
  lookup: 'ok' | 'fail';
}

export const DEFAULT_DEVICE: DeviceState = {
  gps: true,
  permission: 'denied',
  onRequest: 'grant',
  position: null,
  places: [],
  lookup: 'ok',
};

/** A request the app sent to the fake backend. */
export interface ApiCall {
  method: string;
  path: string;
  body: string;
}

/** How the fake backend answers the launch check. `hang` never responds. */
export type ServerState = 'ok' | 'error' | 'hang';

/** Something AppLaunchBloc did, in ms on the app's own clock. */
export interface LogEntry {
  what: string;
  ms: number;
}

interface HarnessGlobals {
  __gloup?: {
    platform: string;
    errors: { message: string; view: string }[];
    log: LogEntry[];
    calls: string[];
    ready: boolean;
  };
  __gloupShow(request: string): Promise<void>;
  __gloupDevice: DeviceState;
  __gloupPanMap(lat: number, lng: number): void;
}
declare const globalThis: HarnessGlobals & typeof global;

export class LaunchApp {
  server: ServerState = 'ok';
  /** When each launch check was sent, and how the server treated it. */
  readonly serverCalls: { at: number; state: ServerState }[] = [];
  /** Requests that tried to leave the test machine. All are blocked. */
  readonly blocked: string[] = [];
  /** Requests answered by a fake set up with respond(). */
  readonly apiCalls: ApiCall[] = [];
  private insets: Insets = [0, 0, 0, 0];

  constructor(
    readonly page: Page,
    readonly device: Device,
  ) {}

  /** Launches the app from scratch. */
  async launch(stored: Stored = {}) {
    // shared_preferences on web: JSON values under a "flutter." prefix. Seeded
    // once, so a reload sees what the app itself stored.
    const prefs: Record<string, unknown> = { ...stored.prefs };
    if (stored.firstOpenDone) prefs.first_open_completed = true;
    if (stored.loggedIn) prefs.is_logged_in = true;
    if (stored.area) prefs.user_area = stored.area;
    // SavedAddressStore keeps the list as one JSON string.
    if (stored.savedAddresses) prefs.saved_addresses_v1 = JSON.stringify(stored.savedAddresses);
    const device: DeviceState = { ...DEFAULT_DEVICE, ...stored.device };
    await this.page.addInitScript(
      ({ seed, device }) => {
        (window as unknown as HarnessGlobals).__gloupDevice = device;
        if (localStorage.getItem('e2e.seeded')) return;
        localStorage.setItem('e2e.seeded', '1');
        for (const [key, value] of Object.entries(seed)) {
          localStorage.setItem(`flutter.${key}`, JSON.stringify(value));
        }
      },
      { seed: prefs, device },
    );
    await this.page.goto(`${ORIGIN}/`);
    await this.waitUntilReady();
  }

  /** Opens a route as a user would see it: animations on, portrait, light.
   *  `extra` is passed to the route like GoRouter's `extra`. */
  async open(path: string, extra?: unknown) {
    const [w, h] = this.device.size;
    this.insets = this.device.portrait;
    await this.page.setViewportSize({ width: w, height: h });
    const request = JSON.stringify({ path, extra, theme: 'light', textScale: 1, insets: this.insets, freeze: false });
    await this.page.evaluate((r) => globalThis.__gloupShow(r), request);
  }

  /** Changes what the phone reports from now on, e.g. the user switched GPS off. */
  async setDevice(change: Partial<DeviceState>) {
    await this.page.evaluate((c) => Object.assign(globalThis.__gloupDevice, c), change);
  }

  /** What the app asked the phone to do, e.g. `openAppSettings`. */
  deviceCalls(): Promise<string[]> {
    return this.page.evaluate(() => [...globalThis.__gloup!.calls]);
  }

  /** Drags every open map so that `to` is under the pin. */
  async panMap(to: LatLng) {
    await this.page.evaluate(({ lat, lng }) => globalThis.__gloupPanMap(lat, lng), to);
  }

  /** Answers `path` on the app's backend with `body`, and records each call. */
  async respond(path: string, body: unknown | ((call: ApiCall) => unknown), { status = 200, delayMs = 0 } = {}) {
    await this.page.route(`${ORIGIN}${path}`, async (route) => {
      const request = route.request();
      const call = { method: request.method(), path, body: request.postData() ?? '' };
      this.apiCalls.push(call);
      if (delayMs) await new Promise((resolve) => setTimeout(resolve, delayMs));
      const json = typeof body === 'function' ? (body as (c: ApiCall) => unknown)(call) : body;
      await route.fulfill({ status, contentType: 'application/json', body: JSON.stringify(json) });
    });
  }

  /** Answers a Google Places endpoint (nearbysearch, autocomplete, details). */
  async respondPlaces(endpoint: 'nearbysearch' | 'autocomplete' | 'details', body: unknown) {
    await this.page.route(`https://maps.googleapis.com/maps/api/place/${endpoint}/json**`, (route) =>
      route.fulfill({
        contentType: 'application/json',
        headers: { 'access-control-allow-origin': '*' },
        body: JSON.stringify(body),
      }),
    );
  }

  callsTo(path: string): ApiCall[] {
    return this.apiCalls.filter((call) => call.path === path);
  }

  async reload() {
    await this.page.goto('about:blank');
    await this.page.goto(`${ORIGIN}/`);
    await this.waitUntilReady();
  }

  private async waitUntilReady() {
    await this.page.waitForFunction(() => globalThis.__gloup?.ready === true, null, { timeout: 45_000 });
  }

  /** Opens one preview screen in a mode, with animations held still. */
  async show(path: string, { theme = 'light', orientation = 'portrait', textScale = 1 }: Mode = {}) {
    const [w, h] = this.device.size;
    this.insets = this.device[orientation];
    await this.page.setViewportSize(
      orientation === 'portrait' ? { width: w, height: h } : { width: h, height: w },
    );
    const request = JSON.stringify({ path, theme, textScale, insets: this.insets, freeze: true });
    await this.page.evaluate((r) => globalThis.__gloupShow(r), request);
  }

  text(value: string): Locator {
    return this.page.getByText(value, { exact: true });
  }

  button(name: string): Locator {
    return this.page.getByRole('button', { name, exact: true });
  }

  /** Text containing `value`, for copy that is split across spans. */
  textContaining(value: string): Locator {
    return this.page.getByText(value);
  }

  /** `value` on screen, either as its own text or inside the label Flutter
   *  builds when it merges a row (title, subtitle, distance) into one node. */
  shows(value: string): Locator {
    return this.page
      .getByText(value, { exact: true })
      .or(this.page.locator(`[aria-label*=${JSON.stringify(value)}]`))
      .or(this.page.getByRole('button', { name: value }));
  }

  /** Taps the middle of what `locator` shows. Works for plain GestureDetector
   *  targets, which Flutter does not expose as buttons. */
  async tap(locator: Locator) {
    await expect(locator.first()).toBeVisible();
    const box = (await locator.first().boundingBox())!;
    await this.page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
  }

  /** Focuses a text field and types like a keyboard would. */
  async typeInto(field: Locator, text: string) {
    await this.tap(field);
    await this.typeWhenFocused(text);
  }

  /** Types once Flutter has put a real input element in focus. In WebKit it
   *  creates that element on focus, and keys sent before it exists are lost. */
  async typeWhenFocused(text: string) {
    await this.page.waitForFunction(() => {
      const el = document.activeElement;
      return !!el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA');
    });
    await this.page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    await this.page.keyboard.type(text);
  }

  textField(name: string): Locator {
    return this.page.getByRole('textbox', { name });
  }

  /** Errors Flutter reported on the current screen, layout overflows included. */
  flutterErrors(): Promise<string[]> {
    return this.page.evaluate(() => globalThis.__gloup!.errors.map(({ message }) => message));
  }

  /** Flutter's own idea of the platform it is running on. */
  platform(): Promise<string> {
    return this.page.evaluate(() => globalThis.__gloup!.platform);
  }

  stored(key: string): Promise<unknown> {
    return this.page.evaluate((k) => JSON.parse(localStorage.getItem(`flutter.${k}`) ?? 'null'), key);
  }

  log(): Promise<LogEntry[]> {
    return this.page.evaluate(() => [...globalThis.__gloup!.log]);
  }

  /** Seconds from the loading timer starting to `what` first happening. */
  async secondsUntil(what: string): Promise<number> {
    const log = await this.log();
    const firstTick = log.find((entry) => entry.what === 'tick 1');
    const entry = log.find((e) => e.what === what && firstTick && e.ms >= firstTick.ms);
    if (!firstTick || !entry) throw new Error(`"${what}" never happened: ${JSON.stringify(log)}`);
    return (entry.ms - firstTick.ms) / 1000 + 1;
  }

  /** Includes layout overflows, which the debug build reports. AppLaunchBloc
   *  starts every launch on the chair loader, so another view's errors can turn
   *  up here; they belong to that view's own test. */
  async expectNoFlutterErrors(screen: Screen) {
    const errors = await this.page.evaluate(() => [...globalThis.__gloup!.errors]);
    const own = errors
      .filter(({ view }) => view === screen.view || !LAUNCH_VIEWS.includes(view))
      .map(({ message, view }) => `${message} (${view || 'outside the launch views'})`);
    expect.soft(own, 'errors reported by Flutter').toEqual([]);
  }

  /** Fully on screen and clear of the notch, status bar, and nav bar. */
  async expectInSafeArea(label: string, locator: Locator) {
    const box = await this.boxOf(locator);
    expect.soft(box, `"${label}" is not on screen`).not.toBeNull();
    if (!box) return;
    const { width, height } = this.page.viewportSize()!;
    const [top, right, bottom, left] = this.insets;
    const past = {
      top: top - box.y,
      left: left - box.x,
      right: box.x + box.width - (width - right),
      bottom: box.y + box.height - (height - bottom),
    };
    const outside = Object.entries(past).filter(([, by]) => by > 1).map(([edge, by]) => `${edge} by ${Math.round(by)}`);
    expect.soft(outside, `"${label}" is outside the safe area`).toEqual([]);
  }

  async expectNoOverlap(items: readonly (readonly [label: string, locator: Locator])[]) {
    const boxes = [];
    for (const [label, locator] of items) {
      const box = await this.boxOf(locator);
      if (box) boxes.push({ label, ...box });
    }
    const clashes: string[] = [];
    for (const [i, a] of boxes.entries()) {
      for (const b of boxes.slice(i + 1)) {
        const dx = Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x);
        const dy = Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y);
        if (dx > 2 && dy > 2) clashes.push(`"${a.label}" overlaps "${b.label}" by ${Math.round(dx)}x${Math.round(dy)}`);
      }
    }
    expect.soft(clashes).toEqual([]);
  }

  /** Drags up until the element is fully in view. Flutter leaves off-screen
   *  content out of the DOM, so Playwright's own scrolling cannot find it. */
  async swipeTo(locator: Locator) {
    const { width, height } = this.page.viewportSize()!;
    const [, , bottom] = this.insets;
    for (let i = 0; i < 12; i++) {
      const box = await this.boxOf(locator);
      if (box && box.y + box.height <= height - bottom) return;
      await this.page.evaluate(
        async ({ x, from, to }) => {
          const view = document.querySelector('flutter-view')!;
          const send = (type: string, y: number) =>
            view.dispatchEvent(
              new PointerEvent(type, {
                pointerId: 7, pointerType: 'touch', isPrimary: true, bubbles: true,
                clientX: x, clientY: y,
                button: type === 'pointermove' ? -1 : 0, buttons: type === 'pointerup' ? 0 : 1,
              }),
            );
          const frame = () => new Promise(requestAnimationFrame);
          send('pointerdown', from);
          for (let step = 1; step <= 8; step++) {
            await frame();
            send('pointermove', from + ((to - from) * step) / 8);
          }
          send('pointerup', to);
          await frame();
          await frame();
        },
        { x: width / 2, from: height * 0.7, to: height * 0.3 },
      );
    }
  }

  async boxOf(locator: Locator) {
    return (await locator.count()) === 0 ? null : locator.first().boundingBox();
  }
}

/** Serves Google Fonts from disk after the first run, so text renders the same
 *  every time and offline. */
async function cachedFont(url: string, fetchFont: () => Promise<Buffer>): Promise<Buffer> {
  const file = join(FONT_CACHE, createHash('sha1').update(url).digest('hex'));
  try {
    return await readFile(file);
  } catch {
    const body = await fetchFont();
    await mkdir(FONT_CACHE, { recursive: true });
    const partial = `${file}.${randomUUID()}`;
    await writeFile(partial, body);
    await rename(partial, file).catch(() => {});
    return body;
  }
}

/** Nothing in these tests can reach a real backend. */
async function sandboxNetwork(context: BrowserContext, app: LaunchApp) {
  await context.route('**/*', async (route) => {
    const url = new URL(route.request().url());
    if (url.hostname === 'fonts.gstatic.com') {
      const body = await cachedFont(url.href, async () => (await route.fetch()).body());
      return route.fulfill({ body, contentType: 'font/ttf', headers: { 'access-control-allow-origin': '*' } });
    }
    if (url.origin !== ORIGIN) {
      app.blocked.push(url.href);
      return route.abort();
    }
    if (url.pathname === '/user/app/v2/getbanner') {
      // Answered by serve.mjs rather than here, so browser timeouts are real.
      app.serverCalls.push({ at: Date.now(), state: app.server });
      return route.continue({ headers: { ...route.request().headers(), 'x-e2e-server': app.server } });
    }
    return route.continue();
  });
}

async function createApp(context: BrowserContext, device: Device): Promise<LaunchApp> {
  const page = await context.newPage();
  await page.addInitScript((platform) => {
    Object.defineProperty(navigator, 'platform', { get: () => platform });
    Object.defineProperty(navigator, 'maxTouchPoints', { get: () => 5 });
  }, device.navigatorPlatform);
  const app = new LaunchApp(page, device);
  await sandboxNetwork(context, app);
  return app;
}

const newContext = (browser: Browser, device: Device) => browser.newContext(contextOptions(device));

interface TestFixtures {
  /** A fresh install, for flows. Call launch(). */
  app: LaunchApp;
  /** An already running app, for looking at screens. Call show(). */
  preview: LaunchApp;
}

interface WorkerFixtures {
  device: Device;
  sharedPreview: LaunchApp;
}

export const test = base.extend<TestFixtures, WorkerFixtures>({
  device: [
    async ({}, use, workerInfo) => {
      const name = workerInfo.project.metadata.device;
      const device = DEVICES.find((d) => d.name === name);
      if (!device) throw new Error(`No device named ${name}`);
      await use(device);
    },
    { scope: 'worker' },
  ],

  // Loading the app takes seconds, so all screens and modes of a device share
  // one page.
  sharedPreview: [
    async ({ browser, device }, use) => {
      const context = await newContext(browser, device);
      const app = await createApp(context, device);
      await app.launch({ area: 'Anna Nagar' });
      await use(app);
      await context.close();
    },
    { scope: 'worker', timeout: 60_000 },
  ],

  preview: async ({ sharedPreview }, use, testInfo) => {
    await use(sharedPreview);
    await attachScreen(sharedPreview, testInfo);
  },

  app: async ({ browser, device }, use, testInfo) => {
    const context = await newContext(browser, device);
    const app = await createApp(context, device);
    await use(app);
    await attachScreen(app, testInfo);
    await testInfo.attach('launch log', {
      body: JSON.stringify({ bloc: await app.log(), serverCalls: app.serverCalls }, null, 1),
      contentType: 'application/json',
    });
    await context.close();
  },
});

/** Keeps a picture of every screen and mode in the HTML report. */
async function attachScreen(app: LaunchApp, testInfo: TestInfo) {
  await testInfo.attach('screen', { body: await app.page.screenshot({ scale: 'css' }), contentType: 'image/png' });
}

export { expect };
