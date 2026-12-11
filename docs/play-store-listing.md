# BDTuition — Google Play Store Listing (DRAFT)

Status: **DRAFT — not submitted.** Sourav must review and approve every
word before it is pasted into Play Console. Nothing here has been published.

Verified 11 Dec 2026: app name, package, category (Education), contacts,
privacy-policy URL, no in-app account-delete button, location behaviour
(see below). Draft: all description text (English + Bangla). Not done:
signed AAB, Play Console listing, content rating, data safety, submission.

## App name

**BDTuition**

Package: `com.bdtuition.teacher` (Android only — see RELEASE_CHECKLIST.md;
iOS has never been built or tested).

## Short description (80 characters max)

English:

> Find tutors, manage tuitions and demos — for teachers, guardians & staff.

Bangla (56 characters):

> শিক্ষক, অভিভাবক ও স্টাফদের জন্য টিউশন ম্যানেজমেন্ট অ্যাপ।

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

### Full description — Bangla (draft, needs Sourav's approval)

BDTuition হলো BDTuition (বাংলাদেশ)-এর অফিসিয়াল অ্যাপ — শিক্ষক, অভিভাবক
ও স্টাফদের জন্য একটাই অ্যাপ।

**শিক্ষকদের জন্য**
- টিউশনের অফার দেখুন ও অ্যাপ থেকেই আবেদন করুন।
- OTP যাচাই ও লোকেশন (জিওফেন্স) চেকসহ ডেমো চেক-ইন করুন।
- বিকাশসহ পেমেন্টের হিসাব রাখুন।
- মাস্ক করা নম্বরে অভিভাবককে কল করুন — অভিভাবকের আসল নম্বর অ্যাপে
  কখনো দেখানো হয় না।

**অভিভাবকদের জন্য**
- আপনার টিউশন রিকোয়েস্টে কোন শিক্ষক নিয়োগ পেয়েছেন দেখুন।
- টিউটর রিকোয়েস্ট পাঠান ও আপনার শিক্ষকের রিভিউ দিন।
- ফোন নম্বর বা ইমেইল দিয়ে সাইন ইন করুন।

**স্টাফদের জন্য**
- একটাই লগইনে Call প্যানেল ও Manage প্যানেল — দুটোই।
- স্ট্যাটাস ফিল্টারসহ কল লিড, কপি বাটনসহ লিডের বিস্তারিত, মাস্ক করা
  অভিভাবক কল, রেকর্ডিং শোনাসহ কল লগ, ও ডেমো ক্লাস।
- শিক্ষক অ্যাসাইন করুন (লিডটি নিজে থেকেই Booked হয়ে যাবে) ও লিডের
  বিস্তারিত থেকে টিউশন অনুমোদন করুন।
- অ্যাসাইনমেন্ট, টিউশন, শিক্ষক ও অভিভাবক রিকোয়েস্ট দেখুন।

BDTuition সারা বাংলাদেশে শিক্ষকদের সাথে অভিভাবকদের যুক্ত করে। অ্যাপটি
ইংরেজি ও বাংলায়।

## Category

**Education**

## Content rating notes (for the Play Console questionnaire)

- Target audience: adults (teachers, guardians, staff). The app is not
  designed for children, though guardians use it on behalf of students.
- No user-generated public content, no chat between strangers, no ads.
- The app makes phone calls (masked, via the BDTuition phone bridge) and
  processes payments (bKash) — answer the questionnaire accordingly.
- Location: used for demo check-in (geofence) at the tuition location,
  and the app also sends occasional location pings while it is in use
  (fraud prevention, rolling 30-day log) — see the privacy policy. Answer
  the questionnaire with this full picture, not "demo check-in only".
- The rating questionnaire must be completed in Play Console; do not guess
  the final rating here — it is assigned by Google after the questionnaire.

## Privacy policy

Policy written: `docs/privacy-policy.html` (English + Bangla summary).

