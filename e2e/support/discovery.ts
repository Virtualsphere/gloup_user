// Fake backend, data and helpers for the Home & discovery suite
// (tests/discovery.spec.ts). The harness runs in discovery mode: the real
// bottom bar, Home, Favorites, Category and Explore.
import { deflateSync, inflateSync } from 'node:zlib';
import type { Locator } from '@playwright/test';
import { expect, type LaunchApp, type Stored } from './launch-app.ts';
import { ORIGIN } from './devices.ts';
import { ANNA_NAGAR, PLACES } from './places.ts';

// ---------------------------------------------------------------- data

export interface FakeSalon {
  id: number;
  salonName: string;
  isPremium?: boolean;
  offerBadge?: { percent: number; flat: number; label: string };
  rating?: number;
  reviewCount?: number;
  distance?: number;
  area?: string;
  gender: 'male' | 'female' | 'unisex';
  categories: string[];
  dynamicServices?: { name: string; price: number; discountedPrice?: number }[];
  serviceName?: string;
  servicePrice?: number;
}

export const GLAM: FakeSalon = {
  id: 101, salonName: 'Glam Studio', isPremium: true,
  offerBadge: { percent: 20, flat: 0, label: '20% OFF' },
  rating: 4.7, reviewCount: 2100, distance: 1.2, area: 'Anna Nagar', gender: 'unisex',
  categories: ['Haircut', 'Facial', 'Spa', 'Waxing'],
  dynamicServices: [
    { name: 'Haircut', price: 149, discountedPrice: 99 },
    { name: 'Facial', price: 699, discountedPrice: 499 },
    { name: 'Spa', price: 899 },
    { name: 'Waxing', price: 299 },
  ],
};
export const PLAIN: FakeSalon = {
  id: 102, salonName: 'Plain Cuts', distance: 2.4, area: 'Anna Nagar West', gender: 'male',
  categories: ['Haircut'], dynamicServices: [{ name: 'Beard Trim', price: 149 }],
  serviceName: 'Beard Trim', servicePrice: 149,
};
export const BARE: FakeSalon = {
  id: 103, salonName: 'Bare Basics', distance: 1.2, area: 'Shenoy Nagar', gender: 'female',
  categories: ['Hair', 'Skin'],
};
export const URBAN: FakeSalon = {
  id: 104, salonName: 'Urban Edge', rating: 4.2, reviewCount: 950, distance: 3.1, area: 'Kilpauk', gender: 'male',
  offerBadge: { percent: 0, flat: 100, label: '₹100 OFF' },
  categories: ['Haircut'], dynamicServices: [{ name: 'Haircut', price: 199, discountedPrice: 149 }],
};
export const LOTUS: FakeSalon = {
  id: 105, salonName: 'Lotus Salon', rating: 4.5, reviewCount: 1000, distance: 0.8, area: 'Anna Nagar East', gender: 'unisex',
  categories: ['Haircut'],
  dynamicServices: [
    { name: "Men's Haircut", price: 199 },
    { name: 'Kids Haircut', price: 149, discountedPrice: 99 },
  ],
};
export const VELVET: FakeSalon = {
  id: 106, salonName: 'Velvet Spa', rating: 4.9, reviewCount: 12000, distance: 4.5, area: 'Aminjikarai', gender: 'unisex',
  offerBadge: { percent: 30, flat: 0, label: '30% OFF' },
  categories: ['Spa', 'Facial'], dynamicServices: [{ name: 'Spa', price: 1599, discountedPrice: 1299 }],
};

const AREAS = ['Kilpauk', 'Aminjikarai', 'Arumbakkam', 'Koyambedu', 'Vadapalani', 'Ashok Nagar', 'Nungambakkam'];
const GENERIC: FakeSalon[] = Array.from({ length: 19 }, (_, i) => {
  const n = i + 7;
  const gender = (['unisex', 'male', 'female'] as const)[i % 3];
  return {
    id: 100 + n,
    salonName: `Style Hub ${String(n).padStart(2, '0')}`,
    rating: Math.round((3.2 + ((i * 7) % 17) / 10) * 10) / 10,
    reviewCount: 10 + i * 23,
    distance: Math.round((1.5 + i * 0.4) * 10) / 10,
    area: AREAS[i % AREAS.length],
    gender,
    offerBadge: i % 4 === 0 ? { percent: 15, flat: 0, label: '15% OFF' } : undefined,
    categories: i % 2 ? ['Haircut', 'Massage'] : ['Haircut', 'Facial', 'Manicure'],
    dynamicServices: [{ name: i % 2 ? 'Haircut' : 'Facial', price: 250 + i * 60 }],
  };
});

