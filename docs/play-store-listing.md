# BDTuition — Google Play Store Listing (DRAFT)

Status: **DRAFT — not submitted.** Sourav must review and approve every
word before it is pasted into Play Console. Nothing here has been published.

## App name

**BDTuition**

Package: `com.bdtuition.teacher` (Android only — see RELEASE_CHECKLIST.md;
iOS has never been built or tested).

## Short description (80 characters max)

> Find tutors, manage tuitions and demos — for teachers, guardians & staff.

## Full description (draft)

BDTuition is the official app of BDTuition (Bangladesh) — one app for
teachers, guardians and staff.

**For teachers**
- Browse tuition offers and apply from the app.
- Demo check-in with OTP verification and location (geofence) check.
- Track payments, including bKash.
- Call guardians through a masked number — the guardian's real number is
  never shown in the app.

**For guardians**
- See the teacher(s) assigned to your tuition request.
- Send a tutor request and leave a review for your teacher.
- Sign in with your phone number or email.

**For staff**
- One login covers both the Call panel and the Manage panel.
- Call leads with status filters, lead details with copy buttons, masked
  guardian calls, call logs with recording playback, and demo classes.
- Assign a teacher (the lead becomes Booked automatically) and approve
  tuitions from the lead's details.
- View assignments, tuitions, teachers and guardian requests.

BDTuition connects teachers with guardians across Bangladesh. The app is
in English and Bangla.

## Category

**Education**

## Content rating notes (for the Play Console questionnaire)

- Target audience: adults (teachers, guardians, staff). The app is not
  designed for children, though guardians use it on behalf of students.
- No user-generated public content, no chat between strangers, no ads.
- The app makes phone calls (masked, via the BDTuition phone bridge) and
  processes payments (bKash) — answer the questionnaire accordingly.
- Location permission is used only for demo check-in (geofence) at the
  tuition location.
- The rating questionnaire must be completed in Play Console; do not guess
  the final rating here — it is assigned by Google after the questionnaire.

## Privacy policy

**STILL NEEDED — do not submit the listing without one.**

- There is no privacy policy URL yet. Do not invent one.
- A privacy policy page must be written and hosted first — e.g. on
  bdtuition.com (for example `https://bdtuition.com/privacy-policy`) or
  another BDTuition-controlled domain — and its URL pasted into Play
  Console (required for any app that collects personal data: names, phone
  numbers, location, payment info).
- The policy must describe what the app collects: account details, phone
  numbers, location during demo check-in, and payment information handled
  via bKash.

## Data safety (Play Console section — to fill in honestly)

- Data collected: name, phone number, email (guardian sign-up), location
  (demo check-in only), payment details (via bKash).
- Data is shared with: the BDTuition backend (panel.bdtuition.com) and
  payment provider (bKash). No data is sold.
- Account deletion: state how a user can request deletion of their
  account and data (this must be a real, working route before submission).

## Screenshots to capture (in order)

Capture on a real Android phone, in portrait, with real (non-test) data
where possible. Order matches the listing flow:

1. Welcome screen (Hire a Tutor / Become a Tutor / Staff Login / Sign In)
2. Teacher home / dashboard
3. Tuition list
4. Tuition detail (with Apply)
5. Demo check-in (OTP + location)
6. Payments (bKash)
7. Guardian home (assigned teacher)
8. Guardian — My Requests
9. Guardian — My Reviews
10. Staff home (Call Panel + Manage Panel)
11. Staff — Call lead detail (with copy buttons)
12. Staff — Call logs (with recording play)
13. Staff — Manage assignments
14. Profile screen

Also required by Play Console: a feature graphic (1024 × 500) and the app
icon (512 × 512, from `assets/app_icon.png`).

## What this listing does NOT claim

- No iOS version (Android only).
- No in-app chat between teachers and guardians.
- No public tutor search by guardians (guardians see teachers assigned to
  their own requests).
- Facebook login is disabled in the app; only Google sign-in and
  phone/email login are live.
