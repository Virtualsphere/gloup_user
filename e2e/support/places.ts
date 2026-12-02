// Places, addresses and backend answers shared by the sign-up and location
// suites.
import type { Place, SavedAddressJson } from './launch-app.ts';

export const ANNA_NAGAR: Place = {
  lat: 13.085,
  lng: 80.2101,
  name: '12',
  thoroughfare: '3rd Main Road',
  subLocality: 'Anna Nagar',
  locality: 'Chennai',
  administrativeArea: 'Tamil Nadu',
  postalCode: '600040',
};

export const T_NAGAR: Place = {
  lat: 13.0418,
  lng: 80.2341,
  name: '5',
  thoroughfare: 'Usman Road',
  subLocality: 'T. Nagar',
  locality: 'Chennai',
  administrativeArea: 'Tamil Nadu',
  postalCode: '600017',
};

export const KORAMANGALA: Place = {
  lat: 12.9352,
  lng: 77.6245,
  name: '80',
  thoroughfare: '80 Feet Road',
  subLocality: 'Koramangala',
  locality: 'Bengaluru',
  administrativeArea: 'Karnataka',
  postalCode: '560034',
};

/** Every place the fake geocoder knows. */
export const PLACES = [ANNA_NAGAR, T_NAGAR, KORAMANGALA];

export const HOME_ADDRESS: SavedAddressJson = {
  id: '1',
  label: 'home',
  flat: 'Flat 4B, Lotus Apartments',
  street: '3rd Main Road, Anna Nagar',
  area: 'Anna Nagar',
  city: 'Chennai',
  region: 'Chennai, Tamil Nadu 600040',
  latitude: ANNA_NAGAR.lat,
  longitude: ANNA_NAGAR.lng,
};

export const WORK_ADDRESS: SavedAddressJson = {
  id: '2',
  label: 'work',
  flat: 'Floor 3, Prestige Tower',
  street: '80 Feet Road, Koramangala',
  area: 'Koramangala',
  city: 'Bengaluru',
  region: 'Bengaluru, Karnataka 560034',
  latitude: KORAMANGALA.lat,
  longitude: KORAMANGALA.lng,
};

/** Google Places nearbysearch answer: farthest first, so sorting shows. */
export const NEARBY_LOCALITIES = {
  status: 'OK',
  results: [
    { name: 'T. Nagar', vicinity: 'T. Nagar, Chennai', geometry: { location: { lat: T_NAGAR.lat, lng: T_NAGAR.lng } } },
    { name: 'Shenoy Nagar', vicinity: 'Shenoy Nagar, Chennai', geometry: { location: { lat: 13.0785, lng: 80.2255 } } },
  ],
};

export const API = {
  sendOtp: '/user/auth/sendOTP',
  verifyOtp: '/user/auth/verifyOTP',
  profile: '/user/app/v2/profile',
} as const;

export const PHONE = '9876543210';
export const OTP = '1234';

export const OTP_SENT = { status: 200, data: 'OTP sent to your phone' };

/** verifyOTP for someone who has never told us their name and gender. */
export const NEW_USER = { status: 200, message: 'OTP Verified', data: { token: 'e2e-token', is_details_found: false } };

/** verifyOTP for a returning customer. */
export const RETURNING_USER = {
  status: 200,
  message: 'OTP Verified',
  data: { token: 'e2e-token', name: 'Priya Raman', gender: 'female', is_details_found: true },
};
