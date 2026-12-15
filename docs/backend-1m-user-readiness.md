# Gloup backend: what to fix before 1 million users

Audit of `Gloup-Test-Backend` (branch `uat`, commit `cfbb724` and later), read on 2026-12-01.

**How this was done:** a read-through of `app.js`, config, Docker/compose, auth, the user/partner/admin
controllers, the DB controllers, models, migrations, cron jobs and the payment webhook. I did **not**
run load tests, `EXPLAIN` on real data, or look at production metrics, so every finding below is
"what the code does", not "what production measured". Section 8 lists what to measure first.

**Hard rule for every change in this document:** the mobile app must not notice. Same URLs, same
request fields, same response JSON shapes, same status codes, same header names. Section 2 is the
contract-freeze checklist; each item below says *Frontend impact*.

---

## 1. The load we are planning for

Assumptions (change them if the business numbers differ):

| Input | Value | Why |
|---|---|---|
| Registered users | 1,000,000 | the target |
| Daily active users | 200,000 (20%) | typical for a booking app |
| Peak concurrent app users | ~50,000 | 25% of DAU in the evening window |
| Heartbeat | every ~27 s per foreground user | `appUsageTracker.js` header comment |
| Peak API rate | ~5,000 to 8,000 req/s | heartbeat alone is ~1,850 req/s; Home/list/search on top |
| Bookings | ~20,000 per day, bursts of ~50/s | weekend and festive peaks |

Today's shape: **one Node process (plus Docker), one MySQL container, one Redis container, all
on one host**, with cron jobs, PDF rendering and the admin panel's heavy reports living inside the
same process as the user API.

The honest verdict: it is fine for thousands of users. At 1M it will fail on the database first,
then on the single process, and it has correctness bugs (wallet, slots, cache) that get worse with
concurrency, not better.

---

## 2. Contract freeze (what we must never change)

Treat the Flutter app and the partner/admin apps as already shipped and un-updatable:

1. Do not rename or remove any route under `/user`, `/partner`, `/admin` (including `/v2/*` and the
   un-versioned legacy ones the old app builds still call).
2. Do not change request field names, types, or which fields are required.
3. Do not change response keys, nesting or types (e.g. `pagination.totalRecords`, `offerBadge`,
   `dynamicServices`, `isFavorite`, `{status, data}` vs `{success, data}` wrappers: both exist today).
4. Do not change HTTP status codes or error message strings the apps branch on (for example the
   401 behaviour for expired sessions and the 429 body in the rate limiter).
5. Keep header names: `userauth`, `partnertoken`, `adminauth`, `Authorization`, `X-Platform`,
   `X-App-Version`.
6. Keep the Razorpay webhook path `/user/webhook/razorpay` and its raw-body handling.
7. Any new column must be nullable or defaulted; migrations must be additive; destructive changes
   only in a later release after the old apps are gone.

Everything below is internal: queries, caching, infrastructure, background work, security hygiene.

---

## 3. Findings, ranked

Severity: **P0** = data loss, money loss or a security hole that exists today.
**P1** = will break or badly degrade before 1M users. **P2** = needed for operating it safely.

### P0: fix before anything else

#### P0-1. Private keys and secrets are in the repository
- `src/core/utils/AuthKey_3L95Q89942.p8` and `config/SubscriptionKey_7626U4WMJ6.p8` (Apple private
  keys) are **tracked in git** since the initial commit (`f7c33f2`).
- `config/config.js:57-67` hard-codes `messagingKey`, `paymentGatewaySecret`, `passwordSecret`,
  `jwtClientSecret`, `jwtAdminSecret`, `jwtEmailSecret` as string literals.
- `docker-compose.yml` commits the MySQL root password (`MYSQL_ROOT_PASSWORD`, `DB_PASSWORD`),
  Apple `KEY_ID`/`TEAM_ID`, and Grafana `admin/admin`.
- Removing the files is not enough: the history still has them.
- **Fix:** rotate every one of these now (Apple keys, JWT/AES secrets, DB password, gateway and
  messaging keys, Grafana). Move to a secrets manager (or at minimum untracked env files on the
  server). Purge history with `git filter-repo` after rotating. Delete the unused literals in
  `config.js`; `jwt.js` already reads the real values from `process.env`.
- **Frontend impact:** none, **except** rotating the user JWT/AES secrets logs everyone out once.
  Schedule it, or support the old and new secret side by side for one session lifetime.