export const ALL_SALONS: FakeSalon[] = [GLAM, PLAIN, BARE, URBAN, LOTUS, VELVET, ...GENERIC];

export const CATEGORIES = ['Haircut', 'Facial', 'Spa', 'Waxing', 'Massage', 'Manicure', 'Pedicure', 'Bridal', 'Threading', 'Hair Color']
  .map((label, i) => ({ id: String(i + 1), label, image: `categories/${label.toLowerCase().replace(' ', '-')}.png` }));

export const POPULAR = {
  male: [
    { category_id: 1, category_name: 'Haircut', discounted_amount: 99, amount: 149 },
    { category_id: 21, category_name: 'Beard Trim', discounted_amount: 199, amount: 199 },
    { category_id: 22, category_name: 'Hair Spa', discounted_amount: 299 },
    { category_id: 2, category_name: 'Facial', discounted_amount: 399, amount: 599 },
  ],
  female: [
    { category_id: 9, category_name: 'Threading', discounted_amount: 49, amount: 79 },
    { category_id: 23, category_name: 'Cleanup', discounted_amount: 499, amount: 699 },
    { category_id: 10, category_name: 'Hair Color', discounted_amount: 899, amount: 1199 },
  ],
};

export const BANNERS = [1, 2, 3].map((i) => ({ id: String(i), imageUrl: `banners/banner-${i}.png` }));

export const PROFILE = { id: 7, firstname: 'Priya', lastname: 'Raman', phone: 9876543210, wallet: '250.00', gender: 'female' };

export function welcomeOffer(over: Record<string, unknown> = {}) {
  return {
    couponId: 7,
    code: 'WELCOME50',
    title: 'Flat 50% off your first booking',
    description: 'Use this code on your first salon booking. Valid on all services.',
    validUntil: new Date(Date.now() + 3 * 24 * 3600_000).toISOString(),
    ...over,
  };
}

const minPrice = (s: FakeSalon) => {
  const prices = (s.dynamicServices ?? []).map((d) => d.discountedPrice ?? d.price);
  if (s.servicePrice != null) prices.push(s.servicePrice);
  return prices.length ? Math.min(...prices) : null;
};

const toJson = (s: FakeSalon, favs: Set<number>) => ({
  id: s.id,
  salonName: s.salonName,
  salonImage: `stores/${s.id}.png`,
  images: [`stores/${s.id}.png`],
  rating: s.rating ?? 0,
  reviewCount: s.reviewCount ?? 0,
  distance: s.distance ?? 0,
  isPremium: s.isPremium ?? false,
  isFavorite: favs.has(s.id),
  area: s.area,
  address: `${s.area ?? ''}, Chennai`,
  categories: s.categories,
  dynamicServices: s.dynamicServices,
  serviceName: s.serviceName,
  servicePrice: s.servicePrice,
  offerBadge: s.offerBadge,
});

// ---------------------------------------------------------------- backend

export interface Call {
  method: string;
  path: string;
  query: Record<string, string>;
  body: Record<string, unknown> | null;
}

type Fail = 'error' | 'offline';

/** In-memory backend for one test. Change its fields to script a scenario. */
export class FakeBackend {
  salons: FakeSalon[] = ALL_SALONS;
  banners: { id: string; imageUrl: string }[] = BANNERS;
  categories = CATEGORIES;
  popular = POPULAR;
  profile: Record<string, unknown> = PROFILE;
  favorites = new Set<number>([GLAM.id, BARE.id, URBAN.id]);
  favoritesOrder: number[] = [GLAM.id, BARE.id, URBAN.id];
  offer: Record<string, unknown> | null = null;
  /** Endpoints (path suffix) to fail, e.g. { 'favourites:POST': 'error' }. */
  fail: Record<string, Fail> = {};
  /** Endpoints to slow down, in ms. */
  delay: Record<string, number> = {};
  /** Image paths that 404. */
  brokenImages = new Set<string>();
  readonly calls: Call[] = [];

