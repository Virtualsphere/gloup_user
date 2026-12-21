# TaskSphere tickets (Gloup Testing list)

Each ticket: **Title**, **Priority**, **Description** (paste into the description box), **Subtasks** (add one by one; each is one test step).
Suggested status: Backlog. PAY-1 is already created as #72.

---

## Forged payment confirmation is rejected (v2/paymentsuccess)
**Ticket ref:** PAY-1  
**Priority:** Urgent  
**Status:** Backlog

**Description**
```
Environment: UAT, user app or API client (Postman)

Acceptance criteria:
- Request is refused (HTTP 400, message 'Payment could not be verified').
- Booking stays pending / unpaid. Salon wallet and the user's booking count do not change.
```

**Subtasks** (priority Normal, assignee: tester)
1. Log in as a user and create a booking up to the payment screen (POST /v2/createorder) but do NOT pay. Note razorpay_order_id.
2. POST /user/app/v2/paymentsuccess with that razorpay_order_id, razorpay_payment_id='pay_fake123', razorpay_signature='fake'.
3. Open the booking in My Bookings / admin panel.

---

## Genuine payment still confirms the booking (regression)
**Ticket ref:** PAY-2  
**Priority:** Urgent  
**Status:** Backlog

**Description**
```
Environment: UAT, user app, Razorpay test mode

Acceptance criteria:
- Confirmation screen shows booking code (GLU-<id>) and 4-digit service PIN exactly as before.
- Booking shows as booked/paid. Push + WhatsApp confirmation arrive once (not twice).
```

**Subtasks** (priority Normal, assignee: tester)
1. Book any salon service and pay with a Razorpay TEST card/UPI.
2. Wait for the booking confirmation screen.

---

## App callback and webhook finish a booking identically, exactly once
**Ticket ref:** PAY-3  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT, Razorpay test mode

Acceptance criteria:
- In both cases: salon wallet credited with the booking amount exactly once; paid_booking_count +1; total_booking_count +1.
- Re-sent webhook is acknowledged (HTTP 200 'duplicate') and changes nothing.

Note: Behaviour change: the app callback path previously skipped the wallet credit and counters. Please confirm numbers with product.
```

**Subtasks** (priority Normal, assignee: tester)
1. Pay a booking normally. Check the salon wallet (Store.wallet_remaining), the user's paid_booking_count and the salon total_booking_count in DB/admin.
2. Repeat with the app killed right after paying so only the webhook finalises the booking.
3. Re-send the same webhook event from the Razorpay dashboard.

---

## Webhook retries on failure and ignores duplicates
**Ticket ref:** PAY-4  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT (needs DB access to simulate a failure)

Acceptance criteria:
- Failed processing answers HTTP 500 so Razorpay retries; the retry succeeds and the row becomes processed (attempts=2).
- Duplicate of a processed event answers 200 'duplicate' without running again.
- Bad or missing signature answers 400. Missing RZ_WEBHOOK_SECRET answers 503.
```

**Subtasks** (priority Normal, assignee: tester)
1. Send a payment.captured webhook with a valid signature while the DB is briefly unavailable (or use a handler error).
2. Check payment_webhook_events: the row should be status=failed. Razorpay (or you) re-deliver the same event id.
3. Send an event with an invalid signature; send one with no signature header.

---

## Lost payments are recovered by the reconciliation sweep
**Ticket ref:** PAY-5  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT, Razorpay test mode

Acceptance criteria:
- Booking becomes paid and confirmed (or, if the slot was meanwhile taken, stays cancelled + paid so admin can refund).
- Wallet top-up is credited once. Running the sweep again changes nothing.
```

**Subtasks** (priority Normal, assignee: tester)
1. Pay a booking, then block the webhook and kill the app before it calls paymentsuccess (or pay after the 5-minute hold).
2. Wait up to 15 minutes for the 'payment-reconciliation' cron (check logs for '[Cron] Payment reconciliation').
3. Repeat for a wallet top-up that was paid but never confirmed by the app.

---

## Payment landing after the 5-minute hold
**Ticket ref:** PAY-6  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT

Acceptance criteria:
- A: booking is re-booked and confirmed. B: booking stays cancelled with payment_status=success, visible in admin so a refund can be issued; the user gets the 'slot no longer available, we will refund you' message.
```

**Subtasks** (priority Normal, assignee: tester)
1. Create an order, wait >5 minutes so it auto-cancels, then complete the payment (use the Razorpay test dashboard).
2. Case A: slot still free. Case B: another user booked that slot in the meantime.

