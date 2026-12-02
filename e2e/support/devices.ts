import { devices, type BrowserContextOptions } from '@playwright/test';

/** Where support/serve.mjs serves the harness. */
export const ORIGIN = 'http://127.0.0.1:4590';

/** Safe-area insets in dp: [top, right, bottom, left]. */
export type Insets = readonly [number, number, number, number];

export interface Device {
  readonly name: string;
  readonly os: 'android' | 'ios';
  /** Full-screen logical size. Playwright's own profiles use the browser
   *  viewport, which is shorter than what an app gets. */
  readonly size: readonly [width: number, height: number];
  readonly dpr: number;
  readonly portrait: Insets;
  readonly landscape: Insets;
  readonly userAgent: string;
  /** Flutter web picks its TargetPlatform from this. */
  readonly navigatorPlatform: string;
}

const ANDROID = { os: 'android', navigatorPlatform: 'Linux armv81' } as const;
const IPHONE = { os: 'ios', navigatorPlatform: 'iPhone' } as const;
const IPAD = { os: 'ios', navigatorPlatform: 'iPad' } as const;

export const DEVICES: readonly Device[] = [
  // Small budget phone with three-button navigation.
  {
    ...ANDROID,
    name: 'android-compact',
    size: [360, 640],
    dpr: 2,
    portrait: [24, 0, 48, 0],
    landscape: [24, 48, 0, 0],
    userAgent: devices['Galaxy S8'].userAgent,
  },
  {
    ...ANDROID,
    name: 'android-galaxy-s24',
    size: [360, 780],
    dpr: 3,
    portrait: [32, 0, 24, 0],
    landscape: [24, 0, 24, 32],
    userAgent: devices['Galaxy S24'].userAgent,
  },
  {
    ...ANDROID,
    name: 'android-pixel-7',
    size: [412, 915],
    dpr: 2.625,
    portrait: [40, 0, 24, 0],
    landscape: [24, 0, 24, 40],
    userAgent: devices['Pixel 7'].userAgent,
  },
  {
    ...ANDROID,
    name: 'android-tablet',
    size: [800, 1280],
    dpr: 2,
    portrait: [24, 0, 24, 0],
    landscape: [24, 0, 24, 0],
    userAgent: devices['Galaxy Tab S9'].userAgent,
  },
  // No notch, shortest supported iPhone.
  {
    ...IPHONE,
    name: 'ios-iphone-se',
    size: [375, 667],
    dpr: 2,
    portrait: [20, 0, 0, 0],
    landscape: [0, 0, 0, 0],
    userAgent: devices['iPhone SE (3rd gen)'].userAgent,
  },
  // Dynamic Island and home indicator.
  {
    ...IPHONE,
    name: 'ios-iphone-15',
    size: [393, 852],
    dpr: 3,
    portrait: [59, 0, 34, 0],
    landscape: [0, 59, 21, 59],
    userAgent: devices['iPhone 15'].userAgent,
  },
  {
    ...IPHONE,
    name: 'ios-iphone-15-pro-max',
    size: [430, 932],
    dpr: 3,
    portrait: [59, 0, 34, 0],
    landscape: [0, 59, 21, 59],
    userAgent: devices['iPhone 15 Pro Max'].userAgent,
  },
  {
    ...IPAD,
    name: 'ios-ipad',
    size: [820, 1180],
    dpr: 2,
    portrait: [24, 0, 20, 0],
    landscape: [24, 0, 20, 0],
    userAgent: devices['iPad (gen 11)'].userAgent,
  },
];

/** One phone per OS for the timed flows and the mode screenshots. */
export const REFERENCE_DEVICES = ['android-pixel-7', 'ios-iphone-15'];

/** Smallest acceptable tap target, in dp (Material 48, Apple HIG 44). */
export const MIN_TAP_TARGET = { android: 48, ios: 44 } as const;

export function contextOptions({ size: [width, height], dpr, userAgent }: Device): BrowserContextOptions {
  return {
    viewport: { width, height },
    deviceScaleFactor: dpr,
    isMobile: true,
    hasTouch: true,
    userAgent,
    serviceWorkers: 'block',
  };
}
