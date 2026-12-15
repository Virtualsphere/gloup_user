# Jira test tickets: backend hardening release (uat 13e6996)

Import: use `jira-test-tickets.csv` (Jira > Project settings > Import issues from CSV; map Summary, Description, Priority, Labels) or copy tickets below.
Automated coverage already exists in the repo (`pnpm test`, 90 tests; `node --env-file=test/.env.test test/e2e/smoke.mjs`); these tickets are the manual / UAT confirmation.

Test data: two test users on two devices, one salon with 1 chair, one coupon with usage_limit=1, Razorpay TEST mode, admin login, DB read access.

## PAY-1: Forged payment confirmation is rejected (v2/paymentsuccess)
**Priority:** Highest  |  **Labels:** backend payments security  |  **Environment:** UAT, user app or API client (Postman)

**Steps**
1. Log in as a user and create a booking up to the payment screen (POST /v2/createorder) but do NOT pay. Note razorpay_order_id.
2. POST /user/app/v2/paymentsuccess with that razorpay_order_id, razorpay_payment_id='pay_fake123', razorpay_signature='fake'.
3. Open the booking in My Bookings / admin panel.

**Expected**
- Request is refused (HTTP 400, message 'Payment could not be verified').
- Booking stays pending / unpaid. Salon wallet and the user's booking count do not change.

## PAY-2: Genuine payment still confirms the booking (regression)
**Priority:** Highest  |  **Labels:** backend payments regression  |  **Environment:** UAT, user app, Razorpay test mode

**Steps**
1. Book any salon service and pay with a Razorpay TEST card/UPI.
2. Wait for the booking confirmation screen.

**Expected**
- Confirmation screen shows booking code (GLU-<id>) and 4-digit service PIN exactly as before.
- Booking shows as booked/paid. Push + WhatsApp confirmation arrive once (not twice).

## PAY-3: App callback and webhook finish a booking identically, exactly once
**Priority:** High  |  **Labels:** backend payments  |  **Environment:** UAT, Razorpay test mode

**Steps**
1. Pay a booking normally. Check the salon wallet (Store.wallet_remaining), the user's paid_booking_count and the salon total_booking_count in DB/admin.
2. Repeat with the app killed right after paying so only the webhook finalises the booking.
3. Re-send the same webhook event from the Razorpay dashboard.

**Expected**
- In both cases: salon wallet credited with the booking amount exactly once; paid_booking_count +1; total_booking_count +1.
- Re-sent webhook is acknowledged (HTTP 200 'duplicate') and changes nothing.

**Notes:** Behaviour change: the app callback path previously skipped the wallet credit and counters. Please confirm numbers with product.

## PAY-4: Webhook retries on failure and ignores duplicates
**Priority:** High  |  **Labels:** backend payments webhook  |  **Environment:** UAT (needs DB access to simulate a failure)

**Steps**
1. Send a payment.captured webhook with a valid signature while the DB is briefly unavailable (or use a handler error).
2. Check payment_webhook_events: the row should be status=failed. Razorpay (or you) re-deliver the same event id.
3. Send an event with an invalid signature; send one with no signature header.

**Expected**
- Failed processing answers HTTP 500 so Razorpay retries; the retry succeeds and the row becomes processed (attempts=2).
- Duplicate of a processed event answers 200 'duplicate' without running again.
- Bad or missing signature answers 400. Missing RZ_WEBHOOK_SECRET answers 503.

## PAY-5: Lost payments are recovered by the reconciliation sweep
**Priority:** High  |  **Labels:** backend payments reconciliation  |  **Environment:** UAT, Razorpay test mode

**Steps**
1. Pay a booking, then block the webhook and kill the app before it calls paymentsuccess (or pay after the 5-minute hold).
2. Wait up to 15 minutes for the 'payment-reconciliation' cron (check logs for '[Cron] Payment reconciliation').
3. Repeat for a wallet top-up that was paid but never confirmed by the app.

**Expected**
- Booking becomes paid and confirmed (or, if the slot was meanwhile taken, stays cancelled + paid so admin can refund).
- Wallet top-up is credited once. Running the sweep again changes nothing.

## PAY-6: Payment landing after the 5-minute hold
**Priority:** Medium  |  **Labels:** backend payments booking  |  **Environment:** UAT