  constructor(readonly app: LaunchApp) {}

  callsTo(suffix: string, method?: string): Call[] {
    return this.calls.filter((c) => c.path.endsWith(suffix) && (!method || c.method === method));
  }

  lastCall(suffix: string, method?: string): Call | undefined {
    return this.callsTo(suffix, method).at(-1);
  }

  /** Salons the list endpoint returns for these query params. */
  query(q: Record<string, string>) {
    let list = [...this.salons];
    const gender = q.gender;
    if (gender) {
      const [g, only] = gender.split('_');
      list = list.filter((s) => (s.gender === g) || (!only && s.gender === 'unisex'));
    }
    if (q.category && q.category !== 'all') {
      const label = this.categories.find((c) => c.id === q.category)?.label;
      list = list.filter((s) => label && s.categories.includes(label));
    }
    if (q.minRating) list = list.filter((s) => (s.rating ?? 0) >= Number(q.minRating));
    if (q.hasOffers === 'true') list = list.filter((s) => s.offerBadge);
    if (q.maxDistance) list = list.filter((s) => (s.distance ?? 0) <= Number(q.maxDistance));
    if (q.minPrice) list = list.filter((s) => (minPrice(s) ?? -1) >= Number(q.minPrice));
    if (q.maxPrice) list = list.filter((s) => { const p = minPrice(s); return p != null && p <= Number(q.maxPrice); });
    const by = {
      distance: (a: FakeSalon, b: FakeSalon) => (a.distance ?? 0) - (b.distance ?? 0),
      rating: (a: FakeSalon, b: FakeSalon) => (b.rating ?? 0) - (a.rating ?? 0),
      price_asc: (a: FakeSalon, b: FakeSalon) => (minPrice(a) ?? 1e9) - (minPrice(b) ?? 1e9),
      price_desc: (a: FakeSalon, b: FakeSalon) => (minPrice(b) ?? -1) - (minPrice(a) ?? -1),
    }[q.sort as string];
    if (by) list.sort(by);
    return list;
  }

  async install() {
    const page = this.app.page;
    // Pictures for salons, banners and categories (the real CDN is blocked).
    await page.route('https://storage.googleapis.com/**', async (route) => {
      const path = new URL(route.request().url()).pathname;
      const broken = [...this.brokenImages].some((p) => path.endsWith(p));
      if (broken) return route.fulfill({ status: 404, headers: { 'access-control-allow-origin': '*' }, body: '' });
      return route.fulfill({ contentType: 'image/png', headers: { 'access-control-allow-origin': '*' }, body: PICTURE_PNG() });
    });

    await page.route(`${ORIGIN}/user/**`, async (route) => {
      const req = route.request();
      const url = new URL(req.url());
      const query = Object.fromEntries(url.searchParams.entries());
      let body: Record<string, unknown> | null = null;
      try { body = req.postData() ? JSON.parse(req.postData()!) : null; } catch { body = null; }
      const path = url.pathname;
      this.calls.push({ method: req.method(), path, query, body });

      const key = Object.keys(this.fail).find((k) => {
        const [suffix, method] = k.split(':');
        return path.endsWith(suffix) && (!method || method === req.method());
      });
      const wait = Object.entries(this.delay).find(([suffix]) => path.endsWith(suffix))?.[1];
      if (wait) await new Promise((r) => setTimeout(r, wait));
      if (key && this.fail[key] === 'offline') return route.abort('internetdisconnected');
      if (key) return json(route, { success: false, message: 'Server error' }, 500);

      const answer = this.answer(req.method(), path, query, body);
      return json(route, answer);
    });
  }