- URL for Play Console: `https://bdtuition.com/privacy-policy/`
- **That URL already loads, but its current content is only a short
  website lead-form notice — it does NOT cover the app yet.** Before
  submission, replace the WordPress page content with
  `docs/privacy-policy.html` (paste as HTML / Custom HTML block; plain-text
  paste loses formatting) and delete the stray bogus line
  "Phone: 123-456-7890" on the current page. Then open the URL in a
  browser and confirm the full policy loads.
- The policy covers: account/profile data (including NID, university ID,
  photos), masked guardian numbers, location (demo check-in + occasional
  pings), call recordings, bKash payment info (status/amount/reference
  only, never PIN), Firebase push tokens, sharing (backend
  panel.bdtuition.com, bKash, Firebase Cloud Messaging — no data sold, no
  ads/analytics SDKs), retention, children's data, and account deletion.
- Account deletion: there is **no in-app delete-account button**. The
  working route is email `support@bdtuition.com` (subject "Delete my
  BDTuition account", with registered name + phone/email) or hotline
  09617-262626 (9 AM–9 PM daily). The policy URL serves as the
  Play-required deletion-request web link. An in-app delete button is a
  recommended future addition, not a submission blocker if the
  email/hotline route is honoured promptly.
- Two placeholders Sourav must fill in the policy before submission:
  1. Registered legal business name, if different from "BDTuition".
  2. Exact call-recording retention period (currently "only as long as
     needed for quality/dispute resolution" — confirm a number, e.g.
     30/90 days).

## Data safety (Play Console section — to fill in honestly)

- Data collected: name, phone number, email, gender, date of birth, NID
  number + NID front/back photos, university ID, personal photo/selfie;
  precise location (demo check-in geofence + occasional in-use pings,
  rolling 30-day log); call recordings; payment status/amount/transaction
  reference via bKash (no PIN); Firebase push token; device-integrity
  signals.
- Data is shared with: the BDTuition backend (panel.bdtuition.com),
  payment provider (bKash), Firebase Cloud Messaging. No data is sold.
  No ads.
- Account deletion: by email to `support@bdtuition.com` or hotline
  09617-262626 (see Privacy policy above).

## Screenshots to capture (in order)

Capture on a real Android phone, in portrait, from the **signed release
build** (not the debug build), with real (non-test) data where possible.
Mask/blur any real guardian number before uploading. Order matches the
listing flow:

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

## Remaining steps for Sourav (in order)

1. Add the 4 GitHub secrets for the upload keystore (see
   `~/workspace/play-store-release/README.md` — keystore already generated,
   password in `~/workspace/play-store-release/.store_pw`).
2. Re-run the CI workflow (GitHub → Actions → Build Flutter Android →
   Run workflow) and confirm the artifact is named
   `app-release-aab-signed` (NOT `DEBUG-SIGNED-do-not-upload`).
3. Download the signed AAB + release APK; install the APK on a real phone
   and test: teacher login + tuition apply, demo check-in, guardian login
   + requests, staff login (Call + Manage), masked call, bKash screen.
4. Replace the content of `https://bdtuition.com/privacy-policy/` with
   `docs/privacy-policy.html` (see Privacy policy above) and fill the two
   placeholders (legal name, recording retention).
5. Capture the 14 screenshots + feature graphic from the signed release
   build (see above).
6. Create the Play Console listing (new app, package
   `com.bdtuition.teacher`), paste the approved English + Bangla
   descriptions, upload icon + feature graphic + screenshots.
7. Complete the content rating questionnaire and the data safety section
   (see notes above).
8. Upload the **signed AAB** (Play accepts AAB, not APK), complete the
   store listing, and submit for review.
9. After approval: add the upload-keystore SHA-1 to Google sign-in /
   Firebase (the keystore SHA-1 is in
   `~/workspace/play-store-release/README.md`) so Google login keeps
   working on the Play build.

## What this listing does NOT claim

- No iOS version (Android only).
- No in-app chat between teachers and guardians.
- No public tutor search by guardians (guardians see teachers assigned to
  their own requests).
- Facebook login is disabled in the app; only Google sign-in and
  phone/email login are live.