**Steps**
1. Create an order, wait >5 minutes so it auto-cancels, then complete the payment (use the Razorpay test dashboard).
2. Case A: slot still free. Case B: another user booked that slot in the meantime.

**Expected**
- A: booking is re-booked and confirmed. B: booking stays cancelled with payment_status=success, visible in admin so a refund can be issued; the user gets the 'slot no longer available, we will refund you' message.

## PAY-7: Idempotency-Key on /v2/createorder
**Priority:** Medium  |  **Labels:** backend payments api  |  **Environment:** UAT, API client

**Steps**
1. POST /user/app/v2/createorder with header Idempotency-Key: retry-key-123456 and a valid body.
2. Send the identical request again with the same key (simulate a timeout retry).
3. Send the request without the header twice.

**Expected**
- Same key returns the same order_id and razorpay_order_id; only one appointment exists.
- Without the header behaviour is unchanged (two separate orders).

## WAL-1: Wallet top-up requires a real captured payment
**Priority:** Highest  |  **Labels:** backend wallet security  |  **Environment:** UAT, API client

**Steps**
1. POST /user/app/addwallet with amount=100000 and a made-up response {razorpay_order_id, razorpay_payment_id, razorpay_signature}.
2. Check the user's wallet and wallet transactions.

**Expected**
- Request refused (HTTP 400). Wallet balance and transaction list unchanged.

## WAL-2: Wallet top-up credits the paid amount once (regression)
**Priority:** High  |  **Labels:** backend wallet regression  |  **Environment:** UAT, user app, Razorpay test mode

**Steps**
1. Profile > Wallet > add money (e.g. 250) and pay with a test card.
2. Replay the same addwallet request a second time.

**Expected**
- Wallet increases by exactly the amount actually paid (even if the request body says another amount).
- A 'credit' transaction appears once. Replay does not credit again; app shows success.

## WAL-3: Concurrent wallet use never goes negative or loses money
**Priority:** High  |  **Labels:** backend wallet concurrency  |  **Environment:** UAT / staging, load script (k6 or parallel curl)

**Steps**
1. Give a user a wallet of 100. Fire 30 parallel requests that each spend 10 from the wallet (legacy /createorder with is_wallet=true, or admin refund credits for the credit side).
2. Fire 50 parallel credits of 1.25.

**Expected**
- Exactly 10 debits succeed, balance ends at 0, never negative. Credits end at exactly +62.50 (paise kept, no rounding loss).

**Notes:** Automated equivalent exists (pnpm test wallet.test.mjs); this ticket is the UAT confirmation.

## WAL-4: Admin payout cannot overdraw a salon wallet
**Priority:** Medium  |  **Labels:** backend wallet admin  |  **Environment:** UAT, admin panel

**Steps**
1. Add a payout for a salon larger than its wallet_remaining.
2. Add a valid payout; add two payouts at the same time.

**Expected**
- Oversized payout refused ('Amount exceeds wallet balance') and the balance is NOT changed (before: it was saved negative).
- Valid payout reduces the balance and writes one wallet log with correct before/after. Concurrent payouts never overdraw.

## WAL-5: Partner cannot edit its own wallet balance
**Priority:** High  |  **Labels:** backend security partner  |  **Environment:** UAT, partner app / API client

**Steps**
1. As a partner call POST /partner/app/updateStore (and /v2/updatestore) including wallet_remaining=999999.

**Expected**
- Request is accepted for other fields but wallet_remaining in DB is unchanged.

## WAL-6: Refund to wallet credits atomically
**Priority:** Medium  |  **Labels:** backend wallet refunds  |  **Environment:** UAT, admin panel

**Steps**
1. Pay a booking with wallet-refundable flow, cancel it, then refund from admin (wallet method). Double-click the refund button.

**Expected**
- Wallet credited once with a ledger row 'Refund for booking #id'; second click says 'Booking is already refunded'.

## BKG-1: Slot capacity cannot be exceeded under simultaneous bookings
**Priority:** Highest  |  **Labels:** backend booking concurrency  |  **Environment:** UAT / staging, load script

**Steps**
1. Pick a salon slot with 1 chair free on a date. From 10-20 different users, POST /v2/createorder for that same slot and date at the same moment.