#### P0-2. Wallet balance can be lost or corrupted
- `userDbController.js:1862` `updatewallet` does `User.update({ wallet: parseInt(data) })`: the
  caller reads the balance, computes in JS, and writes the result back. Two concurrent requests
  (double tap, retry, webhook plus app callback) overwrite each other, so money disappears or
  appears. `parseInt` also truncates any paise to a whole rupee.
- **Fix:** change to an atomic `UPDATE User SET wallet = wallet - :amt WHERE id = :id AND wallet >= :amt`
  and check `affectedRows`; write the ledger row (`WalletLogs`) in the same transaction. The
  column is already `DECIMAL(19,4)`; the `parseInt` is what throws the paise away, so stop calling it.
- **Frontend impact:** none; the API returns the same wallet number.

#### P0-3. Slots and coupons can be over-booked (race conditions)
- `appmiddleware.js` `createOrderV2` (~lines 1450 to 1500) checks `countOccupyingAppointmentsForSlot`
  and then inserts later: check-then-act with no lock. Under concurrent bookings, one slot sells
  past capacity. The coupon usage-limit check (`getCouponUsageCountv2` then insert) has the same
  flaw, so a "one per user" coupon can be used twice. Only one place in the whole code base uses a
  row lock (`AdminDbController.js:6981`).
- **Fix:** do the capacity check inside the booking transaction with `SELECT ... FOR UPDATE` on the
  slot (store, slot, date) row or a per-slot Redis lock; add a unique key on
  (user_id, coupon_id) where limit = 1; make the insert idempotent with a client-supplied order key.
- **Frontend impact:** none; a rare, correct "slot is fully booked" error replaces silent overbooking.

#### P0-4. Cached lists leak one user's favourites to others
- `getNearbyStoresv2` (`userDbController.js:2576`, set at `:2796`) and `getAllSalons` (`:3034`)
  cache the **whole response for 120 s** under a key with no user id, but the SQL joins
  `Favourites ... F.user_id = :user_id` to produce `isFavorite`. User B can receive the hearts of
  user A for two minutes. Visible bug today, and it gets more frequent as traffic grows.
- **Fix:** cache the shared list without `isFavorite`; then overlay it per request with one query
  (or a Redis set `fav:{userId}`) for just the returned store ids.
- **Frontend impact:** none; same fields, now correct.

#### P0-5. Sensitive data in logs
- `userauthcontroller.js:100` and `:125` do `console.log(..., req)` on Google/Apple login: the whole
  request object, including the `userauth`/Apple tokens and headers. `authmiddleware.js:25` logs
  the OTP login body (phone numbers). There are 632 `console.log` calls under `src/`.
- **Fix:** remove those two request dumps immediately; replace `console.log` with a structured
  logger (see P2-2) that redacts `userauth`, `Authorization`, phone, email, OTP.
- **Frontend impact:** none.

### P1: will fail at scale

#### P1-1. The database does all the work, and the hot tables have no indexes
- Explicit indexes exist on only a handful of tables (`UserAppSessions`, `UserEvents`,
  `UserLocations`, `Languages`, `StoreLanguages`, `PartnerAddress.location`). None are declared in
  the models for `appointments`, `appointment_items`, `Store`, `StoreServices`, `Reviews`,
  `Favourites`, `Slots`, `Payments`, `WalletLogs`, `OtpLogs`, `NotificationLogs`,
  `user_transaction_logs`, `UsedCoupons`.
- `UserSession.token` is `TEXT` with **no index** (`User.js:163-211`). On a Redis miss
  (`findsession`, `userDbController.js:294`) this is a full table scan; sessions are never purged,
  so the table grows forever.
- **Fix (additive, online):** add indexes via new migrations, verified with `EXPLAIN` first. Likely set:
  - `UserSession(token(64))` or better a SHA-256 `token_hash CHAR(64)` column, `(user_id, status)`
  - `Store(status, completion_status, store_type)`
  - `StoreServices(store_id, status)`, `(service_category, status)`
  - `Reviews(store_id, status)`, `Favourites(user_id, status, store_id)`, `(store_id)`
  - `appointments(user_id, status, booking_date)`, `(store_id, booking_date, status)`, `(slot_id, booking_date)`
  - `Slots(store_id)`, `WalletLogs(user_id, created_at)`, `OtpLogs(user_id, created_at)`, `UsedCoupons(user_id, coupon_id)`