---

## Idempotency-Key on /v2/createorder
**Ticket ref:** PAY-7  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT, API client

Acceptance criteria:
- Same key returns the same order_id and razorpay_order_id; only one appointment exists.
- Without the header behaviour is unchanged (two separate orders).
```

**Subtasks** (priority Normal, assignee: tester)
1. POST /user/app/v2/createorder with header Idempotency-Key: retry-key-123456 and a valid body.
2. Send the identical request again with the same key (simulate a timeout retry).
3. Send the request without the header twice.

---

## Wallet top-up requires a real captured payment
**Ticket ref:** WAL-1  
**Priority:** Urgent  
**Status:** Backlog

**Description**
```
Environment: UAT, API client

Acceptance criteria:
- Request refused (HTTP 400). Wallet balance and transaction list unchanged.
```

**Subtasks** (priority Normal, assignee: tester)
1. POST /user/app/addwallet with amount=100000 and a made-up response {razorpay_order_id, razorpay_payment_id, razorpay_signature}.
2. Check the user's wallet and wallet transactions.

---

## Wallet top-up credits the paid amount once (regression)
**Ticket ref:** WAL-2  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT, user app, Razorpay test mode

Acceptance criteria:
- Wallet increases by exactly the amount actually paid (even if the request body says another amount).
- A 'credit' transaction appears once. Replay does not credit again; app shows success.
```

**Subtasks** (priority Normal, assignee: tester)
1. Profile > Wallet > add money (e.g. 250) and pay with a test card.
2. Replay the same addwallet request a second time.

---

## Concurrent wallet use never goes negative or loses money
**Ticket ref:** WAL-3  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT / staging, load script (k6 or parallel curl)

Acceptance criteria:
- Exactly 10 debits succeed, balance ends at 0, never negative. Credits end at exactly +62.50 (paise kept, no rounding loss).

Note: Automated equivalent exists (pnpm test wallet.test.mjs); this ticket is the UAT confirmation.
```

**Subtasks** (priority Normal, assignee: tester)
1. Give a user a wallet of 100. Fire 30 parallel requests that each spend 10 from the wallet (legacy /createorder with is_wallet=true, or admin refund credits for the credit side).
2. Fire 50 parallel credits of 1.25.

---

## Admin payout cannot overdraw a salon wallet
**Ticket ref:** WAL-4  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT, admin panel

Acceptance criteria:
- Oversized payout refused ('Amount exceeds wallet balance') and the balance is NOT changed (before: it was saved negative).
- Valid payout reduces the balance and writes one wallet log with correct before/after. Concurrent payouts never overdraw.
```

**Subtasks** (priority Normal, assignee: tester)
1. Add a payout for a salon larger than its wallet_remaining.
2. Add a valid payout; add two payouts at the same time.

---

## Partner cannot edit its own wallet balance
**Ticket ref:** WAL-5  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT, partner app / API client

Acceptance criteria:
- Request is accepted for other fields but wallet_remaining in DB is unchanged.
```

**Subtasks** (priority Normal, assignee: tester)
1. As a partner call POST /partner/app/updateStore (and /v2/updatestore) including wallet_remaining=999999.

---

## Refund to wallet credits atomically
**Ticket ref:** WAL-6  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT, admin panel

Acceptance criteria:
- Wallet credited once with a ledger row 'Refund for booking #id'; second click says 'Booking is already refunded'.
```

**Subtasks** (priority Normal, assignee: tester)
1. Pay a booking with wallet-refundable flow, cancel it, then refund from admin (wallet method). Double-click the refund button.

---

## Slot capacity cannot be exceeded under simultaneous bookings
**Ticket ref:** BKG-1  
**Priority:** Urgent  
**Status:** Backlog

**Description**
```
Environment: UAT / staging, load script

Acceptance criteria:
- Exactly 1 order is created; all others get 'Selected slot is fully booked'. Repeat with a 3-chair salon: exactly 3 succeed.

Note: Automated equivalent: bookingGuards.test.mjs.
```

**Subtasks** (priority Normal, assignee: tester)
1. Pick a salon slot with 1 chair free on a date. From 10-20 different users, POST /v2/createorder for that same slot and date at the same moment.

---

## Single-use coupon cannot be used on several pending orders
**Ticket ref:** BKG-2  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT

