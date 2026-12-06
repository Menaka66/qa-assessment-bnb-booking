-- Part 5 | PostgreSQL | "now" = 2026-03-01 00:00
-- Run schema first (schema.sql = the CREATE/INSERT block from the brief, unchanged).
-- Convention: a stay occupies NIGHTS [checkin, checkout). Checkout day is free for the next guest.

-- ===== 1. REQUIRED QUERIES =====

-- Q1: every room with count and value of CONFIRMED bookings, 0 if none.
-- Status test is in the JOIN condition (not WHERE) so rooms with only cancelled bookings still show with 0.
-- lower() so booking 8 ('Confirmed', data defect A8) is still counted; invalid-date bookings (3,4) are counted as stored.
SELECT r.id, r.room_number, r.room_type,
       COUNT(b.id)                  AS confirmed_bookings,
       COALESCE(SUM(b.totalprice),0) AS total_booked_value
FROM rooms r
LEFT JOIN bookings b ON b.room_id = r.id AND lower(b.status) = 'confirmed'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;
/* OUTPUT:
   id | room_number | room_type | confirmed_bookings | total_booked_value 
   ----+-------------+-----------+--------------------+--------------------
     1 | 101         | Single    |                  2 |              17500
     2 | 102         | Double    |                  3 |              28000
     3 | 103         | Twin      |                  1 |               3800
     4 | 201         | Family    |                  2 |              40500
     5 | 202         | Suite     |                  0 |                  0
     6 | 101         | Double    |                  1 |               4000
     7 | 203         | Single    |                  0 |                  0
   (7 rows)
*/

-- Q2: guests with more than one booking (by guest_id; duplicate guest records 1 and 4 are NOT merged here, see A3).
SELECT g.id, g.firstname, g.lastname, COUNT(b.id) AS bookings
FROM guests g JOIN bookings b ON b.guest_id = g.id
GROUP BY g.id, g.firstname, g.lastname
HAVING COUNT(b.id) > 1
ORDER BY g.id;
/* OUTPUT:
   id | firstname | lastname | bookings 
   ----+-----------+----------+----------
     1 | Rahul     | Verma    |        2
     2 | Meera     | Nair     |        2
     6 | Daniel    | Joseph   |        2
   (3 rows)
*/

-- Q3: rooms free for every night from 2026-03-12 to the morning of 2026-03-14 (nights of 12th and 13th).
-- A booking blocks the window if checkin < 14th AND checkout > 12th (checkout-day = free). Cancelled bookings do not block.
SELECT r.id, r.room_number, r.room_type
FROM rooms r
WHERE NOT EXISTS (
  SELECT 1 FROM bookings b
  WHERE b.room_id = r.id AND lower(b.status) <> 'cancelled'
    AND b.checkin < DATE '2026-03-14' AND b.checkout > DATE '2026-03-12')
ORDER BY r.id;
/* OUTPUT:
   id | room_number | room_type 
   ----+-------------+-----------
     2 | 102         | Double
     3 | 103         | Twin
     4 | 201         | Family
     5 | 202         | Suite
     7 | 203         | Single
   (5 rows)
*/

-- Q4: nights booked per room in March 2026: each stay is clipped to [2026-03-01, 2026-04-01).
-- Cancelled and invalid (checkout <= checkin) bookings are excluded; room_id 9 (orphan) is shown, not hidden.
SELECT b.room_id, r.room_number,
       SUM(LEAST(b.checkout, DATE '2026-04-01') - GREATEST(b.checkin, DATE '2026-03-01')) AS march_nights
FROM bookings b LEFT JOIN rooms r ON r.id = b.room_id
WHERE lower(b.status) = 'confirmed' AND b.checkout > b.checkin
  AND b.checkin < DATE '2026-04-01' AND b.checkout > DATE '2026-03-01'
GROUP BY b.room_id, r.room_number
ORDER BY b.room_id;
/* OUTPUT:
   room_id | room_number | march_nights 
   ---------+-------------+--------------
          1 | 101         |            7
          2 | 102         |            3
          4 | 201         |            3
          6 | 101         |            1
          9 |             |            1
   (5 rows)
*/

-- ===== 2. DATA AUDIT =====
-- Each: query, then (in audit-output.txt) its output; cause and prevention are in report/report.pdf and below.

-- A1 duplicate room number (rooms 1 and 6 are both '101'). Cause: no uniqueness validation on create. Fix: UNIQUE(room_number).
SELECT room_number, COUNT(*) AS n, array_agg(id) AS room_ids FROM rooms GROUP BY room_number HAVING COUNT(*) > 1;
/* OUTPUT:
   room_number | n | room_ids 
   -------------+---+----------
    101         | 2 | {1,6}
   (1 row)
*/

