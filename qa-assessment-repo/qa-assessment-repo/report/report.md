---
title: "QA Assessment Report – automationintesting.online / Restful-booker"
---

**Status.** Parts 1, 5 and 7 are complete. Part 2 and Part 6 are based on my manual testing of the website; items marked PENDING need the Postman and DevTools results and will be added before final submission.

# Part 1 – Product brief 

**Product.** A bed-and-breakfast site: a public side (browse rooms, check availability, book, contact the owner) and an admin side (rooms, bookings, messages, branding/info) backed by a REST API.

**Users and goals**

| User | Main goals |
|---|---|
| Guest (leisure traveller) | Find a room, see price and availability, book fast with confidence, get a confirmation |
| Guest with questions (accessibility, late check-in, group) | Ask the owner a question and get a reply; trust that the message was sent |
| Owner / admin | Keep rooms and prices correct, see and manage bookings, answer messages, avoid double-bookings |
| Front-desk/helper staff (assumed) | Check arrivals, edit or cancel bookings without breaking prices |
| QA/tester/API consumer | Integrate or test through the API; needs predictable auth and docs |

**Core flows** (text diagrams)

- Browse: Home → Rooms list → room details/price → availability calendar.
- Book: pick dates → enter guest name/email/phone → submit → validation → confirmation → dates become unavailable.
- Contact: name/email/phone/subject/message → submit → success feedback → message appears in admin.
- Admin: login → Rooms (create/edit/delete, price, features) → Bookings/report calendar (view, edit, delete) → Messages (read/unread, open, delete).

**Top 5 risks (ranked)**

1. **Double booking / availability errors** – guest turns up with no room; direct revenue and reputation loss. (DB audit A10 shows this exact failure.)
2. **Wrong price or total** – overcharging breaks trust and may be a legal issue; undercharging loses money (audit A9).
3. **Lost or unseen bookings and messages** – a booking or enquiry that never reaches the owner is a lost customer (audit A15; UI success shown while API failed).
4. **Admin access control weakness** – someone else changing rooms/prices or reading guest personal data (privacy).
5. **Invalid or inconsistent data (dates, emails, duplicates)** – downstream reports, emails and payments break silently (audit A1–A8, A11–A14).

**Assumptions.** Single property; no real payments on the practice site; dates are in the property's local time; checkout day is free; one booking per room per night; admin is a single shared account.
**Questions for the product owner.** Is overbooking ever allowed? What is the cancellation/refund rule? Are prices tax-inclusive? Which time zone defines "today"? Should deleting a room delete or block its bookings? What validation is mandatory for phone/email? Is the API a supported product or only internal? Is there an SLA for answering messages?

# Part 2 – Exploratory testing

## Session S1 – Public site: browsing and booking
**Charter:** Explore browsing rooms and the booking form to find validation, feedback and performance problems that could stop a guest from completing a booking.
**Heuristic:** Boundary and invalid-input thinking (names, email, phone), plus a flow tour (Rooms → Book Now → calendar → form → Reserve).
**Time-box:** not recorded

**What I tried**
- Opened the home page (Rooms, Booking, Amenities, Location, Contact, Admin) and clicked every menu item.
- Clicked Book Now, selected 2, 3 and 4 days on the calendar and watched the price summary.
- In the booking form I entered special characters in first and last name, a mix of letters, numbers and "#" in email, and letters in phone.
- Tried an email with only "@" between characters, and an 11-character phone value.
- Submitted with Reserve Now.

**What I saw**
- Price recalculated correctly for 2, 3 and 4 days.
- Room cards show only a front image and name; the description, calendar, price summary and room policies only appear after Book Now.
- Selecting a date and moving to the next step is slow.
- All validation errors appear together below the form as one block (for example "size must be between 3 and 18", "must be a well-formed email address", "size must be between 3 and 30"), not next to the field they belong to. They talk about "size", not what format is expected (for example phone digits).
- An email that is just characters with "@" in the middle was accepted. An 11-character phone was accepted with no message about it needing to be a number.
- Reserve Now loaded for a long time, then the page reloaded.

**What surprised me**
- The error messages look like raw server messages shown directly to the guest.
- Nothing told me whether the booking was made after the long reload. [ADD: what you saw after reload]

