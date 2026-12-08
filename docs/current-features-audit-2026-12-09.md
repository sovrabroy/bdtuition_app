# BDTuition App — Current Features Audit

**Date:** 2026-12-09 (Asia/Dhaka)
**Repo HEAD audited:** `dcfe9a3` — "Staff app: remove Guardian Requests — staff see Teacher Requests only"
**Method:** read-only code audit of `lib/` (Flutter app) + `staff_backend/` (staff API routes/controllers). No code changed, nothing deployed, nothing pushed or built.
**Status key:** ✅ WORKING = real API wired in code · ⚠️ PARTIAL = works with a named limitation · 🔲 UI-ONLY / dead = screen or method exists but no live backend call behind it · ❌ NOT PRESENT = removed or never built.
**Caveat:** statuses are code-wiring only. Whether the live backend implements each endpoint was NOT verified by a live login test (except `GET /tuitions/count`, which answered `{"success":true,"count":59}` during this audit). One stale code comment still says the staff backend "is NOT deployed yet" — that contradicts the live deployment record; treat live behaviour as needing a real-device login test.

---

## 1. Shared / entry

| Feature | What it does | Status |
|---|---|---|
| Splash (role-aware) | Routes teacher → Home, guardian → GuardianHome, staff → StaffHome, none → Welcome | ✅ WORKING |
| Welcome screen | Public tuition count (`GET /tuitions/count`), entry points: Teacher Login, Register, Guardian Login, Staff Login | ✅ WORKING |
| Public tuition browsing | Browse tuitions without login; applying routes through login | ✅ WORKING |

---

## 2. Teacher panel

Bottom nav (6 tabs): Dashboard, Tuitions, Demo, Guardians, Payments, Profile. Notification bell → inbox.

### Auth

| Feature | Endpoint | Status |
|---|---|---|
| Teacher login (phone/email + password) | `POST /auth/login` | ✅ WORKING |
| Registration (full form + 5 mandatory photo uploads: university ID, NID front/back, personal photo, selfie) | `POST /auth/register` (multipart) | ✅ WORKING |
| OTP verify (6-digit) | `POST /auth/verify` | ✅ WORKING |
| OTP resend (60 s cooldown) | `POST /auth/resend-code` | ✅ WORKING |
| Forgot / reset password | `POST /auth/forgot-password`, `POST /auth/reset-password` | ✅ WORKING |
| Google sign-in | `POST /auth/google` | ✅ WORKING (code). ⚠️ Play App Signing SHA-1 must also be in Firebase or Play installs fail — not verifiable from code |
| Facebook sign-in | `POST /auth/facebook` | 🔲 PARTIAL / effectively OFF — `AppFeatures.facebookLogin = false`; `strings.xml` still has placeholder `YOUR_FB_APP_ID` / `YOUR_FB_CLIENT_TOKEN` |
| Logout | `POST /auth/logout` | ✅ WORKING |

### Dashboard / Tuitions

| Feature | Endpoint | Status |
|---|---|---|
| Dashboard (credential card, quick actions, recent applications) | `GET /dashboard` | ✅ WORKING |
| Tuition list (pagination, filters: city/area/gender/code, sort, List/Map toggle) | `GET /tuitions`, `GET /tuitions/cities`, `GET /tuitions/areas` | ✅ WORKING |
| Tuition detail (salary, Apply, contact card only if server returns it, tel:/wa.me buttons) | `GET /tuitions/{id}` | ✅ WORKING |
| Apply for tuition | `POST /tuitions/{id}/apply` | ✅ WORKING, ⚠️ inconsistent UX: list/detail dialog skips the 4-question confirmation screen that "Apply Now" enforces |
| Favourites (heart toggle) | Local only — SharedPreferences, no endpoint | ⚠️ PARTIAL (local-only, no server sync, no favourites list screen) |
| Nearby tuition notifier (in-app popup) | `GET /tuitions?page=1` polled every 3 min | ⚠️ PARTIAL — page 1 only, area-string match (no GPS radius), foreground/app-open only; closed-app delivery depends on FCM trigger |

### Demo

