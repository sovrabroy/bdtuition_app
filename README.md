# BDTuition App — Teacher · Guardian · Staff

Flutter app for BDTuition (Bangladesh). One app, three panels, one backend
host: `https://panel.bdtuition.com/api`. Green + gold premium theme.
Facebook login is disabled (placeholder FB keys — see
`lib/config/app_features.dart`).

## Panels

### Teacher panel (complete, live)
Login / register / OTP, dashboard, tuition list + detail + apply, demo
check-in with OTP verification, payments (bKash), profile, masked
guardian click-to-call (via Issabel — the guardian number never reaches
the app), favourites, nearby-tuition push notifications.

### Guardian panel (complete in app, backend LIVE)
- Login / signup with phone or email + password.
- Home: assigned teacher(s) — matched by the guardian's phone against
  `tuitions.gurdian_number` — with review button.
- **My Requests** tab: tutor requests (`GET /guardian/requests`) and
  **My Reviews** tab: reviews left (`GET /guardian/reviews`), both with
  honest empty states and refresh. Apply for a tutor + review flows
  show friendly API errors (no raw dumps).
- **Profile** tab: account details from the server + logout.
- Splash restores a guardian session straight to Guardian Home.

Backend: `guardian_backend/` — already deployed (verified 7 Dec 2026:
`POST /guardian/login` with wrong credentials returns 401
"Invalid phone/email or password", not 404). Deploy steps are in
`guardian_backend/README_BANGLA.md`.

### Staff panel (complete in app, backend NOT deployed yet)
- **Staff Login** tile on the Welcome screen. Uses the staff's existing
  call-panel credentials (username/email/phone + password). The app
  creates no staff account and stores no password.
- Home with bottom nav: **Dashboard** (live counts: leads, new,
  contacted, booked, assignments, tuitions, teachers, guardian
  requests), **Leads** (status filter + search, tap for detail),
  **Assignments**, **Tuitions**, **Profile** (logout).
- Lead detail: full lead info, status change **via the API only**
  (new / contacted / available / pending), and a call-note field.
  Booked is set automatically on teacher assignment and Cancelled only
  on admin approval — the backend refuses both by hand (422 + reason).
- Until the backend is deployed, staff login fails honestly with the
  API error (currently 404 "route could not be found"). **No fake
  login, no fake leads.**

Backend: `staff_backend/` (Laravel, mirrors `guardian_backend/`).
Deploy steps + the 2 things Sourav must confirm first are in
`staff_backend/README_BANGLA.md`:
1. The real staff table name (`STAFF_TABLE` in `.env`, default `staff`
   is a guess) — and whether it lives in the panel DB or the call DB.
2. How staff passwords are hashed (bcrypt = nothing to do; MD5 =
   `STAFF_ALLOW_LEGACY_MD5=true`, auto re-hash on first login).

## Role flow

```
Splash → teacher session? → Teacher Home
       → guardian session? → Guardian Home
       → staff session? → Staff Home
       → none → Welcome (Hire a Tutor / Become a Tutor / Staff Login / Sign In)
```

Each role keeps its own token (`teacher_auth_token`,
`guardian_auth_token`, `staff_auth_token`), so sessions never clash.

## How to run

```bash
flutter pub get
flutter run
```

Release build (falls back to debug signing when `android/key.properties`
is absent — Play Store upload needs the real keystore):

```bash
flutter build apk --release
```

## Live vs needs-deploy (verified 7 Dec 2026, no credentials used)

| Endpoint | Result |
|---|---|
| `GET /tuitions/count` | live — `{"success":true,"count":102}` |
| `POST /guardian/login` (wrong creds) | live — 401 "Invalid phone/email or password" |
| `POST /staff/login` (test creds) | **404 — backend not deployed yet** |

## Repo layout

- `lib/` — Flutter app (config, providers, services, screens per role)
- `guardian_backend/` — Laravel guardian API (deployed)
- `staff_backend/` — Laravel staff API (to deploy)
- `backend_snippets/` — click-to-call / Issabel snippets for the panel
- `release/` — release notes / changelog
- `NOTIFICATIONS_SETUP.md` — push notification setup