  private answer(method: string, path: string, q: Record<string, string>, body: Record<string, unknown> | null) {
    if (path.endsWith('/v2/getbanner')) return { success: true, data: this.banners };
    if (path.endsWith('/v2/getallcategory')) return { success: true, data: this.categories };
    if (path.endsWith('/v2/services/top-categories')) {
      const sex = (body?.sex as string) === 'female' ? 'female' : 'male';
      return { success: true, data: this.popular[sex] };
    }
    if (path.endsWith('/v2/get-all-stores')) {
      const list = this.query(q);
      const limit = Number(q.limit ?? 10);
      const page = Number(q.page ?? 1);
      const slice = list.slice((page - 1) * limit, page * limit);
      return {
        success: true,
        data: slice.map((s) => toJson(s, this.favorites)),
        pagination: { page, limit, totalRecords: list.length, totalPages: Math.ceil(list.length / limit) },
      };
    }
    if (path.endsWith('/v2/profile')) return { success: true, data: this.profile };
    if (path.endsWith('/v2/home/welcome-offer')) {
      return this.offer ? { success: true, data: this.offer } : { success: true, data: null };
    }
    if (path.endsWith('/v2/pending-reviews')) return { success: true, data: [] };
    if (path.endsWith('/v2/favourites') && method === 'GET') {
      const list = this.favoritesOrder
        .filter((id) => this.favorites.has(id))
        .map((id) => this.salons.find((s) => s.id === id)!)
        .filter(Boolean);
      return { status: 200, success: true, data: list.map((s) => toJson(s, this.favorites)) };
    }
    if (path.endsWith('/v2/favourites') && method === 'POST') {
      const id = Number(body?.store_id);
      if (this.favorites.has(id)) this.favorites.delete(id);
      else {
        this.favorites.add(id);
        if (!this.favoritesOrder.includes(id)) this.favoritesOrder.push(id);
      }
      return { status: 200, success: true, message: this.favorites.has(id) ? 'Added to favourites' : 'Removed from favourites' };
    }
    // Analytics, location sync, heartbeat and the like.
    return { success: true, data: [] };
  }
}

const json = (route: import('@playwright/test').Route, body: unknown, status = 200) =>
  route.fulfill({ status, contentType: 'application/json', body: JSON.stringify(body) });

// ---------------------------------------------------------------- launching

export const GPS_AT_ANNA_NAGAR: Stored['device'] = { permission: 'granted', position: ANNA_NAGAR, places: PLACES };

/** Prefs for a signed-in customer whose app location is Anna Nagar. */
export function signedIn(extra: Record<string, unknown> = {}): Stored {
  return {
    firstOpenDone: true,
    loggedIn: true,
    prefs: {
      e2e_discovery: true,
      e2e_access_token: 'e2e-token',
      notification_permission_prompt_shown: true,
      user_latitude: ANNA_NAGAR.lat,
      user_longitude: ANNA_NAGAR.lng,
      user_area: 'Anna Nagar',
      user_city: 'Chennai',
      ...extra,
    },
    device: GPS_AT_ANNA_NAGAR,
  };
}

export function guest(extra: Record<string, unknown> = {}): Stored {
  const s = signedIn(extra);
  delete s.prefs!.e2e_access_token;
  return { ...s, loggedIn: false };
}

/** Records what the app copies to the clipboard. */
export async function spyClipboard(app: LaunchApp) {
  await app.page.addInitScript(() => {
    const w = window as unknown as { __copied: string[] };
    w.__copied = [];
    const clip = { writeText: async (t: string) => { w.__copied.push(t); }, readText: async () => w.__copied.at(-1) ?? '' };
    Object.defineProperty(navigator, 'clipboard', { get: () => clip, configurable: true });
  });
}

export const copied = (app: LaunchApp) =>
  app.page.evaluate(() => (window as unknown as { __copied: string[] }).__copied);

/** Launches into Home with a fake backend. */
export async function launchHome(app: LaunchApp, stored: Stored = signedIn(), setup?: (b: FakeBackend) => void) {
  const backend = new FakeBackend(app);
  setup?.(backend);
  await backend.install();
  await app.launch(stored);
  await app.open('/home');
  return backend;
}

/** Waits for the salon list to show its first card. */
export async function waitForList(app: LaunchApp) {
  await expect(app.shows('salons around you').or(app.textContaining('salons around you')).first()).toBeVisible({ timeout: 15_000 });
}

/** The Android Back button. Returns false when Android would close the app. */
export async function pressBack(app: LaunchApp): Promise<boolean> {
  return app.page.evaluate(() => (globalThis as unknown as { __gloupBack(): Promise<boolean> }).__gloupBack());
}

/** Shows a route with a theme / text scale, as the OS would set them. */
export async function openIn(app: LaunchApp, path: string, { theme = 'light', textScale = 1 } = {}) {
  const request = JSON.stringify({ path, theme, textScale, insets: app.device.portrait, freeze: false });
  await app.page.evaluate((r) => (globalThis as unknown as { __gloupShow(r: string): Promise<void> }).__gloupShow(r), request);
}