| Feature | Endpoint | Status |
|---|---|---|
| Demo dashboard (stats, demo cards, Check In / Verify OTP / Visit Proof / Open in Maps / Edit Notes / Mark Complete / Delete) | Local list (`DemoStorage`) | ⚠️ PARTIAL — server `GET /demo` exists but is never called by teacher code, so the list is device-local; server-scheduled demos never appear |
| Schedule demo (guardian dropdown + tuition-code lookup, pin own location) | `POST /demo/schedule` | ✅ WORKING (save blocked if no backend tuition id resolved) |
| GPS check-in + geofence (200 m; mock/root/dev/real-device flags; optional selfie; offline queue, honest synced/not-synced state) | `POST /demo/{id}/check-in` | ✅ WORKING (code) — ⚠️ no hard block: out-of-geofence / suspicious / unpinned check-ins are recorded and flagged, never counted genuine; unpinned guardian location can never verify |
| Demo OTP verify | `POST /demo/{id}/verify-otp` | ✅ WORKING |
| Demo OTP resend | `POST /demo/{id}/resend-otp` | ✅ WORKING (no cooldown timer, only in-flight flag) |
| Demo notes (max 2000 chars) | `POST /demo/{id}/notes` | ✅ WORKING |
| Mark complete / delete demo | Local only | ⚠️ PARTIAL (local-only, server state not updated) |
| Check-in history | Local only | 🔲 UI-ONLY (re backend) |
| Visit proof (30-day genuine-visit count) | Local only | 🔲 UI-ONLY (re backend) |

### Guardians (teacher side)