- Use `ALGORITHM=INPLACE, LOCK=NONE` and run them in a quiet window on a copy first.
- **Frontend impact:** none.

#### P1-2. Every authenticated request costs a DB read; heartbeats add DB writes
- `verifyuser` (`authmiddleware.js:367`) does: Redis session lookup, AES decrypt, JWT verify, then
  `checkUserIdExists` (`userDbController.js:314`): a `SELECT *` of the whole `User` row. That is
  **one MySQL query per API call** for every call in the app.
- `/user/app/v2/heartbeat` (every ~27 s per user) then runs `UPDATE UserAppSessions` and sometimes
  `INSERT` (`appUsageTracker.js:151-181`). At 50k concurrent users that is roughly **1,850 user
  selects per second plus 1,850 writes per second** just to say "still here".
- **Fix:**
  - Cache the user (id, status, paid_booking_count, wallet-independent fields) in Redis for 30 to 60 s,
    invalidated on profile/status change. Select only needed columns.
  - Heartbeat: write to Redis only (`SET presence:{userId}` with a 90 s TTL, plus a sorted set for
    "active now"), and flush session boundaries to MySQL in a batch every minute from a worker.
    `presenceService.js` already uses Redis pub/sub, so extend that.
  - Screen/app events: push to a Redis list or queue and bulk-insert (`bulkCreate`) in batches, instead
    of one `INSERT` per tap.
- **Frontend impact:** none; same endpoints, same 200 responses.

#### P1-3. One Node process, and the in-process pieces block scaling out
- `app.js` runs one process: `docker-compose` has a single `app` service, `pm2` is in dependencies but
  not clustering. Node uses one CPU core; the `bcrypt`, `sharp`, AES and JSON work all share it.
- Things that **break the moment you run two or more instances**:
  - **Cron jobs run in every instance** (`helperfunctions.js:101-260`): with N instances the expiry job,
    the daily 8:30 PM invoice send, and the monthly WhatsApp reports run N times, and customers get
    duplicate messages.
  - **SSE admin stream** (`sseManager.js`) keeps clients in a per-process `Set`; a new booking raised
    on instance A never reaches an admin connected to instance B (only the presence stats use Redis).
  - **In-memory dedupe** `recentScreens` in `appUsageTracker.js`, and the `express-rate-limit` memory
    store: each instance counts separately.
  - **Migrations on boot** (`setup.js`) and `connection.sync()` run on every instance start.
- **Fix:** stateless API containers behind a load balancer (3 or more instances, 2 vCPU each to start);
  split roles into `api`, `worker` and `scheduler` entrypoints from the same image; run cron only in
  the scheduler (or use a Redis lock such as `SET NX PX`); fan SSE events out through Redis pub/sub like
  presence already does; use a Redis rate-limit store; run migrations once as a deploy step, not in
  every container.
- **Frontend impact:** none.

#### P1-4. Database connections and single point of failure
- `connection.js` sets a pool of `max: 50` per process. Three instances is 150 connections; MySQL's
  default `max_connections` is 151. With no read replica, reports, search and bookings all queue on
  one primary.
- MySQL runs as a container with a host volume (`db_data`), **no replica, no automated failover, no
  tested restore**; backups are a single `sql_backup/` file in the repo.
- **Fix:** managed MySQL (Cloud SQL / RDS / equivalent) with automated backups, point-in-time recovery
  and a read replica. Route read-only endpoints (lists, search, categories, banners, reviews) to the
  replica through a second Sequelize instance; keep bookings, wallet and auth on the primary. Put
  ProxySQL or the provider's proxy in front and size pools to the instance count.
- **Frontend impact:** none. Replica lag only affects read-after-write on a few screens; keep those
  on the primary.

#### P1-5. The "nearby salons" queries are heavy and the cache is too weak
- `getNearbyStoresv2` and `getAllSalons` compute `ST_Distance_Sphere` per row, then
  `GROUP_CONCAT`/`JSON_OBJECT` the whole service list into one string per store, then run a second
  `COUNT` query. MySQL cannot use the spatial index for `ST_Distance_Sphere` ordering, so the index
  at `Partner.js:287` helps little. `GROUP_CONCAT` truncates at `group_concat_max_len` (1024 by
  default), which silently cuts `servicesList` for salons with many services.
- Cache key uses coordinates rounded to 3 decimals (about 110 m), so every distinct block of the city
  is a separate entry; TTL is 120 s.