/** Touch drag on the Flutter view. */
export async function drag(app: LaunchApp, from: { x: number; y: number }, to: { x: number; y: number }, steps = 10) {
  await app.page.evaluate(
    async ({ from, to, steps }) => {
      const view = document.querySelector('flutter-view')!;
      const send = (type: string, x: number, y: number) =>
        view.dispatchEvent(new PointerEvent(type, {
          pointerId: 9, pointerType: 'touch', isPrimary: true, bubbles: true, clientX: x, clientY: y,
          button: type === 'pointermove' ? -1 : 0, buttons: type === 'pointerup' ? 0 : 1,
        }));
      const frame = () => new Promise(requestAnimationFrame);
      send('pointerdown', from.x, from.y);
      for (let i = 1; i <= steps; i++) {
        await frame();
        send('pointermove', from.x + ((to.x - from.x) * i) / steps, from.y + ((to.y - from.y) * i) / steps);
      }
      await frame();
      send('pointerup', to.x, to.y);
      await frame();
    },
    { from, to, steps },
  );
}

export async function pullToRefresh(app: LaunchApp) {
  const { width, height } = app.page.viewportSize()!;
  await drag(app, { x: width / 2, y: height * 0.25 }, { x: width / 2, y: height * 0.75 }, 16);
}

/** Scrolls the page up by about a screen. */
export async function scrollDown(app: LaunchApp, fraction = 0.5) {
  const { width, height } = app.page.viewportSize()!;
  await drag(app, { x: width / 2, y: height * (0.5 + fraction / 2) }, { x: width / 2, y: height * (0.5 - fraction / 2) }, 8);
}

/** Scrolls until `locator` is on screen (Flutter only puts visible content in the DOM). */
export async function scrollTo(app: LaunchApp, locator: Locator, max = 25) {
  const { height } = app.page.viewportSize()!;
  for (let i = 0; i < max; i++) {
    const box = (await locator.count()) ? await locator.first().boundingBox({ timeout: 1500 }).catch(() => null) : null;
    if (box && box.y >= 0 && box.y + box.height <= height - 80) return box;
    await scrollDown(app, box && box.y > height ? 0.5 : 0.4);
    await app.page.waitForTimeout(150);
  }
  throw new Error(`Could not scroll to ${locator}`);
}

/** Positions inside a home salon card, from its name's position. All sizes
 *  are Figma dp scaled by ScreenUtil (width / 390). */
export function homeCardGeometry(app: LaunchApp, nameBox: { x: number; y: number; height: number }) {
  const { width, height } = app.page.viewportSize()!;
  const sw = width / 390;
  const sh = height / 844;
  const cardTop = nameBox.y - 12 * sh - 180 * sh;
  const cardRight = width - 16 * sw;
  return {
    heart: { x: cardRight - 12 * sw - 17 * sw, y: cardTop + 12 * sh + 17 * sw },
    image: { x: width / 2, y: cardTop + 90 * sh },
    offerBadge: { x: 16 * sw + 30 * sw, y: cardTop + 180 * sh - 14 * sh - 13 * sh },
  };
}

// ---------------------------------------------------------------- pixels

let picture: Buffer | undefined;
const PICTURE_PNG = () => (picture ??= solidPng(8, 8, [180, 200, 220]));

function solidPng(w: number, h: number, [r, g, b]: number[]) {
  const raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) raw.set([r, g, b], y * (w * 3 + 1) + 1 + x * 3);
  const chunk = (type: string, data: Buffer) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type), data]);
    const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
    return Buffer.concat([len, td, crc]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}