| Feature | Endpoint | Status |
|---|---|---|
| Assigned guardians list + detail | `GET /guardians`, `GET /guardians/{id}` | ✅ WORKING |
| Reveal guardian | `POST /guardians/{id}/reveal` | ✅ WORKING (provider-wired) |
| Masked call to guardian (Issabel bridge, teacher's phone rings first, number never shown) + post-call note | `POST /guardians/{id}/call`, `POST /call-logs/{id}/note` | ✅ WORKING |
| Per-tuition chat (15 s polling) | `GET/POST /tuitions/{id}/messages` | ✅ WORKING, ⚠️ reachable only via Guardians tab — no chat button on tuition list/detail |

### Payments

| Feature | Endpoint | Status |
|---|---|---|
| Payments list + summary (Total Paid / Pending Due from dashboard) | `GET /payments`, `GET /dashboard` | ✅ WORKING |
| bKash payment (checkout session → WebView → redirect detection) | `POST /payments/bkash/{assignmentId}` | ✅ WORKING (code) — backend callback behaviour not verified live |
| Manual payment processing | `POST /payments/{id}/process` | 🔲 Dead code — no caller in any teacher screen |
| Payment receipt | `GET /payments/receipt/{id}` | 🔲 Dead code — no caller |

### Reports / Refunds / Verification

| Feature | Endpoint | Status |
|---|---|---|
| Reports (list + new, assignment dropdown) | `GET /reports`, `POST /reports` | ✅ WORKING |
| Refunds (list + request: assignment, amount, reason) | `GET /refunds`, `POST /refunds/{id}` | ⚠️ PARTIAL — list payload shape undocumented in repo; parser tolerates 3 shapes |
| Verification payment (manual form: amount typed, method bKash/Nagad/Bank/Cash, transaction ID mandatory) | `POST /verification/payment` | ⚠️ PARTIAL — backend contract undocumented in repo; whether the deployed backend implements it at all could not be verified from code |

### Notifications / push / profile

| Feature | Endpoint | Status |
|---|---|---|
| Notifications inbox (deep-links: tuition → detail, demo → demo dashboard; payment/general → no destination) | `GET /notifications`, `GET /notifications/unread-count`, `POST /notifications/{id}/read` | ✅ WORKING (code) — backend `teacher_notifications` existence not verified live |
| Push / FCM (token registration, foreground local notification) | `POST /fcm-token` | ⚠️ PARTIAL — registration swallows failure; **no tap handler** (`onMessageOpenedApp`/`getInitialMessage` absent), so tapping a tray notification has no verified deep-link |
| Profile view + edit (city, area, expected areas/classes/subjects/medium, days, salary, department, year, SSC/HSC, addresses) | `GET /profile`, `PUT /profile` | ✅ WORKING — name, phone, email, password, photos NOT editable here |
| Location logging (app open, silent, never prompts) | `POST /location/log` | ✅ WORKING |
| Activity audit (session start/end, install event) | `POST /activity/session`, `POST /activity/event` | ✅ WORKING |

---

## 3. Guardian panel

5-tab shell: Home, Teachers, Demos, Requests, Profile.

| Feature | Endpoint | Status |
|---|---|---|
| Guardian login (phone or email + password) | `POST /guardian/login` | ✅ WORKING — no OTP step |
| Guardian signup (name, phone, email, password, city/area/address; city limited to Dhaka, Chittagong, Sylhet, Rajshahi, Khulna) | `POST /guardian/register` | ✅ WORKING — auto-login, no OTP / phone verification |
| Forgot / reset password (guardian) | — | ❌ NOT PRESENT |
| Home / assigned teachers | `GET /guardian/teachers` | ✅ WORKING |
| My Teachers (teacher cards + due amount / next payment if server returns them; Review + Message buttons) | `GET /guardian/teachers` | ✅ WORKING — Message disabled if payload has no tuition id |
| My Requests (class, subjects, status, area, budget, note) | `GET /guardian/requests` | ✅ WORKING — read-only, no cancel/edit/delete |
| My Reviews (list) | `GET /guardian/reviews` | ✅ WORKING — review card does not show which teacher it is for |
| Submit a review (rating 1–5, comment) | `POST /guardian/review` | ✅ WORKING |
| Apply / request a tutor | `POST /guardian/apply` | ✅ WORKING |
| Profile view + edit (name, email, city, area, address) | `GET` + `PUT /guardian/profile` | ✅ WORKING — **phone NOT editable by design** |
| Demos & visits view (schedule, teacher, OTP status, check-in history, distance, genuine-visit chips) | `GET /guardian/demos` | ✅ WORKING — view-only, no confirm/cancel/reschedule |
| Demo OTP | `otp_status` string in `GET /guardian/demos` | ⚠️ PARTIAL — status label only; OTP code never sent/shown; no verify/resend/entry action |
| Per-tuition chat | `GET/POST /tuitions/{id}/messages` | ✅ WORKING |
| Logout | `POST /guardian/logout` | ✅ WORKING |

No TODO/FIXME/mock data found in guardian code. No UI-only guardian feature — every screen calls a real API.

---

## 4. Staff panel

Bottom nav (5 tabs, permission-gated; Profile always shown; zero permissions → "no app access" screen): My Tuition, Dashboard, Manage, Tuitions, Profile.
Dashboard shortcuts (8, each a non-tab screen): Call Panel Leads, My Calls, Teacher Requests, Notifications, Demo Classes, Teachers, Transactions, Areas.

### Login / session

| Feature | Endpoint | Status |
|---|---|---|
| Staff login — one login for Manage agents/admin + Call staff (username/email/phone + password) | `POST /staff/login` | ✅ WORKING (code-wired) |
| Logout | `POST /staff/logout` | ✅ WORKING |
| Session token (separate key `staff_auth_token`) | — | ✅ WORKING |

### My Tuition (home tab)

| Feature | Endpoint | Status |
|---|---|---|
| My Tuition list (search, status + folder filters, pagination, folders create/delete/move, Cancelled chip) | `GET /staff/my-tuitions`, `GET/POST/DELETE /staff/my-tuitions/folders`, `POST /staff/my-tuitions/{id}/move` | ✅ WORKING |
| Call Now (Issabel bridge, guardian number masked `01XXX-XXXXXX`) | `POST /staff/my-tuitions/{id}/call` | ✅ WORKING |
| Approve (button disabled until a call is logged; backend 422 guard) | `POST /staff/my-tuitions/{id}/approve` | ✅ WORKING |
| Assign Teacher (disabled until approved; searchable teacher picker) | `POST /staff/my-tuitions/{id}/assign-teacher` | ✅ WORKING — assigning auto-sets Booked server-side |
| Status change (New / Called / Interested / Follow Up / Not Interested / Converted / Transferred only) | `POST /staff/my-tuitions/{id}/status` | ✅ WORKING — Booked/Cancelled never offered, never settable by hand |
| Edit (class/medium/subject/days/time/duration/gender/requirement/salary/area only) | `PUT /staff/my-tuitions/{id}` | ✅ WORKING |
| Notes (coloured, append-only, last 5 shown) | `POST /staff/my-tuitions/{id}/note` | ✅ WORKING |
| Cancel request (reason required; "Cancel Pending" badge until admin decides) | `POST /staff/my-tuitions/{id}/cancel-request` | ✅ WORKING |
| New Midnight Teal & Coral redesign (header badge, 1-line search/filter/folder, pill tabs, 2-column card grid, pagination bar) | — | ✅ WORKING (UI, commit `c359754`) |

### Dashboard / calls / leads

| Feature | Endpoint | Status |
|---|---|---|
| Dashboard stats (Total/New/Contacted/Booked/Cancelled leads, Assignments, Tuitions, Teachers) | `GET /staff/dashboard` | ✅ WORKING |
| Call Panel Leads (real Call-DB leads, statuses New/Called/Interested/Follow Up, masked call) | `GET /staff/call-leads`, `POST /staff/call-leads/{id}/call` | ✅ WORKING |
| Lead detail (Manage tuition; status, call note, masked call, approve, assign) | `GET /staff/leads/{id}` + `POST /staff/leads/{id}/status|call-note|call|approve` | ✅ WORKING |
| My Calls (stats grid + call-log list, search/date/status filters, pagination) | `GET /staff/my-calls/stats`, `GET /staff/call-logs` | ✅ WORKING |
| In-app recording player (signed 30-min URL, single active player) | `GET /staff/call-logs/{id}/recording` | ✅ WORKING — honest "No recording" state when none |
| Manual SMS (from lead detail; number resolved server-side, never shown) | `POST /staff/tuitions/{id}/manual-sms` | ⚠️ PARTIAL — backend returns **503 until `SMS_GATEWAY_URL` is configured**; whether it is configured could not be verified from code |

### Manage — Assignments

| Feature | Endpoint | Status |
|---|---|---|
| Assignments list (views All / Mine / Complete / Canceled / Reports) | `GET /staff/assignments` | ✅ WORKING |
| Create assignment (tuition + teacher pickers; server auto-sets Booked) | `POST /staff/assignments` | ✅ WORKING |
| Assignment detail (edit teacher/date/comment, delete, comments, recordings, masked calls to teacher/guardian, Cancellation Pending badge next to comment too) | `GET/PUT/DELETE /staff/assignments/{id}`, `POST/DELETE /staff/assignments/{id}/comments`, `POST …/call-teacher|call-guardian` | ✅ WORKING — delete gated by `app.assignment_edit` (no separate delete ability) |
| Assignment recordings | `GET /staff/assignments/{id}/recordings` | ⚠️ PARTIAL — opens via external browser (`url_launcher`), not the inline player used in My Calls |
| Cancellation requests list + approve/reject (admin only, UI + backend 403) | `GET /staff/assignments/cancellations`, `POST …/cancellation/approve|reject` | ✅ WORKING |

### Manage — Teachers / Tuitions / Requests / Transactions

| Feature | Endpoint | Status |
|---|---|---|
| Teachers list / create / edit / delete (dialog form) | `GET/POST/PUT/DELETE /staff/teachers` | ✅ WORKING |
| Teacher detail + Notify Teacher (writes `teacher_notifications` inbox row; **no SMS**) | `GET /staff/teachers/{id}`, `POST /staff/teachers/{id}/notify` | ✅ WORKING as designed |
| Teacher CV | `GET /staff/teachers/{id}/cv` | ✅ WORKING as wired — returns 404 "No CV on file" (live `teachers` table has no CV column); opens externally |
| Teachers export | `GET /staff/teachers/export` | ⚠️ PARTIAL — CSV shown in a dialog with copy button only; **no file download** |
| Per-teacher chat (via first assigned tuition) | `GET/POST /tuitions/{id}/messages` | ✅ WORKING — "no tuition assigned" honest state when none |
| Tuitions list (search + status filter chips) | `GET /staff/tuitions` | ✅ WORKING |
| Tuition create / edit | `POST /staff/tuitions`, `PUT /staff/tuitions/{id}` | ✅ WORKING — new tuitions get a placeholder code the web panel can fix; status/code never writable |
| Tuition delete / bulk delete / bulk status | `DELETE /staff/tuitions/{id}`, `POST /staff/tuitions/bulk-delete|bulk-status` | ✅ WORKING — delete refused (422) when a live assignment exists; bulk status accepts only Available/Pending/Processing |
| CSV upload (tuitions) | `POST /staff/tuitions/upload` | ✅ WORKING |
| Tuition cancellation approve / reset (admin only) | `POST /staff/tuitions/{id}/cancellation/approve|reset` | ✅ WORKING |
| Teacher Requests (tutor-only; approve/reject/delete) | `GET /staff/requests?kind=tutor`, `POST …/approve|reject`, `DELETE …` | ✅ WORKING |
| Guardian-number requests | Backend supports `kind=guardian_number` | 🔲 NOT reachable in staff UI — Requests screen hard-codes `kind=tutor` |
| Transactions / Receipts / Office Costs (3 tabs) | `GET /staff/transactions|/receipts|/office-costs` | ✅ WORKING |
| Create transaction | `POST /staff/transactions` | ⚠️ PARTIAL — backend picks "the real table that exists and answers 503 when none does"; could not verify from code which tables exist live |
| Demos list + schedule demo | `GET /staff/demos`, `POST /staff/demos` | ✅ WORKING — OTP status display only; no OTP verify/resend UI in staff app |
| Teacher check-ins view | `GET /staff/check-ins` | 🔲 Dead wiring — API + provider exist, **no staff screen calls it** |
| Areas (list/create/delete, filter by city) | `GET/POST/DELETE /staff/areas` | ✅ WORKING — no edit; backend 503 if areas table absent |
| Settings (office phone/WhatsApp numbers) | `GET/PUT /staff/settings` | ✅ WORKING — backend 503 if settings table absent |
| Notifications inbox + unread badge | `GET /staff/notifications`, `POST …/{id}/read`, `GET …/unread-count` | ✅ WORKING |
| Profile view + edit (name/phone/extension) | `GET /staff/profile`, `PUT /staff/profile` | ✅ WORKING |
| Change password | `POST /staff/change-password` | ✅ WORKING — Manage agents' new password is written back as plaintext (Manage web compares plainly) |
| Staff chat | `GET/POST /tuitions/{id}/messages` | ✅ WORKING (per-tuition only) — **no staff chat-list/inbox screen** |

---

## 5. Deliberately REMOVED (do not list as present)

| Item | What happened |
|---|---|
| "Call Leads" bottom tab | Removed (`0612870`) — same Manage tuitions list as Tuitions tab; its search/status filter moved into the Tuitions screen. `app.call_leads` now grants the Tuitions tab |
| "Call Logs" screen | Removed (`0612870`) — same list as My Calls; My Calls has stats + inline recording player. `GET /staff/call-logs` is still the data endpoint behind My Calls |
| Guardian Requests screen (staff app) | Removed (`dcfe9a3`) — backend routes still exist, but the app has zero wiring (no screen, no provider/service method). Staff see **Teacher Requests only** |
| Duplicate dashboard shortcuts | Removed (`0612870`) — My Tuition / Manage Assignments / Manage Tuitions shortcuts (tab-only), Cancellation Requests (now only on Assignments screen), Settings (now only on Profile tab). 8 shortcuts remain, each leading somewhere distinct |
| Call Leads list endpoint in app | `GET /staff/leads` (list) exists in backend but no app list method — only `getLeadDetail(id)` is wired |

---

## 6. App Permissions — the 33 `app.*` abilities

Managed in Manage admin → **Settings → App Permissions** (separate menu, per staff member). Returned in staff login/profile responses; enforced server-side (403) on 80 of 84 staff routes (login, logout, profile read and the signed recording URL ungated by design). The app hides denied tiles/buttons; zero permissions → "no app access" screen.

**Effective rules:** Manage admin → all 33. Manage agent → explicit `app.*` rows, or derived from website permissions if zero `app.*` rows (legacy fallback). Call staff → linked Manage agent's set by username, or the 12-ability Call core set if unlinked. Anyone with any permission also gets `app.notifications` + `app.change_password`. Missing table / DB error fails closed (no permissions → 403).

| Ability | Gates |
|---|---|
| `app.dashboard` | Staff Dashboard tab + stats |
| `app.my_tuition` | My Tuition tab, lead status/call-note, my-tuition list/folders/move |
| `app.call_leads` | Call Panel Leads screen; also grants the Tuitions tab |
| `app.call_logs` | My Calls screen, call-logs, my-calls stats, check-ins endpoint |
| `app.recordings` | Recording playback (My Calls player + assignment recordings) |
| `app.demos` | Demo Classes list + schedule demo |
| `app.call_guardian` | Call Now / masked Issabel calls, manual SMS |
| `app.approve` | Approve lead/tuition |
| `app.assign_teacher` | Assign Teacher (My Tuition + assignment create) |
| `app.tuitions` | Tuitions tab + list |
| `app.tuition_create` | Create tuition |
| `app.tuition_edit` | Edit tuition, bulk status |
| `app.tuition_delete` | Delete tuition, bulk delete |
| `app.teachers` | Teachers list/detail, Notify Teacher |
| `app.teacher_create` | Create teacher |
| `app.teacher_edit` | Edit teacher |
| `app.teacher_delete` | Delete teacher |
| `app.teacher_export` | Export teachers (CSV dialog) |
| `app.assignments` | Manage (Assignments) tab + list |
| `app.assignment_create` | Create assignment |
| `app.assignment_edit` | Edit assignment, delete assignment |
| `app.assignment_comment` | Assignment comments |
| `app.guardian_requests` | Guardian Requests — **ability still exists in backend/Manage definitions, but the staff app no longer uses it** (screen removed, `dcfe9a3`); grants nothing in the app now |
| `app.tutor_requests` | Teacher Requests screen |
| `app.transactions` | Transactions screen |
| `app.transaction_create` | Create transaction |
| `app.cancellation_requests` | Cancellation requests list + approve/reject (admin-only on top) |
| `app.chat` | Per-tuition chat |
| `app.notifications` | Notifications inbox + badge |
| `app.areas` | Areas screen |
| `app.settings` | Settings screen (office numbers) |
| `app.profile_edit` | Edit profile |
| `app.change_password` | Change password |

Note: the app's own permission list (`StaffProvider.allAppPermissions`) contains 32 of the 33 — it omits `app.guardian_requests`. Harmless now that the screen is removed, but worth fixing for consistency.

---

## 7. What could NOT be verified from code alone (needs Sourav's real-device test)

1. **Real staff login** (Manage agent + Call staff) and the permissions actually returned — live behaviour vs the stale "backend not deployed" code comment.
2. **Manual SMS** — is `SMS_GATEWAY_URL` configured? (503 until it is.)
3. **Transactions create** — which table exists live on the panel server?
4. **Verification payment** (`POST /verification/payment`) — does the deployed backend implement it at all?
5. **Refunds list shape** — which of the 3 tolerated payload shapes does the live backend return?
6. **Teacher notifications inbox** — does `teacher_notifications` exist live and does the cPanel FCM trigger send?
7. **Push-tray tap** — tapping a push notification (teacher + staff) has no verified deep-link in code.
8. **Google sign-in on Play installs** — Play App Signing SHA-1 in Firebase or not.
9. **Real flows only staff/teachers can do:** masked Issabel call, in-app recording playback, real on-site demo check-in, assignment create/edit/comment, teacher create/delete, CSV upload, guardian-number request decision, dealer refund test.
10. **Areas / settings tables** — do they exist live, or do those screens 503?
