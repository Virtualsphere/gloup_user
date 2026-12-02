import type { LaunchApp } from './launch-app.ts';

export const AREA = 'Anna Nagar';

export interface Screen {
  /** Frame name in the Figma page "01 App launch". */
  readonly figma: string;
  /** Preview route that forces this phase. */
  readonly path: string;
  /** Widget that draws it. */
  readonly view: string;
  readonly texts: readonly string[];
  readonly buttons: readonly string[];
  readonly scrolls?: boolean;
}

const CITIES = ['NOW LIVE IN', 'Chennai', 'Bengaluru', 'Hyderabad'];

export const SCREENS = {
  firstOpen: {
    figma: '01 Splash - with information',
    path: '/launch/first-open',
    view: 'AppLaunchFirstOpenView',
    texts: [
      'Book salons near you. Instantly.',
      ...CITIES,
      '4.6 avg salon rating',
      'Services from ₹9',
      'Best salon deals',
      "Exclusive offers you won't get at the counter",
      'Verified partner salons',
      'Every salon checked for hygiene & pricing',
      'Instant slot booking',
      'Pick a time, skip the waiting line',
      'Operated by GloUp instantly',
    ],
    buttons: ['Get Started'],
    scrolls: true,
  },
  chairLoader: {
    figma: '01c Launch - salon-chair loader',
    path: '/launch/chair-loader',
    view: 'AppLaunchChairLoaderView',
    texts: [`Finding salons near ${AREA}...`, ...CITIES, 'Operated by GloUp instantly'],
    buttons: [],
  },
  slowNetwork: {
    figma: '01d Launch - slow network',
    path: '/launch/slow-network',
    view: 'AppLaunchSlowNetworkView',
    texts: [
      'Taking longer than usual',
      "Your connection seems slow. We'll keep trying in the background.",
      'Saved salons are ready to browse offline',
    ],
    buttons: ['Browse saved salons', 'Keep waiting'],
  },
  failure: {
    figma: "01e Launch - couldn't load",
    path: '/launch/failure',
    view: 'AppLaunchFailureView',
    texts: [
      "We couldn't load GloUp",
      'Check your mobile data or Wi-Fi and try again. Nothing you booked is lost.',
      "Error GL-503 · server didn't respond",
    ],
    buttons: ['Try again', 'Open network settings'],
  },
  homeSkeleton: {
    figma: '02 Loading - skeleton',
    path: '/launch/home-skeleton',
    view: 'AppLaunchHomeSkeletonView',
    texts: [`Finding salons near ${AREA}...`, 'Home', 'Bookings', 'Favorites', 'Profile'],
    buttons: [],
  },
} as const satisfies Record<string, Screen>;

export type ScreenName = keyof typeof SCREENS;
export const SCREEN_NAMES = Object.keys(SCREENS) as ScreenName[];

/** Everything on the screen a layout check should look at. */
export function itemsOf(app: LaunchApp, screen: Screen) {
  return [
    ...screen.texts.map((label) => [label, app.text(label)] as const),
    ...screen.buttons.map((label) => [label, app.button(label)] as const),
  ];
}