const CRC = new Int32Array(256).map((_, k) => { let c = k; for (let j = 0; j < 8; j++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
function crc32(buf: Buffer) { let c = -1; for (const b of buf) c = CRC[(c ^ b) & 0xff] ^ (c >>> 8); return (c ^ -1) >>> 0; }

/** Decodes a non-interlaced 8-bit RGB/RGBA PNG (what Playwright produces). */
export function decodePng(png: Buffer) {
  let pos = 8; let width = 0; let height = 0; let type = 0; const idat: Buffer[] = [];
  while (pos < png.length) {
    const len = png.readUInt32BE(pos); const name = png.toString('ascii', pos + 4, pos + 8);
    const data = png.subarray(pos + 8, pos + 8 + len);
    if (name === 'IHDR') { width = data.readUInt32BE(0); height = data.readUInt32BE(4); type = data[9]; }
    if (name === 'IDAT') idat.push(data);
    pos += 12 + len;
  }
  const bpp = type === 6 ? 4 : 3;
  const raw = inflateSync(Buffer.concat(idat));
  const stride = width * bpp;
  const out = Buffer.alloc(stride * height);
  for (let y = 0; y < height; y++) {
    const f = raw[y * (stride + 1)];
    for (let x = 0; x < stride; x++) {
      const v = raw[y * (stride + 1) + 1 + x];
      const a = x >= bpp ? out[y * stride + x - bpp] : 0;
      const b = y > 0 ? out[(y - 1) * stride + x] : 0;
      const c = x >= bpp && y > 0 ? out[(y - 1) * stride + x - bpp] : 0;
      let p = v;
      if (f === 1) p = v + a;
      else if (f === 2) p = v + b;
      else if (f === 3) p = v + ((a + b) >> 1);
      else if (f === 4) { const pa = Math.abs(b - c); const pb = Math.abs(a - c); const pc = Math.abs(a + b - 2 * c); p = v + (pa <= pb && pa <= pc ? a : pb <= pc ? b : c); }
      out[y * stride + x] = p & 0xff;
    }
  }
  return { width, height, at: (x: number, y: number) => { const i = y * stride + x * bpp; return [out[i], out[i + 1], out[i + 2]] as [number, number, number]; } };
}

/** Colours in a CSS-pixel box of the screen. */
export async function pixels(app: LaunchApp, box: { x: number; y: number; width: number; height: number }) {
  const shot = await app.page.screenshot({ scale: 'css', clip: box });
  const img = decodePng(shot);
  const all: [number, number, number][] = [];
  for (let y = 0; y < img.height; y++) for (let x = 0; x < img.width; x++) all.push(img.at(x, y));
  return all;
}

export const isRed = ([r, g, b]: number[]) => r > 190 && g < 90 && b < 90;
export const near = ([r, g, b]: number[], hex: string, tol = 28) => {
  const n = parseInt(hex.replace('#', ''), 16);
  return Math.abs(r - (n >> 16)) <= tol && Math.abs(g - ((n >> 8) & 255)) <= tol && Math.abs(b - (n & 255)) <= tol;
};
/** Share of pixels matching `test`. */
export async function share(app: LaunchApp, box: { x: number; y: number; width: number; height: number }, test: (p: number[]) => boolean) {
  const px = await pixels(app, box);
  return px.filter(test).length / Math.max(1, px.length);
}

/** WCAG contrast ratio between the darkest and lightest colour in a box (text vs background). */
export async function contrastIn(app: LaunchApp, box: { x: number; y: number; width: number; height: number }) {
  const px = await pixels(app, box);
  const lum = ([r, g, b]: number[]) => {
    const f = (v: number) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; };
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
  };
  const ls = px.map(lum).sort((a, b) => a - b);
  const lo = ls[Math.floor(ls.length * 0.02)];
  const hi = ls[Math.floor(ls.length * 0.98)];
  return (hi + 0.05) / (lo + 0.05);
}

/** Records the result a case's "Actual Result" column will show. */
export function actual(text: string) {
  return { type: 'actual', description: text };
}

/** Everything Flutter exposes to assistive tech, with boxes: what tests can see. */
export async function semanticsDump(app: LaunchApp) {
  return app.page.evaluate(() =>
    Array.from(document.querySelectorAll('flt-semantics')).map((e) => {
      const r = e.getBoundingClientRect();
      return {
        role: e.getAttribute('role') ?? '',
        label: e.getAttribute('aria-label') ?? '',
        text: (e.textContent ?? '').trim(),
        own: Array.from(e.childNodes).map((n) => (n.nodeType === 3 || (n as Element).tagName === 'SPAN' ? n.textContent : '')).join('').trim(),
        checked: e.getAttribute('aria-checked'),
        disabled: e.getAttribute('aria-disabled'),
        x: r.x, y: r.y, width: r.width, height: r.height,
      };
    }),
  );
}