**Questions and bugs raised:** BUG-01 to BUG-06 below. Question for the owner: what are the real rules for phone and email?
**Covered:** booking form validation, price calculation, navigation. **Consciously skipped:** payment (none on the site), load testing, security attacks (rules).

## Session S2 – Navigation, contact and admin entry
**Charter:** Explore navigation, the contact form and admin login to find dead links, unclear feedback and access problems.
**Heuristic:** Tour (every menu item), and consistency checks between the booking form and the contact form.
**Time-box:** not recorded

**What I tried and saw**
- Clicked Amenities: nothing happened (no scroll, no new page).
- Clicked Booking: it shows the same Rooms section as the Rooms link.
- Clicked Location: scrolls to a map that is only a picture and cannot be zoomed or moved. The phone number and contact details cannot be clicked.
- Contact form: no field is marked required. A number is accepted in Name. Errors again appear as one block under Submit (message length 20 to 200, phone 11 to 12 "characters", message not blank), not beside the fields.
- Admin: a login page with no hint of credentials. A random username and password gave "invalid credentials". Logout goes back to the front page.

**What surprised me:** phone is described as "characters", and Admin cannot be reached without knowing credentials.
**Not done yet (must do):** log in to the admin area with the project's published credentials [ADD source, for example the restful-booker-platform README on GitHub], then test rooms, bookings and messages, and check whether admin changes appear on the public site.
**Questions and bugs raised:** BUG-07 to BUG-10.
**Skipped:** repeated login guessing (not allowed and not useful).

## Session S3 – DevTools: screen vs API  (PENDING: needs DevTools run)
**Charter:** Use browser DevTools to watch the API calls made while booking and sending a contact message, and compare what the screen shows with what the API returned.
**Steps to do:** F12 → Network tab → tick "Preserve log" → repeat the S1 booking (valid made-up data) and the invalid ones. For each request note URL, method, status, time (ms) and response body. Screenshot as `evidence/S3-01.png` etc.
**Key questions to answer:**
1. What is the status and time of the slow Reserve Now request? Was a booking created, or did it fail and the page reloaded silently?
2. Are the validation messages in the screen exactly the JSON the API returned?
3. Does the API accept the malformed email and 11-character phone (status 200/201), or reject it?
4. Does the price shown equal what the API returns?
[ADD the answers]


# Part 4 – API testing (written findings) PENDING / 

Artifacts: `api/collection.json` (34 requests: chained flow of 8, 9 auth/permission, 14 negative/edge, 3 data→API), `api/environment.json` (secrets blank). Every assertion encodes the **expected** behaviour from the API docs / REST convention; **run it with Newman or Postman, keep the run output in `evidence/`, and treat each failed assertion as a candidate finding to confirm manually.**

**Postman run (Runner, environment "restful-booker env", 6 Dec 2026, 07:56 local time, Postman desktop app).** Result: 46 checks, 35 passed, 11 failed, 0 errors, average response 336 ms, duration 16.4 s. Evidence: `evidence/API-run-failed-tests-1.png`, `evidence/API-run-failed-tests-2.png`.
The 11 failed checks are: A1, A2, A4, A5, A7, N1, N2, N3, N4, N5, N14. How I read them:

| Request | Observed | Expected | Meaning |
|---|---|---|---|
| N4 checkout before checkin | 200 | 400 | **Real finding** (BUG-A1) |
| N5 negative totalprice | 200 | 400 to 422 | **Real finding** (BUG-A2) |
| N2 totalprice "abc" / N3 date "banana" | 200 | 400 | **Real finding** (BUG-A3) |
| A1 wrong password / A2 empty body | 200 | 401/403 and 400/401 | **Candidate**, see BUG-A4 (response body still to confirm) |
| N1 missing firstname | failed | 400 | Status not captured yet, to confirm |
| A4, A5, A7, N14 | 404 | 403 | **Invalid test**: variable `anyId` was empty, so the address ended in `/booking/`. Must be rerun with a real booking id. |

**Chained flow** (folder 1): auth → create → read → PUT → PATCH → DELETE → confirm 404 → delete again. Variables `token` and `bookingId` are set by test scripts. Assertions: status code, body fields (echo of input, PATCH changes only one field), `Content-Type` header, response time < 2 s.

**Authentication – claims to verify (one row per request A1–A9; record the actual result):**