**Expected**
- Exactly 1 order is created; all others get 'Selected slot is fully booked'. Repeat with a 3-chair salon: exactly 3 succeed.

**Notes:** Automated equivalent: bookingGuards.test.mjs.

## BKG-2: Single-use coupon cannot be used on several pending orders
**Priority:** High  |  **Labels:** backend booking coupons  |  **Environment:** UAT

**Steps**
1. Take a coupon with usage_limit=1. As one user, create 5 orders with it at once (do not pay), then pay them all.
2. Create an order with the coupon, let it expire (5 min) without paying, then create a new one.

**Expected**
- Only one order is accepted; the rest fail with 'Coupon usage limit exceeded'.
- After the unpaid order expires, the coupon is usable again.

## BKG-3: Coupon with usage_limit above 1 is enforced; real redemptions survive expiry
**Priority:** Medium  |  **Labels:** backend booking coupons  |  **Environment:** UAT

**Steps**
1. Coupon with usage_limit=2: pay two bookings with it, then try a third.
2. With a used coupon, create another order with it and let it expire; check UsedCoupons for that user.

**Expected**
- Third attempt is refused. The earlier real redemptions are not deleted when an unpaid order expires (before: the coupon became reusable).

## BKG-4: Pending-booking expiry job does not cancel a booking that was just paid
**Priority:** Medium  |  **Labels:** backend booking cron  |  **Environment:** UAT, logs

**Steps**
1. Create orders and pay one at about the 5-minute mark while the 2-minute expiry job runs.
2. Check '[Cron] Released N expired pending appointment(s)' logs and the paid booking.

**Expected**
- Unpaid >5 min orders become cancelled/failed; the paid booking stays booked.

## BKG-5: createorder response is unchanged for the app (regression)
**Priority:** Highest  |  **Labels:** backend booking regression  |  **Environment:** UAT, user app

**Steps**
1. Book with services, with a combo, for a guest, with and without a coupon, with and without a slot.

**Expected**
- Same response keys as before (order_id, razorpay_order_id, amount, currency, booking_date, status, pricing{subtotal, coupon_discount, taxable_amount, gst_rate, gst_amount, platform_fee, total}). No new failures.

## LST-1: Favourite hearts are per user (cache leak fixed)
**Priority:** Highest  |  **Labels:** backend cache favourites  |  **Environment:** UAT, two test accounts on two devices

**Steps**
1. User A favourites salon X. Immediately open Home on user B at the same location (within 2 minutes).
2. Repeat with the nearby list, 'salons around you' and Category page. Also test a guest (not logged in).

**Expected**
- User B and guests never see A's heart on X. A still sees it. Toggling a favourite updates the heart for that user only.

## LST-2: Salon list correctness: radius, count, filters, pagination
**Priority:** High  |  **Labels:** backend lists regression  |  **Environment:** UAT, user app

**Steps**
1. Open Home near a known salon. Apply Rating 4.0+, Offers, Sort, distance 2/5 km in Filters; scroll to load more pages.
2. Compare 'N salons around you' with the number of cards actually reachable.

**Expected**
- Salons outside the radius never show. The count equals the sum of all pages. Filters and sorting give correct results. Salons with many services show their full service list (no cut-off).

## LST-3: Search results are always fresh and ask-for-limit is capped
**Priority:** Low  |  **Labels:** backend lists  |  **Environment:** UAT, API client

**Steps**
1. Search salons by text (GET /v2/get-all-stores?search=...); then POST /v2/store/nearby with limit=500.

**Expected**
- Search returns current data (not cached). Nearby never returns more than 50 per page.

## LST-4: Home loads fast under cold cache bursts
**Priority:** Medium  |  **Labels:** backend performance  |  **Environment:** Staging, load script

**Steps**
1. Flush Redis. Send 200 parallel requests for Home nearby list at the same location.

**Expected**
- All succeed; MySQL runs the list query once per distinct key (check slow-query/general log), not once per request.

## AUT-1: Account changes take effect immediately despite the auth cache
**Priority:** High  |  **Labels:** backend auth regression  |  **Environment:** UAT

**Steps**
1. Log in, call any authenticated API. Admin terminates/deactivates that user. Call the API again within 20 seconds.
2. Change profile fields, top up the wallet, complete a booking and re-check profile/wallet right after each.