Acceptance criteria:
- Only one order is accepted; the rest fail with 'Coupon usage limit exceeded'.
- After the unpaid order expires, the coupon is usable again.
```

**Subtasks** (priority Normal, assignee: tester)
1. Take a coupon with usage_limit=1. As one user, create 5 orders with it at once (do not pay), then pay them all.
2. Create an order with the coupon, let it expire (5 min) without paying, then create a new one.

---

## Coupon with usage_limit above 1 is enforced; real redemptions survive expiry
**Ticket ref:** BKG-3  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT

Acceptance criteria:
- Third attempt is refused. The earlier real redemptions are not deleted when an unpaid order expires (before: the coupon became reusable).
```

**Subtasks** (priority Normal, assignee: tester)
1. Coupon with usage_limit=2: pay two bookings with it, then try a third.
2. With a used coupon, create another order with it and let it expire; check UsedCoupons for that user.

---

## Pending-booking expiry job does not cancel a booking that was just paid
**Ticket ref:** BKG-4  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT, logs

Acceptance criteria:
- Unpaid >5 min orders become cancelled/failed; the paid booking stays booked.
```

**Subtasks** (priority Normal, assignee: tester)
1. Create orders and pay one at about the 5-minute mark while the 2-minute expiry job runs.
2. Check '[Cron] Released N expired pending appointment(s)' logs and the paid booking.

---

## createorder response is unchanged for the app (regression)
**Ticket ref:** BKG-5  
**Priority:** Urgent  
**Status:** Backlog

**Description**
```
Environment: UAT, user app

Acceptance criteria:
- Same response keys as before (order_id, razorpay_order_id, amount, currency, booking_date, status, pricing{subtotal, coupon_discount, taxable_amount, gst_rate, gst_amount, platform_fee, total}). No new failures.
```

**Subtasks** (priority Normal, assignee: tester)
1. Book with services, with a combo, for a guest, with and without a coupon, with and without a slot.

---

## Favourite hearts are per user (cache leak fixed)
**Ticket ref:** LST-1  
**Priority:** Urgent  
**Status:** Backlog

**Description**
```
Environment: UAT, two test accounts on two devices

Acceptance criteria:
- User B and guests never see A's heart on X. A still sees it. Toggling a favourite updates the heart for that user only.
```

**Subtasks** (priority Normal, assignee: tester)
1. User A favourites salon X. Immediately open Home on user B at the same location (within 2 minutes).
2. Repeat with the nearby list, 'salons around you' and Category page. Also test a guest (not logged in).

---

## Salon list correctness: radius, count, filters, pagination
**Ticket ref:** LST-2  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT, user app

Acceptance criteria:
- Salons outside the radius never show. The count equals the sum of all pages. Filters and sorting give correct results. Salons with many services show their full service list (no cut-off).
```

**Subtasks** (priority Normal, assignee: tester)
1. Open Home near a known salon. Apply Rating 4.0+, Offers, Sort, distance 2/5 km in Filters; scroll to load more pages.
2. Compare 'N salons around you' with the number of cards actually reachable.

---

## Search results are always fresh and ask-for-limit is capped
**Ticket ref:** LST-3  
**Priority:** Low  
**Status:** Backlog

**Description**
```
Environment: UAT, API client

Acceptance criteria:
- Search returns current data (not cached). Nearby never returns more than 50 per page.
```

**Subtasks** (priority Normal, assignee: tester)
1. Search salons by text (GET /v2/get-all-stores?search=...); then POST /v2/store/nearby with limit=500.

---

## Home loads fast under cold cache bursts
**Ticket ref:** LST-4  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: Staging, load script

Acceptance criteria:
- All succeed; MySQL runs the list query once per distinct key (check slow-query/general log), not once per request.
```

**Subtasks** (priority Normal, assignee: tester)
1. Flush Redis. Send 200 parallel requests for Home nearby list at the same location.

---

## Account changes take effect immediately despite the auth cache
**Ticket ref:** AUT-1  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT

Acceptance criteria:
- Terminated user is rejected on the next call (not after 20 s). Profile, wallet and booking counts always show the new value immediately.
```

**Subtasks** (priority Normal, assignee: tester)
1. Log in, call any authenticated API. Admin terminates/deactivates that user. Call the API again within 20 seconds.
2. Change profile fields, top up the wallet, complete a booking and re-check profile/wallet right after each.

---

## Heartbeat and analytics sessions still behave
**Ticket ref:** AUT-2  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT, user app, admin analytics page