| Claim to check | Request | Expected | Actual PENDING |
|---|---|---|---|
| Token obtained with username/password | A / 01 | 200 + token | |
| Wrong password | A1 | 401/403 | |
| Empty body, wrong content-type | A2, A3 | 4xx, not 5xx | |
| No credentials on PUT/PATCH/DELETE | A4, A7 | 403 | |
| Invalid token | A5 | 403 | |
| Basic auth header accepted (docs mention it) | A6 | per docs | |
| Bearer token on edit endpoint | A8 | not documented → expect reject | |
| Token on public create (unnecessary) | A9 | ignored | |

**Documentation differences (need ≥3, with request+response):** candidates to *check*, not to assume: (1) DELETE success status vs documented status; (2) `/ping` health status vs doc; (3) auth failure status vs doc/REST; (4) response of PATCH/PUT vs documented body; (5) field validation described vs enforced. Record the doc quote and the real response for each.

**Website vs API comparison PENDING:** from S3, take the booking request the website sends, replay in Postman, then vary: checkout before checkin, negative/zero price, 5000-char name, missing phone/email, past dates, overlapping dates. Report anything the API accepts that the UI blocks.

# Part 5 – SQL data verification 

Files: `sql/schema.sql` (brief's data), `sql/queries.sql` (all queries + one-line explanation), outputs in `evidence/SQL-all-queries-output.txt`. Convention: nights occupied = [checkin, checkout).

**Required query results (verified):** Q1 room totals: room 1 → 2 bookings/17500; room 2 → 3/28000 (includes invalid booking 3); room 3 → 1/3800; room 4 → 2/40500; rooms 5 and 7 → 0/0; room 6 → 1/4000. Q2: guests 1, 2, 6 have 2 bookings each. Q3 free 12–14 Mar: rooms 2, 3, 4, 5, 7 (room 3 is free because booking 9 is cancelled; checkout-day rule applied). Q4 March nights: room 1 = 7, room 2 = 3, room 4 = 3, room 6 = 1, orphan room 9 = 1.

**Data audit (16 checks, A1–A16, each query is in `queries.sql`)**

| # | Problem (output) | Likely application cause | Constraint that prevents it |
|---|---|---|---|
| A1 | Rooms 1 & 6 both "101" | no uniqueness validation | `UNIQUE(room_number)` |
| A2 | Room 5 price NULL, room 7 price 0 | optional/unchecked price | `NOT NULL CHECK (price_per_night>0)` |
| A3 | Guests 1 & 4 same person (email differs by case) | case-sensitive duplicate check | `UNIQUE(lower(email))` |
| A4 | Guest 5 email has no "@"; guest 3 no phone | client-only validation | `CHECK (email ~* …)`, `NOT NULL` |
| A5 | Bookings 3 (out before in) and 4 (zero nights) | date order not validated | `CHECK (checkout>checkin)` |
| A6 | Booking 6 → room 9 missing | no referential integrity / room deleted | FK `room_id` |
| A7 | Booking 7 → guest 42 missing | same | FK `guest_id` |
| A8 | Status "Confirmed" vs "confirmed" | free-text status | `CHECK (status IN (…))`/ENUM |
| A9 | Booking 8 total 21000 vs 3×6500=19500 (3 and 4 from A5) | price computed client-side / stale price | server-side calc, trigger |
| A10 | **Bookings 1 & 2 overlap on room 1 (12–13 Mar)** | non-atomic availability check | `EXCLUDE USING gist (room_id WITH =, daterange(checkin,checkout) WITH &&) WHERE status<>'cancelled'` |
| A11 | Payments 2 & 3 identical (double charge) | double submit, no idempotency | `UNIQUE(booking_id, kind)` / idempotency key |
| A12 | Payment 7 → booking 15 missing | no FK | FK `booking_id` |
| A13 | Overpaid bookings 2 (15000 vs 7500) and 8 (25000 vs 21000); cancelled booking 9 captured 7600, no refund | double charge; no refund workflow on cancel | ledger/trigger; refund row on cancel |
| A14 | `depositpaid=TRUE` but no captured payment (bookings 7, 11) | flag set before payment result | derive flag from payments |
| A15 | Message 3 from non-existent guest 99 (unread refund request) | no FK | FK `guest_id` |
| A16 | Time anomalies: booking 9/message 4 before guest 8 existed; payment 9 before booking 6; booking 5 created after its check-in | back-dated/imported data, clock or ordering bug | `CHECK`/trigger on timestamps |

**5.3 From data to API.** Two problems from the audit were tested against the API. (1) Audit A5, impossible dates (checkout before checkin): request N4 was **accepted with status 200**, so the API can create the same problem. (2) Audit A9, wrong or impossible price: request N5 (negative totalprice) was **accepted with status 200**; N2 (price "abc") was also accepted. Evidence: `evidence/API-run-failed-tests-1.png`. Response bodies still to be added from Postman. The API has no room id, so the double-booking problem (A10) cannot be tested directly; request D2 (same dates twice) is the nearest analogue and its result is still PENDING.

**BUG-D1 (Data problem, severity Critical, priority P1) – Double booking: room 1 is confirmed for two guests on the same nights.**
Environment: PostgreSQL 16, brief's dataset, "now"=2026-03-01. Steps: run query A10. Actual: bookings 1 (guest 1, 10–14 Mar) and 2 (guest 2, 12–15 Mar) both `confirmed` on room 1, overlapping 12–13 Mar (output: `1 | 2 | 1 | 2026-03-10 | 2026-03-14 | 2026-03-12 | 2026-03-15`). Both have depositpaid and captured payments (payments 1–3). Expected: at most one non-cancelled booking per room per night (business rule; checkout day is free). Impact: two paying guests, one room. Suggested fix: transactional availability check + the exclusion constraint above; remediation: contact guest 2 and relocate/refund. Evidence: `evidence/SQL-all-queries-output.txt`.

# Part 6 – Bug reports (from your findings; add evidence before submitting)

Each needs: environment line (above), a screenshot/recording named like the bug ID, and where the expectation comes from.

| ID | Kind | Title | Steps (short) | Actual | Expected (source) | Severity / Priority |
|---|---|---|---|---|---|---|
| BUG-01 | UX | Validation errors shown as one block, not next to each field (booking form) | Book Now → fill invalid values → Reserve Now | All messages grouped below form; user cannot tell which message belongs to which field | Error beside the field (usability convention, WCAG 3.3.1 error identification) | Medium / P2: users can still fix but with friction |
| BUG-02 | Bug | Malformed email accepted on booking | Enter a value with "@" only between characters → submit | Accepted, no message | Valid email format (the app itself says "must be a well-formed email address") | Medium / P2: bad data and failed confirmation emails. [VERIFY with DevTools that the API stored it] |
| BUG-03 | Bug | Phone accepts 11 arbitrary characters; message says "size" not format | Enter 11 characters in phone → submit | Accepted or only a size message | Phone must be numeric (a phone number is digits) | Medium / P2. [VERIFY with letters-only 11 chars] |
| BUG-04 | UX | Raw technical wording in messages ("size must be between 3 and 18") | Submit invalid name | Server-style text | Plain-language message with limit and field name | Low / P3 |
| BUG-05 | Performance / UX | Selecting dates and moving on is slow, with no loading indicator | Select dates in booking calendar | Long wait [ADD seconds from DevTools] | Feedback within about 1 s, spinner if longer (perceived performance) | Medium / P2 |
| BUG-06 | Bug (state) | Reserve Now loads very long, then page reloads with no clear confirmation | Fill valid data → Reserve Now | Long load, reload, outcome unclear [ADD: was booking created? check admin and API] | Clear confirmation or clear error | High / P1 if booking is lost or duplicated; otherwise Medium. Non-obvious (UI vs API vs admin) |
| BUG-07 | Bug | "Amenities" menu link does nothing | Click Amenities | No scroll or navigation | Moves to Amenities content (menu label implies it) | Low / P3 [VERIFY if page has an amenities section] |
| BUG-08 | UX | Contact form: no required markers; errors shown as block under Submit; number accepted in Name | Open Contact, submit with bad values | As described | Required fields marked; field-level errors; name should not be numeric (assumption, ask owner) | Medium / P2 |
| BUG-09 | UX / Accessibility | Phone and email in Contact are not clickable; map is a static image | Click phone, email, map | Nothing | tel: and mailto: links; interactive or linked map | Low / P3 |
| BUG-10 | UX | Room cards cannot be opened; details only after Book Now; "Booking" and "Rooms" menu items lead to the same place | Click a room card; click Booking | No details; same section | Card opens details; menu items distinct (or question for owner if by design) | Low / P3 |
| BUG-D1 to D3 | Data | Already written in report.md (double booking, double payment, cancelled booking paid) | | | | Critical / High |


**Data bugs (full evidence in `sql/queries.sql` output blocks):** BUG-D1 double booking, room 1, bookings 1 and 2 overlap on 12–13 Mar (Critical); BUG-D2 double charge, payments 2 and 3 for booking 2 (High); BUG-D3 cancelled booking 9 has 7600 captured and no refund (High).


**API bugs (found in my Postman run, evidence `evidence/API-run-failed-tests-1.png`):**

| ID | Kind | Title | Steps | Actual | Expected (source) | Severity / Priority |
|---|---|---|---|---|---|---|
| BUG-A1 | Bug (API, data integrity) | API accepts a booking whose checkout is before checkin | POST /booking with checkin 2027-02-10, checkout 2027-02-05 (request N4) | 200 OK, booking accepted | 400: stay must end after it starts (business rule; same defect as SQL audit A5) | High / P1: impossible bookings corrupt availability and price |
| BUG-A2 | Bug (API, validation) | API accepts a negative totalprice | POST /booking with totalprice -100 (N5) | 200 OK | 4xx: a price cannot be negative (business rule) | High / P2: wrong revenue data |
| BUG-A3 | Bug (API, validation) | API accepts wrong types and malformed dates | POST /booking with totalprice "abc" (N2) and dates "10/01/2027"/"banana" (N3) | 200 OK for both | 400 for invalid type/format (API docs describe the field types; REST convention) | Medium / P2 |
| BUG-A4 | Doc mismatch (candidate) | Wrong password and empty body to /auth return 200, not an error status | POST /auth with wrong password (A1) and with empty body (A2) | 200 for both | 401/403 or 400 (REST convention). Compare with the API docs and the response body before final | Low to Medium / P3 |

**Environment for BUG-A1 to A4:** Postman desktop app, https://restful-booker.herokuapp.com, 6 Dec 2026 07:56 local time. Response bodies to be added from Postman.

**PENDING:** one more non-obvious bug (admin change vs public site, or website vs API), and evidence files for BUG-01 to BUG-10.

# Part 7 – Test strategy and improvements 

**Pyramid (for this product).** Unit ~60 %: price calculation, date overlap rule, validation (cheapest place to guard risks 1, 2, 5). API ~25 %: booking CRUD, auth/permissions, validation, double-booking attempts (fast, stable, where most rules live). UI E2E ~10 %: 5–8 journeys (book, admin login, admin→public). Manual exploratory ~5 % of effort but per release: layout, UX, accessibility, odd states that automation misses.

**Smoke (≤5 min, on every deploy):** API ping/auth; create→read→delete booking; public home loads rooms; book one room via UI; admin login. **Regression:** the 8 automate-first cases + all API collection folders + validation negatives + SQL integrity checks (A5, A6, A10, A11). **Release checklist:** smoke green; regression green; no open P0/P1; exploratory session on changed areas; DB integrity queries return 0 rows; migrations reviewed; rollback tested; accessibility scan clean on changed pages.

**Test data and flakiness in a shared, resetting environment.** Each test creates its own uniquely-named data (e.g. timestamp suffix, far-future dates) and deletes it; never depend on seed data; fixtures re-authenticate each run; poll/retry only on known-eventual steps, with explicit waits on state not sleeps; tag and quarantine flaky tests, fix root cause within a sprint; run against a local `restful-booker-platform` for CI and the shared site only for light smoke; keep volume low.

**First three measures:** (1) escaped defects per release (defects found after release; shows if testing finds what matters); (2) double-booking/data-integrity violations from nightly SQL checks (target 0; direct business risk); (3) flaky-test rate and smoke duration (trust in the suite).

**Five improvements (priority order)**

| # | Problem | Change | Effort / value |
|---|---|---|---|
| 1 | Overlapping bookings possible (A10) | Atomic availability check + DB exclusion constraint | M / very high |
| 2 | Bad data accepted (A1–A9) | Server-side validation + CHECK/UNIQUE/FK constraints | M / high |
| 3 | Duplicate payments (A11) | Idempotency key + disable button after first click | S / high |
| 4 | No API contract tests, docs drift | Contract tests from the API doc; fail CI on drift | S / medium |
| 5 | No nightly integrity monitoring | Schedule the audit queries and alert on non-zero rows | S / medium |