-- A2 room with NULL or zero price (rooms 5, 7). Cause: optional field / no validation. Fix: price_per_night INT NOT NULL CHECK (price_per_night > 0).
SELECT id, room_number, price_per_night FROM rooms WHERE price_per_night IS NULL OR price_per_night <= 0;
/* OUTPUT:
   id | room_number | price_per_night 
   ----+-------------+-----------------
     5 | 202         |                
     7 | 203         |               0
   (2 rows)
*/

-- A3 duplicate guests: same name+phone or case-insensitive email (guests 1 and 4). Cause: email compared case-sensitively. Fix: UNIQUE(lower(email)).
SELECT lower(email) AS email_norm, array_agg(id) AS guest_ids FROM guests GROUP BY lower(email) HAVING COUNT(*) > 1;
/* OUTPUT:
   email_norm        | guest_ids 
   -------------------------+-----------
    rahul.verma@example.com | {1,4}
   (1 row)
*/

-- A4 malformed email / missing phone (guest 5 has no '@'; guest 3 phone NULL). Cause: no server-side validation. Fix: CHECK (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'), phone NOT NULL if required.
SELECT id, email, phone FROM guests WHERE email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' OR phone IS NULL;
/* OUTPUT:
   id |          email          |   phone    
   ----+-------------------------+------------
     3 | arjun.mehta@example.com | 
     5 | fatima.khanexample.com  | 9800000005
   (2 rows)
*/

-- A5 impossible stay dates: checkout before or equal to checkin (bookings 3 and 4). Cause: date order not validated. Fix: CHECK (checkout > checkin).
SELECT id, room_id, checkin, checkout, totalprice FROM bookings WHERE checkout <= checkin;
/* OUTPUT:
   id | room_id |  checkin   |  checkout  | totalprice 
   ----+---------+------------+------------+------------
     3 |       2 | 2026-03-05 | 2026-03-03 |       8000
     4 |       3 | 2026-03-20 | 2026-03-20 |       3800
   (2 rows)
*/

-- A6 booking points at a room that does not exist (booking 6 -> room 9). Cause: room deleted or never validated. Fix: FOREIGN KEY (room_id) REFERENCES rooms(id).
SELECT b.id, b.room_id FROM bookings b LEFT JOIN rooms r ON r.id = b.room_id WHERE r.id IS NULL;
/* OUTPUT:
   id | room_id 
   ----+---------
     6 |       9
   (1 row)
*/

-- A7 booking points at a guest that does not exist (booking 7 -> guest 42). Fix: FOREIGN KEY (guest_id) REFERENCES guests(id).
SELECT b.id, b.guest_id FROM bookings b LEFT JOIN guests g ON g.id = b.guest_id WHERE g.id IS NULL;
/* OUTPUT:
   id | guest_id 
   ----+----------
     7 |       42
   (1 row)
*/

-- A8 inconsistent status values ('Confirmed' vs 'confirmed', booking 8). Cause: free-text status. Fix: CHECK (status IN ('confirmed','cancelled')) or ENUM.
SELECT status, COUNT(*) AS n FROM bookings GROUP BY status ORDER BY status;
/* OUTPUT:
   status   | n 
   -----------+---
    Confirmed | 1
    cancelled | 1
    confirmed | 9
   (3 rows)
*/

-- A9 totalprice does not equal nights x room price (booking 8: 21000 vs 3x6500=19500; bookings 3,4 from A5). Cause: price computed client-side or stale. Fix: compute server-side; CHECK/trigger.
SELECT b.id, b.room_id, b.totalprice, (b.checkout - b.checkin) * r.price_per_night AS expected
FROM bookings b JOIN rooms r ON r.id = b.room_id
WHERE b.totalprice <> (b.checkout - b.checkin) * r.price_per_night ORDER BY b.id;
/* OUTPUT:
   id | room_id | totalprice | expected 
   ----+---------+------------+----------
     3 |       2 |       8000 |    -8000
     4 |       3 |       3800 |        0
     8 |       4 |      21000 |    19500
   (3 rows)
*/

-- A10 double booking: two non-cancelled bookings overlap on the same room (bookings 1 and 2, room 1, nights 12-13 Mar). The most serious one.
-- Cause: availability check and insert not atomic / no conflict check. Fix: EXCLUDE USING gist (room_id WITH =, daterange(checkin,checkout) WITH &&) WHERE (status <> 'cancelled').
SELECT a.id AS booking_a, b.id AS booking_b, a.room_id, a.checkin AS a_in, a.checkout AS a_out, b.checkin AS b_in, b.checkout AS b_out
FROM bookings a JOIN bookings b ON a.room_id = b.room_id AND a.id < b.id
 AND lower(a.status) <> 'cancelled' AND lower(b.status) <> 'cancelled'
 AND a.checkin < b.checkout AND b.checkin < a.checkout AND a.checkout > a.checkin AND b.checkout > b.checkin;
/* OUTPUT:
   booking_a | booking_b | room_id |    a_in    |   a_out    |    b_in    |   b_out    
   -----------+-----------+---------+------------+------------+------------+------------
            1 |         2 |       1 | 2026-03-10 | 2026-03-14 | 2026-03-12 | 2026-03-15
   (1 row)
*/

-- A11 duplicate captured payment (payments 2 and 3: same booking, amount, minute -> guest charged twice). Cause: no idempotency key / double submit. Fix: UNIQUE(booking_id, kind) or idempotency key.
SELECT booking_id, amount, paid_at, COUNT(*) AS n, array_agg(id) AS payment_ids FROM payments GROUP BY booking_id, amount, paid_at HAVING COUNT(*) > 1;
/* OUTPUT:
   booking_id | amount |       paid_at       | n | payment_ids 
   ------------+--------+---------------------+---+-------------
             2 |   7500 | 2026-02-03 11:31:00 | 2 | {2,3}
   (1 row)
*/

-- A12 payment for a booking that does not exist (payment 7 -> booking 15). Fix: FOREIGN KEY (booking_id) REFERENCES bookings(id).
SELECT p.id, p.booking_id, p.amount FROM payments p LEFT JOIN bookings b ON b.id = p.booking_id WHERE b.id IS NULL;
/* OUTPUT:
   id | booking_id | amount 
   ----+------------+--------
     7 |         15 |   4000
   (1 row)
*/

-- A13 captured money does not match booking total: overpaid (booking 2: 15000 vs 7500; booking 8: 25000 vs 21000) or paid-but-cancelled (booking 9: captured 7600, no refund row).
SELECT b.id, b.status, b.totalprice, COALESCE(SUM(p.amount) FILTER (WHERE p.status='captured'),0) AS captured
FROM bookings b LEFT JOIN payments p ON p.booking_id = b.id
GROUP BY b.id, b.status, b.totalprice
HAVING COALESCE(SUM(p.amount) FILTER (WHERE p.status='captured'),0) > b.totalprice
    OR (lower(b.status)='cancelled' AND COALESCE(SUM(p.amount) FILTER (WHERE p.status='captured'),0) > 0)
ORDER BY b.id;
/* OUTPUT:
   id |  status   | totalprice | captured 
   ----+-----------+------------+----------
     2 | confirmed |       7500 |    15000
     8 | Confirmed |      21000 |    25000
     9 | cancelled |       7600 |     7600
   (3 rows)
*/

-- A14 depositpaid flag disagrees with payments: TRUE but no captured payment (booking 7 none; booking 11 only a failed one; booking 6's payment exists). Cause: flag set before/without payment result. Fix: derive flag from payments or enforce by trigger.
SELECT b.id, b.depositpaid, COUNT(p.id) FILTER (WHERE p.status='captured') AS captured_payments
FROM bookings b LEFT JOIN payments p ON p.booking_id = b.id
GROUP BY b.id, b.depositpaid
HAVING b.depositpaid AND COUNT(p.id) FILTER (WHERE p.status='captured') = 0 ORDER BY b.id;
/* OUTPUT:
   id | depositpaid | captured_payments 
   ----+-------------+-------------------
     7 | t           |                 0
    11 | t           |                 0
   (2 rows)
*/

-- A15 orphan message (guest 99 does not exist; also an unread "Refund request" nobody can answer). Fix: FOREIGN KEY (guest_id) REFERENCES guests(id).
SELECT m.id, m.guest_id, m.subject, m.is_read FROM messages m LEFT JOIN guests g ON g.id = m.guest_id WHERE g.id IS NULL;
/* OUTPUT:
   id | guest_id |    subject     | is_read 
   ----+----------+----------------+---------
     3 |       99 | Refund request | f
   (1 row)
*/

-- A16 time-travel records: booking or message created BEFORE its guest existed (booking 9 / message 4 for guest 8, created 22 Feb, guest created 25 Feb); payment before booking existed (payment 9); booking created after its own check-in (booking 5).
SELECT 'booking before guest' AS issue, b.id FROM bookings b JOIN guests g ON g.id=b.guest_id WHERE b.created_at::date < g.created_at
UNION ALL SELECT 'message before guest', m.id FROM messages m JOIN guests g ON g.id=m.guest_id WHERE m.created_at::date < g.created_at
UNION ALL SELECT 'payment before booking', p.id FROM payments p JOIN bookings b ON b.id=p.booking_id WHERE p.paid_at < b.created_at
UNION ALL SELECT 'booking created after check-in', b.id FROM bookings b WHERE b.created_at::date > b.checkin
ORDER BY 1, 2;
/* OUTPUT:
   issue              | id 
   --------------------------------+----
    booking before guest           |  9
    booking created after check-in |  5
    message before guest           |  4
    payment before booking         |  9
   (4 rows)
*/

-- ===== 3. DATA -> API: see report (Part 5.3) and api/collection.json folder "Part5-DataToAPI" =====
-- ===== 4. BUG REPORT: BUG-D1 double booking (A10), in report/report.pdf =====