Acceptance criteria:
- One session while foreground; backgrounding closes it; returning within 5 min continues sessions correctly, after >5 min a new one starts. 'Active now' counts remain real-time. DB session row refreshes at most about every 90 s.
```

**Subtasks** (priority Normal, assignee: tester)
1. Keep the app in the foreground 5 minutes, background it, return after 1 min, then after 10 min.
2. Check User Analytics sessions and 'active users now'.

---

## Database indexes applied and queries use them
**Ticket ref:** INF-1  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT DB

Acceptance criteria:
- All 22 indexes exist (idx_user_session_token, idx_appt_razorpay, ...). EXPLAIN shows them used. Migration is re-runnable. No lock/outage during creation.

Note: Check for duplicates of indexes that already existed under other names.
```

**Subtasks** (priority Normal, assignee: tester)
1. Run 'SHOW INDEX' on UserSession, appointments, Favourites, Reviews, StoreServices, PartnerAddress. Run EXPLAIN on: session lookup by token, appointment by razorpay_id, my bookings, slot occupancy count, pending-expiry query.
2. Run the migrations twice; run migrate:down then up in a copy.

---

## Background queue and worker
**Ticket ref:** INF-2  
**Priority:** High  
**Status:** Backlog

**Description**
```
Environment: UAT with the worker service running

Acceptance criteria:
- Confirmation push and WhatsApp arrive once via the worker. With Redis down the confirmations still send inline. Jobs queued while the worker was down run when it returns. Graceful shutdown finishes running jobs.
```

**Subtasks** (priority Normal, assignee: tester)
1. Set QUEUE_MODE=queue on the app. Complete a booking and watch worker logs. Stop Redis briefly and book.
2. Stop the worker, book, start the worker. Deploy a worker restart (SIGTERM) mid-job.

---

## Cron jobs run once with several API instances
**Ticket ref:** INF-3  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: Staging with 2+ API containers

Acceptance criteria:
- Each job runs on exactly one instance per tick (no duplicate WhatsApp/invoice messages). RUN_CRON=false keeps that instance silent.
```

**Subtasks** (priority Normal, assignee: tester)
1. Run two API instances. Wait for the 2-minute expiry job, the 8:30 PM invoice job (or trigger it) and the monthly report.
2. Set RUN_CRON=false on one instance.

---

## Daily partner invoices via queue
**Ticket ref:** INF-4  
**Priority:** Normal  
**Status:** Backlog

**Description**
```
Environment: UAT worker, WhatsApp test partner

Acceptance criteria:
- PDF is generated by the worker (one at a time) and sent once; the second trigger does not send a duplicate.
```

**Subtasks** (priority Normal, assignee: tester)
1. With QUEUE_MODE=queue trigger the daily invoice cron for a partner with bookings.
2. Trigger it twice for the same date.

---

## DB pool settings and read replica (optional)
**Ticket ref:** INF-5  
**Priority:** Low  
**Status:** Backlog

**Description**
```
Environment: Staging

Acceptance criteria:
- Pool follows the env values. List reads hit the replica (check replica query log); bookings/wallet stay on the primary. With the replica down, lists fall back to the primary with a warning, no errors for users.
```

**Subtasks** (priority Normal, assignee: tester)
1. Set DB_POOL_MAX, then DB_READ_HOST to a replica; run Home/list traffic. Then point DB_READ_HOST at an unreachable host.

---

## GROUP_CONCAT truncation fixed for salons with many services
**Ticket ref:** INF-6  
**Priority:** Low  
**Status:** Backlog

**Description**
```
Environment: UAT

Acceptance criteria:
- Service list/offer badge reflects all services (not cut off at about 1 KB).
```

**Subtasks** (priority Normal, assignee: tester)
1. Find or create a salon with 40+ services; open it in Home list and salon detail.

---

## Mobile app smoke regression after backend deploy
**Ticket ref:** REG-1  
**Priority:** Urgent  
**Status:** Backlog

**Description**
```
Environment: UAT, Android + iOS build

Acceptance criteria:
- Every flow works with no new errors or changed screens; response times equal or better.
```

**Subtasks** (priority Normal, assignee: tester)
1. Login (OTP/Google/Apple), browse Home, search, filters, open salon, favourite/unfavourite, book (wallet, coupon, guest), pay, view My Bookings, cancel/refund request, wallet top-up, notifications, profile edit.