**Expected**
- Terminated user is rejected on the next call (not after 20 s). Profile, wallet and booking counts always show the new value immediately.

## AUT-2: Heartbeat and analytics sessions still behave
**Priority:** Medium  |  **Labels:** backend analytics  |  **Environment:** UAT, user app, admin analytics page

**Steps**
1. Keep the app in the foreground 5 minutes, background it, return after 1 min, then after 10 min.
2. Check User Analytics sessions and 'active users now'.

**Expected**
- One session while foreground; backgrounding closes it; returning within 5 min continues sessions correctly, after >5 min a new one starts. 'Active now' counts remain real-time. DB session row refreshes at most about every 90 s.

## INF-1: Database indexes applied and queries use them
**Priority:** High  |  **Labels:** backend database  |  **Environment:** UAT DB

**Steps**
1. Run 'SHOW INDEX' on UserSession, appointments, Favourites, Reviews, StoreServices, PartnerAddress. Run EXPLAIN on: session lookup by token, appointment by razorpay_id, my bookings, slot occupancy count, pending-expiry query.
2. Run the migrations twice; run migrate:down then up in a copy.

**Expected**
- All 22 indexes exist (idx_user_session_token, idx_appt_razorpay, ...). EXPLAIN shows them used. Migration is re-runnable. No lock/outage during creation.

**Notes:** Check for duplicates of indexes that already existed under other names.

## INF-2: Background queue and worker
**Priority:** High  |  **Labels:** backend queue  |  **Environment:** UAT with the worker service running

**Steps**
1. Set QUEUE_MODE=queue on the app. Complete a booking and watch worker logs. Stop Redis briefly and book.
2. Stop the worker, book, start the worker. Deploy a worker restart (SIGTERM) mid-job.

**Expected**
- Confirmation push and WhatsApp arrive once via the worker. With Redis down the confirmations still send inline. Jobs queued while the worker was down run when it returns. Graceful shutdown finishes running jobs.

## INF-3: Cron jobs run once with several API instances
**Priority:** Medium  |  **Labels:** backend cron  |  **Environment:** Staging with 2+ API containers

**Steps**
1. Run two API instances. Wait for the 2-minute expiry job, the 8:30 PM invoice job (or trigger it) and the monthly report.
2. Set RUN_CRON=false on one instance.

**Expected**
- Each job runs on exactly one instance per tick (no duplicate WhatsApp/invoice messages). RUN_CRON=false keeps that instance silent.

## INF-4: Daily partner invoices via queue
**Priority:** Medium  |  **Labels:** backend queue invoices  |  **Environment:** UAT worker, WhatsApp test partner

**Steps**
1. With QUEUE_MODE=queue trigger the daily invoice cron for a partner with bookings.
2. Trigger it twice for the same date.

**Expected**
- PDF is generated by the worker (one at a time) and sent once; the second trigger does not send a duplicate.

## INF-5: DB pool settings and read replica (optional)
**Priority:** Low  |  **Labels:** backend database infra  |  **Environment:** Staging

**Steps**
1. Set DB_POOL_MAX, then DB_READ_HOST to a replica; run Home/list traffic. Then point DB_READ_HOST at an unreachable host.

**Expected**
- Pool follows the env values. List reads hit the replica (check replica query log); bookings/wallet stay on the primary. With the replica down, lists fall back to the primary with a warning, no errors for users.

## INF-6: GROUP_CONCAT truncation fixed for salons with many services
**Priority:** Low  |  **Labels:** backend database  |  **Environment:** UAT

**Steps**
1. Find or create a salon with 40+ services; open it in Home list and salon detail.

**Expected**
- Service list/offer badge reflects all services (not cut off at about 1 KB).

## REG-1: Mobile app smoke regression after backend deploy
**Priority:** Highest  |  **Labels:** regression app  |  **Environment:** UAT, Android + iOS build

**Steps**
1. Login (OTP/Google/Apple), browse Home, search, filters, open salon, favourite/unfavourite, book (wallet, coupon, guest), pay, view My Bookings, cancel/refund request, wallet top-up, notifications, profile edit.

**Expected**
- Every flow works with no new errors or changed screens; response times equal or better.