- **Fix:**
  - Prefilter with a bounding box (`MBRContains` against the spatial index), then compute exact
    distance only for those rows.
  - Precompute per-store aggregates (rating avg/count, min price, offer flag, service list JSON) in a
    `store_summary` table or Redis hash, refreshed when reviews/services change. Lists then read one
    row per store.
  - Raise `group_concat_max_len` or stop using `GROUP_CONCAT` once the summary exists.
  - Geohash cache keys (precision ~1 km) for the shared list; cache per-user overlays separately (P0-4).
  - Add a `LIMIT` cap and a max page depth.
- **Frontend impact:** none, as long as `servicesList`, `offerBadge`, `pagination` keep their shape.

#### P1-6. Slow work runs inside the request or the API process
- Booking confirmation awaits push and WhatsApp sends inline (`appmiddleware.js:1679-1680`,
  `1904-1905`); OTP SMS is awaited in `otp_login`. A slow provider holds a DB connection and a
  request slot.
- Invoice and report PDFs launch **Puppeteer/Chromium** in the API container
  (`generateInvoicePDF.js:472`, `generateMonthlyInvoicePDF.js:407`, `generatePDF.js:148`). The daily
  invoice loop does this per partner, sequentially, in the same process that serves users. One batch
  can eat memory and CPU for minutes. The image installs Chromium just for this.
- **Fix:** put notifications, WhatsApp, PDF generation and image processing on a queue (BullMQ on
  Redis is the smallest step) with retries, backoff and a dead-letter list; run them in a separate
  `worker` container. The API enqueues and returns immediately.
- **Frontend impact:** none; the user-visible response is unchanged, side effects become async.

#### P1-7. Payments: webhook and callback reliability
- `webhookController.js:25-110` returns **HTTP 200 even when processing throws** ("to prevent
  retrying endlessly"), so a transient DB error means a captured payment is never finalised and
  Razorpay will not retry. The signature check uses `!==` (not timing-safe). No event-id idempotency
  table was found; the same event delivered twice relies on per-handler status checks.
- Order creation (`createOrderV2`) has no idempotency key, so a retry after a timeout can create a
  second pending appointment.
- **Fix:** store each webhook event id first (unique key) and process from a queue; return 5xx on
  transient failures so Razorpay retries; use `crypto.timingSafeEqual`; add a reconciliation job
  that compares Razorpay captures with appointments hourly; accept an optional `Idempotency-Key`
  header (ignored by old apps) on order creation.
- **Frontend impact:** none.

### P2: operate it safely

#### P2-1. Authentication hardening
- The user JWT has **no expiry** (`jwt.js:14`, `expiresIn` is commented out); the Redis session TTL is
  30 days and sessions are not re-checked beyond that, so a leaked token works for a month.
  `UserSession.token` stores an AES-encrypted JWT; the lookup key is the same blob.
- `authmiddleware.js:46` special-cases test phones `9876543210` / `9876543211`: confirm that path
  cannot be reached on production (guard it with `APP_ENV !== 'production'`).
- **Fix:** keep the token formats and header unchanged for compatibility; shorten server-side session
  TTL with sliding renewal, add `token_hash` lookups, revoke on logout/password change, and remove or
  guard the test-phone bypass.
- **Frontend impact:** none if renewal is sliding; sessions simply stop being immortal.

#### P2-2. Logging, metrics and alerting
- `lib/logger.js` only adds a file transport when `APP_NAME === 'production'`: `APP_NAME` is the app's
  name, not the environment, so in practice the logger may have **no transports** in production while
  the real output is 632 `console.log` calls, unstructured, unrotated, and lost when a container
  restarts. There are no `unhandledRejection` / `uncaughtException` / `SIGTERM` handlers (a crash or
  deploy drops in-flight requests).
- Prometheus/Grafana exist in compose, but with default credentials, the port exposed on the host, and
  no alert rules found.
- **Fix:** structured JSON logging (pino or winston) to stdout with request ids and redaction; ship
  to a log service; add a graceful shutdown (stop accepting, drain, close DB/Redis); alerts for p95
  latency, 5xx rate, DB pool waits (`connection.js` already warns at `pending > 5`: turn that into a
  metric), Redis memory, queue depth, failed webhooks.
- **Frontend impact:** none.

#### P2-3. Infrastructure exposure and deployment
- `docker-compose.yml` publishes MySQL `3306`, Redis `6379` (no password), Prometheus `9090` and
  Grafana `3003` on the host. Anyone who can reach the host can read or flush the cache and the DB.
  `CORS` is a fixed list, fine; `trust proxy` is **not set**, so behind nginx/ALB every request looks
  like it comes from the proxy IP and the per-IP OTP limiter (`userauthroutes.js:17`, 100 per hour)
  throttles all users together, or never limits real abusers.
- Deploy copies the source with SCP and rebuilds on the server (`.github/workflows`): no tests, no
  lint gate, no image registry, no rollback, and a restart drops traffic. `docker-compose` is the
  production topology.
- **Fix:** internal-only networking for DB/Redis/monitoring; set `app.set('trust proxy', n)`; build an
  image in CI, run lint and tests, push to a registry, deploy with rolling or blue-green and a health
  check; keep the previous image for rollback.
- **Frontend impact:** none (the OTP limiter becomes correct per user IP, so check the app's retry UX).

#### P2-4. Rate limiting and abuse protection
- `express-rate-limit` is applied only to a few auth routes (in-memory store, 100/hour). There is no
  global limit, nothing on `/v2/events` (batches of up to 200), search, coupon validate, or
  `createOrderV2`. The OTP endpoint costs real money per SMS.
- **Fix:** Redis-backed limiter with tiers: per-IP and per-user global, stricter per phone for
  `sendOTP` (for example 5 per 10 min), per-user on booking and coupon endpoints; put a CDN/WAF in
  front for bots.
- **Frontend impact:** keep the existing 429 body shape (`{status:429,error:{message}}`).

#### P2-5. Data growth and retention
- `UserEvents`, `UserLocations`, `UserAppSessions`, `OtpLogs`, `NotificationLogs`, `UserSession` all
  grow without a purge job. At 200k DAU, events alone can pass 100M rows in a few months.
- **Fix:** retention jobs (for example events 90 days, locations 30 days, OTP logs 7 days, expired
  sessions 30 days); partition `UserEvents` by month; archive to object storage or BigQuery for
  analytics so the admin dashboards stop scanning OLTP tables.
- **Frontend impact:** none.

#### P2-6. Admin panel and analytics on the primary database
- `AdminDbController.js` is 13.5k lines of reports with no caching (no Redis references in the file)
  running on the same MySQL that serves bookings. One heavy dashboard query slows the app for users.
- **Fix:** point admin reads at the replica, cache dashboard aggregates for 1 to 5 minutes, and
  pre-aggregate daily numbers in summary tables. Add pagination limits (`findAll(` appears 99 times
  across the three DB controllers; check each for an unbounded result).
- **Frontend impact:** none for the mobile apps; admin responses keep their shape.

#### P2-7. Query hygiene
- Examples: `SELECT a.*, sl.from, s.name, u.* ... DATE(a.booking_date) = :date`
  (`userDbController.js:449`) joins in whole `User` rows (including personal data) and applies a
  function to an indexed-style column, which defeats an index. Replace with `booking_date >= :d AND < :d+1`
  and select explicit columns.
- Large files (`AdminDbController.js` 13.5k, `userDbController.js` 4.6k lines) mix auth, booking,
  wallet and reporting. Not a runtime problem, but it blocks safe change; split by domain over time.

#### P2-8. Tests, schema and process
- There are no automated tests besides one script (`scripts/test-store-holidays.mjs`), and CI does
  not run lint. `connection.sync({force:false})` creates tables at boot; migrations (Umzug) exist and
  should be the only schema path. Many primary keys are `INTEGER`; the busiest tables already use
  `BIGINT`, but check `appointments`, `Payments`, `WalletLogs` before they approach 2.1 billion
  (`INT` is fine for years at the planned volume, but not if event-style rows are added).
- **Fix:** add contract tests that record the current response shape of the top 20 endpoints and fail
  CI if any changes (this is the guard that enforces Section 2), plus unit tests for wallet, slot and
  coupon logic.

---

## 4. Target architecture

```
Flutter apps / Partner app / Admin panel
              |
        CDN + WAF  (static, images, bot filter, rate limit at the edge)
              |
       Load balancer (TLS, health checks, trust-proxy headers)
              |
   +----------+-----------+
   |   API  x3 to 6       |   stateless Node containers, same image
   |   (user/partner/admin routes unchanged)
   +----------+-----------+
      |            |             |
      |            |        Redis (HA, password, private net)
      |            |        - sessions, user cache, list cache, presence
      |            |        - rate-limit store, locks, BullMQ queues
      |            |
 MySQL primary   MySQL read replica(s)
 (bookings, wallet, auth)   (lists, search, admin reports)
      |
 Worker x2: notifications, WhatsApp, PDFs, event ingestion, webhook processing
 Scheduler x1: cron jobs (single leader)
      |
 Object storage (images, invoices)   Log and metrics stack   Backups + PITR
```

---

## 5. Roadmap

Each phase ships on its own, behind the contract tests, with no app release required.

| Phase | Scope | Outcome |
|---|---|---|
| **0: this week** | P0-1 rotate and purge secrets, P0-5 remove request/PII logging, close DB/Redis/monitoring ports, set a Redis password, `trust proxy` | the security holes are shut |
| **1: weeks 1 to 2** | P0-2 atomic wallet, P0-3 slot and coupon locks, P0-4 cache fix, `unhandledRejection`/graceful shutdown, contract tests | no more money or booking corruption |
| **2: weeks 2 to 4** | P1-1 indexes, P1-2 user cache plus Redis heartbeat and batched events, session `token_hash` | database load drops by an order of magnitude |
| **3: weeks 4 to 6** | P1-3 stateless API plus scheduler/worker split, P1-6 queues, P1-7 webhook queue and idempotency, Redis rate limiter | safe to run several instances |
| **4: weeks 6 to 9** | P1-4 managed MySQL, replica routing, backups and restore drill, P1-5 store summary and geohash cache | real redundancy and fast lists |
| **5: weeks 9 to 12** | P2 items: retention and partitioning, admin on replica, observability and alerts, CI/CD with rollback, load tests to 1M-equivalent | ready and proven |

---

## 6. Capacity targets (to confirm with load tests)

| Metric | Target at peak |
|---|---|
| p95 latency, list/search endpoints | under 300 ms |
| p95 latency, booking / payment endpoints | under 800 ms |
| 5xx rate | under 0.1% |
| DB CPU on primary | under 60% |
| DB connections used | under 70% of `max_connections` |
| Redis memory | under 70% of limit, no evictions of sessions |
| Queue lag (notifications) | under 30 s |
| Recovery objective (RTO / RPO) | 15 min / 5 min |

---

## 7. Quick wins, in order (each under a day)

1. Delete `console.log(..., req)` at `userauthcontroller.js:100,125` and the OTP body log at `authmiddleware.js:25`.
2. Rotate secrets and remove the tracked `.p8` files from the working tree (history purge after rotation).
3. Bind MySQL/Redis/Prometheus/Grafana to the internal network only; set a Redis password.
4. `app.set('trust proxy', 1)` (match the real proxy depth).
5. Add `unhandledRejection`, `uncaughtException` and `SIGTERM` handlers with graceful shutdown.
6. Make `updatewallet` atomic (`wallet = wallet - :amt` with a guard).
7. Add the `UserSession` and `Favourites`/`Reviews`/`StoreServices` indexes.
8. Stop caching `isFavorite` inside shared list caches.
9. Run cron only on one instance (`SET NX` lock) so scaling out does not duplicate messages.
10. Set `group_concat_max_len` high enough (for example 65535) for the services list.

---

## 8. What to measure first (so the roadmap follows facts)

- `EXPLAIN` the top 15 queries on a copy with 1M users and 20M events of synthetic data.
- Slow-query log for 24 hours on production: group by digest.
- Request rate per route and p95 per route from the existing Prometheus metrics.
- DB connection count and `Threads_running` at today's peak.
- Table sizes and growth per week for `UserEvents`, `UserLocations`, `UserAppSessions`, `UserSession`.
- A k6/Gatling script for: login, Home (nearby plus banners plus categories), salon detail, slots,
  create order, payment success, heartbeat. Ramp to 5,000 req/s on a staging copy.

## 9. What I could not verify

- Production infrastructure (instance sizes, whether a proxy or managed DB already exists), because the
  repo only shows the Docker setup and a UAT deploy workflow.
- Real row counts, real slow queries, and whether the indexes above already exist in production (they may
  have been added by hand, since the models do not declare them).
- Whether the test-phone OTP bypass (`authmiddleware.js:46`) is reachable in production.
- Payment-flow completeness beyond the files read: refunds, subscription renewals and the partner
  payout flows deserve their own review.
